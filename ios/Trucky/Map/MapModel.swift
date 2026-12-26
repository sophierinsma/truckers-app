import Foundation
import Observation

/// A move the map has to make.
enum CameraMove: Equatable {
  case zoom(Coordinate, span: Double)
  /// All in view, in the part of the map that nothing covers.
  case fit([Coordinate])
  /// The truck, with this heading up.
  case follow(Coordinate, heading: Double)
}

/// How a search for an address went.
enum AddressSearch { case found, notFound, noConnection }

/// What the map screen knows and does: planning a route and driving it.
@MainActor @Observable
final class MapModel {
  enum Status { case loading, ready, refused }

  /// How far the map zooms in on you, in degrees: roughly 2 km.
  private static let zoomedIn = 0.02

  private(set) var status = Status.loading
  private(set) var myLocation: Coordinate?
  private(set) var stops: [Place] = [] { didSet { fit() } }
  private(set) var destination: Place? { didSet { if destination != oldValue { fit() } } }
  private(set) var drivenKm = 0.0
  /// Which way is up on the map while driving, in degrees from the north. It turns after the truck
  /// a little softer than the road does.
  private(set) var mapHeading = 0.0
  /// The last move the map must make.
  private(set) var camera: CameraMove? { didSet { cameraMoves += 1 } }
  /// Tells a new move from the one before, also when both are the same.
  private(set) var cameraMoves = 0
  var panelHeight: CGFloat = 0 { didSet { if panelHeight != oldValue { fit() } } }
  var driveBarHeight: CGFloat = 0
  /// How much of the map lies under the panel or the drive bar, from below.
  var covered: CGFloat { isDriving ? driveBarHeight : panelHeight }

  /// Only while driving. It does not change with every refresh of the screen: that would make
  /// the whole map screen again.
  private var drive: Drive?
  @ObservationIgnored private var simulation: Simulation?
  /// What the speedometer says, in km/h.
  private(set) var speedKmh = 0.0

  #if DEBUG
    /// Where the drive of a capture holds still.
    var captureDrivenKm = CaptureMode.current.drivenKm
  #endif

  private let search: PlaceSearch
  private let router: Router
  private let locationFinder: any LocationFinder

  /// The three kinds of address search: the same text twice is only the same search
  /// within one kind.
  private enum Search: Hashable, Sendable {
    case stop(String)
    case rest(String)
    case destination(String)
  }

  /// The questions without a text: there is one of each.
  private enum Question: Hashable, Sendable { case location, route }

  private let locating = SharedCalls<Question, Coordinate?, Bool>(cancelled: false)
  private let searching = SharedCalls<Search, Result<Place?, NoConnection>, AddressSearch>(
    cancelled: .notFound)
  private let routing = SharedCalls<Question, Route?, Bool>(cancelled: false)
  /// The number of the timer that moves the truck.
  private var timer = 0
  /// Makes the id of each break differ, also for two in the same millisecond.
  private var lastBreakStamp = 0

  init(search: PlaceSearch, router: Router, locationFinder: any LocationFinder) {
    self.search = search
    self.router = router
    self.locationFinder = locationFinder
  }

  var route: DrivePath? { drive?.path }
  var isDriving: Bool { drive != nil }
  var routeIsForTrucks: Bool { drive?.forTrucks ?? false }
  var hasArrived: Bool { drive.map { drivenKm >= $0.path.totalKm } ?? false }

  /// Where you are, or where the simulated truck is while driving.
  var truckPosition: Coordinate? { drive?.path.position(atKm: drivenKm) ?? myLocation }

  /// Which way the truck drives, in degrees from the north.
  var truckHeading: Double { drive?.path.heading(atKm: drivenKm) ?? 0 }

  /// What you have to do next, if that is known: which way in degrees to the right, how far it is,
  /// and the street, the signpost or the name of the place.
  var next: (maneuver: Maneuver, degrees: Double, km: Double, text: String)? {
    guard !hasArrived, let drive, let (maneuver, km) = drive.path.next(atKm: drivenKm) else {
      return nil
    }
    var text = maneuver.text
    if maneuver.kind == .arrive, let leg = drive.path.route.legEnds.firstIndex(of: maneuver.end),
      drive.places.indices.contains(leg)
    {
      text = drive.places[leg].name
    }
    return (maneuver, drive.path.turn(of: maneuver), km, text)
  }

  /// Said at the top of the map instead of the next turn.
  private(set) var notice: TextKey?

  /// How fast a truck may drive here, in km/h, if that is known.
  var limitKmh: Double? { hasArrived ? nil : drive?.path.limit(atKm: drivenKm) }

  var remainingKm: Double { drive.map { max(0, $0.path.totalKm - drivenKm) } ?? 0 }

  /// The same share of the time as of the distance.
  var remainingMin: Double {
    guard let drive, drive.path.totalKm > 0 else { return 0 }
    return drive.durationMin * remainingKm / drive.path.totalKm
  }

  /// Truck stops and addresses are looked for near the last stop, or near you without
  /// stops.
  var searchCenter: Coordinate? { stops.last?.coordinate ?? myLocation }

  /// All points of the route in order.
  var routePoints: [Coordinate] {
    (myLocation.map { [$0] } ?? []) + plannedPoints
  }

  private var plannedPoints: [Coordinate] { plannedPlaces.map(\.coordinate) }

  private var plannedPlaces: [Place] { stops + (destination.map { [$0] } ?? []) }

  /// Asks until the location is known: after a refusal you may still allow it in Settings.
  func findLocation() async {
    guard status != .ready else { return }
    _ = await locating.result(for: .location) { [locationFinder] in
      try? await locationFinder.find()
    } use: { found in
      guard let found else {
        status = .refused
        return false
      }
      myLocation = found
      camera = .zoom(found, span: Self.zoomedIn)
      // Stops added before the location came: all of them must be in view.
      fit()
      status = .ready
      return true
    }
  }

  // MARK: - Planning

  func addStop(_ address: String) async -> AddressSearch {
    await find(.stop(address), address) { stops.append($0) }
  }

  /// A break is a stop too, but marked as one. The same place can be added again.
  func addBreak(_ place: Place) {
    lastBreakStamp = max(lastBreakStamp + 1, Int(Date().timeIntervalSince1970 * 1000))
    var rest = place
    rest.id = "\(place.id)/\(lastBreakStamp)"
    rest.kind = .rest
    stops.append(rest)
  }

  func addBreak(address: String) async -> AddressSearch {
    await find(.rest(address), address) { addBreak($0) }
  }

  func chooseDestination(_ place: Place) {
    destination = place
  }

  /// For places that are not in the list of truck stops.
  func chooseDestination(address: String) async -> AddressSearch {
    await find(.destination(address), address) { destination = $0 }
  }

  func removeStop(id: String) {
    stops.removeAll { $0.id == id }
  }

  /// Swaps the stop with the one before it.
  func moveStopUp(id: String) {
    guard let index = stops.firstIndex(where: { $0.id == id }), index > 0 else { return }
    stops.swapAt(index - 1, index)
  }

  private func find(
    _ kind: Search, _ text: String, use: (Place) -> Void
  ) async -> AddressSearch {
    let near = searchCenter
    return await searching.result(for: kind) { [search] in
      do throws(NoConnection) {
        return .success(try await search.find(text, near: near))
      } catch {
        return .failure(error)
      }
    } use: { answer in
      switch answer {
      case .success(let place?):
        use(place)
        return .found
      case .success(nil): return .notFound
      case .failure: return .noConnection
      }
    }
  }

  // MARK: - Driving

  /// Calculates the route over the roads and starts driving. False when that failed.
  func startRoute() async -> Bool {
    guard myLocation != nil else { return false }
    let points = routePoints
    let places = plannedPlaces
    return await routing.result(for: .route) { [router] in
      try? await router.route(through: points)
    } use: { route in
      guard let route else { return false }
      drivenKm = 0
      #if DEBUG
        if let km = captureDrivenKm { drivenKm = km }
      #endif
      let path = DrivePath(route)
      drive = Drive(
        path: path, places: places, durationMin: route.durationMin, forTrucks: route.forTrucks)
      simulation = Simulation(path)
      speedKmh = simulation?.speed ?? 0
      mapHeading = truckHeading
      follow()
      return true
    }
  }

  func stopRoute() {
    drive = nil
    fit()
  }

  /// The simulated truck drives on for so long.
  func drive(for seconds: Double) {
    guard isDriving, !hasArrived else { return }
    #if DEBUG
      if captureDrivenKm != nil { return }
    #endif
    drivenKm = simulation?.drive(from: drivenKm, for: seconds) ?? drivenKm
    speedKmh = hasArrived ? 0 : simulation?.speed ?? 0
    turnMap(for: seconds)
    follow()
  }

  /// Moves the truck at every refresh of the screen, until it has arrived or the drive or
  /// this is stopped. A later call takes over from an earlier one. `times` are those of the
  /// refreshes, in seconds.
  func runDrive(_ times: some AsyncSequence<Double, Never> = ScreenClock.times()) async {
    timer += 1
    let mine = timer
    var last: Double?
    for await now in times {
      guard !Task.isCancelled, mine == timer else { return }
      if let last { drive(for: min(now - last, Simulation.longestStep)) }
      last = now
      guard isDriving, !hasArrived else { return }
    }
  }

  // MARK: - Map

  /// The map turns after the truck: softly, and never so fast that you lose your way on it.
  private func turnMap(for seconds: Double) {
    let turn = shortestTurn(from: mapHeading, to: truckHeading) * (1 - exp(-seconds / 0.35))
    let most = 150 * seconds
    mapHeading = (mapHeading + min(max(turn, -most), most) + 360)
      .truncatingRemainder(dividingBy: 360)
  }

  /// Zooms so that every point is in the part of the map above the panel.
  private func fit() {
    guard !isDriving, !plannedPoints.isEmpty else { return }
    camera = .fit(routePoints)
  }

  private func follow() {
    if let truckPosition { camera = .follow(truckPosition, heading: mapHeading) }
  }
}

private struct Drive {
  let path: DrivePath
  /// The stops and the end it goes to.
  let places: [Place]
  let durationMin: Double
  let forTrucks: Bool
}

/// The questions that are under way, so that a second tap does not ask again.
@MainActor private final class SharedCalls<Key: Hashable & Sendable, Answer: Sendable, Outcome> {
  @MainActor private final class Call {
    let task: Task<Answer, Never>
    var callers = 0
    /// What `use` said, once one of the callers has used the answer.
    var result: Outcome?

    init(_ task: Task<Answer, Never>) {
      self.task = task
    }
  }

  private var calls: [Key: Call] = [:]
  private let cancelled: Outcome

  /// `cancelled` is what a cancelled caller gets.
  init(cancelled: Outcome) {
    self.cancelled = cancelled
  }

  /// Asks, or waits for the same question that was asked already. `use` puts the answer
  /// in the model and says how it went. It runs once, for the first caller that has not been
  /// cancelled.
  func result(
    for key: Key, ask: @escaping @MainActor () async -> Answer, use: (Answer) -> Outcome
  ) async -> Outcome {
    guard !Task.isCancelled else { return cancelled }
    let call = calls[key] ?? Call(Task { await ask() })
    calls[key] = call
    call.callers += 1
    let answer = await withTaskCancellationHandler {
      await call.task.value
    } onCancel: {
      Task { @MainActor in self.leave(call, key) }
    }
    guard !Task.isCancelled else { return cancelled }
    forget(call, key)
    let result = call.result ?? use(answer)
    call.result = result
    return result
  }

  /// The question itself is only cancelled when nobody waits for it any more.
  private func leave(_ call: Call, _ key: Key) {
    call.callers -= 1
    guard call.callers == 0 else { return }
    call.task.cancel()
    forget(call, key)
  }

  private func forget(_ call: Call, _ key: Key) {
    if calls[key] === call { calls[key] = nil }
  }
}
