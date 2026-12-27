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
  private(set) var stops: [Place] = [] {
    didSet {
      waiting = nil
      fit()
    }
  }
  private(set) var destination: Place? {
    didSet {
      waiting = nil
      if destination != oldValue { fit() }
    }
  }
  /// A route that does not come to every place: the driver has to agree with it first.
  private var waiting: (drive: Drive, real: Bool)?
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
  private(set) var speedKmh: Double? = 0

  /// Follows the phone, only while driving for real.
  @ObservationIgnored private var tracker: RouteTracker?
  /// Where the phone is while the truck has left the route.
  private var offRoad: Fix?
  /// What is left of a jump: the truck is drawn this far from where it is.
  private var slip = Slip()
  /// The question for a new route that is under way, and how the last one went.
  @ObservationIgnored private var rerouting: Task<Void, Never>?
  @ObservationIgnored private var lastQuestion: (time: Double, failed: Bool)?
  /// Where the truck was when it was on the route last, or asked for a new one.
  @ObservationIgnored private var anchor: Fix?

  #if DEBUG
    /// Where the drive of a capture holds still.
    var captureDrivenKm = CaptureMode.current.drivenKm
  #endif

  private let search: PlaceSearch
  private let router: Router
  private let locationFinder: any LocationFinder
  private let phone: any PositionSource
  /// Without settings a drive is always simulated.
  private let settings: DriveSettings?

  /// The three kinds of address search: the same address twice is only the same search
  /// within one kind.
  private enum Search: Hashable, Sendable {
    case stop(Address)
    case rest(Address)
    case destination(Address)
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

  init(
    search: PlaceSearch, router: Router, locationFinder: any LocationFinder,
    phone: any PositionSource = PhonePositions(), settings: DriveSettings? = nil
  ) {
    self.search = search
    self.router = router
    self.locationFinder = locationFinder
    self.phone = phone
    self.settings = settings
  }

  var route: DrivePath? { drive?.path }
  var isDriving: Bool { drive != nil }
  var routeIsForTrucks: Bool { drive?.forTrucks ?? false }
  var hasArrived: Bool { drive.map { drivenKm >= $0.path.totalKm } ?? false }

  /// Where you are, or where the truck is while driving.
  var truckPosition: Coordinate? {
    guard let drive else { return myLocation }
    let place = offRoad?.coordinate ?? drive.path.position(atKm: drivenKm)
    return Coordinate(
      latitude: place.latitude + slip.latitude, longitude: place.longitude + slip.longitude)
  }

  /// Which way the truck drives, in degrees from the north.
  var truckHeading: Double {
    guard let drive else { return 0 }
    let heading = offRoad?.course ?? drive.path.heading(atKm: drivenKm)
    return (heading + slip.heading + 720).truncatingRemainder(dividingBy: 360)
  }

  /// What you have to do next, if that is known: which way in degrees to the right, how far it is,
  /// and the street, the signpost or the name of the place.
  var next: (maneuver: Maneuver, degrees: Double, km: Double, text: String)? {
    // Off the route its turns help nobody; but before the first meter they say where to begin.
    guard !hasArrived, offRoad == nil || drivenKm == 0, let drive,
      let (maneuver, km) = drive.path.next(atKm: drivenKm) else {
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
  var limitKmh: Double? {
    hasArrived || offRoad != nil ? nil : drive?.path.limit(atKm: drivenKm)
  }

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

  /// Places to pick from while you type an address.
  func suggestions(for text: String) -> AsyncStream<[PlaceSuggestion]> {
    search.suggester.suggestions(for: text, near: searchCenter)
  }

  func addStop(_ address: Address) async -> AddressSearch {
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

  func addBreak(address: Address) async -> AddressSearch {
    await find(.rest(address), address) { addBreak($0) }
  }

  func chooseDestination(_ place: Place) {
    destination = place
  }

  /// For places that are not in the list of truck stops.
  func chooseDestination(address: Address) async -> AddressSearch {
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
    _ kind: Search, _ address: Address, use: (Place) -> Void
  ) async -> AddressSearch {
    let near = searchCenter
    return await searching.result(for: kind) { [search] in
      do throws(NoConnection) {
        switch address {
        case .typed(let text): return .success(try await search.find(text, near: near))
        case .suggested(let suggestion): return .success(try await search.find(suggestion))
        }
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

  /// A place the route stops before.
  struct ShortPlace: Identifiable, Equatable {
    let place: Place
    let km: Double
    let reason: ShortStop.Reason
    var id: String { place.id }
  }

  /// What the driver has to know before the drive starts.
  var shortPlaces: [ShortPlace] {
    guard let drive = waiting?.drive else { return [] }
    return drive.path.route.shortStops.filter { drive.places.indices.contains($0.place) }
      .map { ShortPlace(place: drive.places[$0.place], km: $0.km, reason: $0.reason) }
  }

  /// The driver has room to turn at the end of this dead end: then the route goes there. Starts the
  /// drive if that was the last question. False when there is no such route.
  func driveIntoDeadEnd(_ id: String) async -> Bool {
    if let index = stops.firstIndex(where: { $0.id == id }) {
      stops[index].intoDeadEnd = true
    } else if destination?.id == id {
      destination?.intoDeadEnd = true
    }
    return await startRoute()
  }

  /// Calculates the route over the roads and starts driving. False when that failed. A route that
  /// does not come to every place waits in `shortPlaces` first: starting again agrees with it.
  func startRoute() async -> Bool {
    guard myLocation != nil else { return false }
    let places = plannedPlaces
    let real = settings?.simulates == false
    if let waiting, waiting.real == real {
      begin(waiting.drive, real: real)
      return true
    }
    return await routing.result(for: .route) { [self] in
      // Since the app started you may have driven a long way.
      if real, let now = await freshPosition() { myLocation = now }
      return try? await router.route(
        through: (myLocation.map { [$0] } ?? []) + places.map(\.coordinate), trucksOnly: real,
        intoDeadEnds: Self.deadEnds(places))
    } use: { route in
      guard let route else { return false }
      let drive = Drive(route, places: places)
      if route.shortStops.isEmpty {
        begin(drive, real: real)
      } else if places == plannedPlaces {
        waiting = (drive, real)
      }
      return true
    }
  }

  private static func deadEnds(_ places: [Place]) -> Set<Int> {
    Set(places.indices.filter { places[$0].intoDeadEnd })
  }

  private func begin(_ new: Drive, real: Bool) {
    waiting = nil
    drivenKm = 0
    slip = Slip()
    offRoad = nil
    anchor = nil
    lastQuestion = nil
    #if DEBUG
      if let km = captureDrivenKm { drivenKm = km }
    #endif
    drive = new
    simulation = real ? nil : Simulation(new.path)
    tracker = real ? RouteTracker(new.path, places: new.goals) : nil
    speedKmh = simulation?.speed
    mapHeading = truckHeading
    follow()
  }

  func stopRoute() {
    if let last = tracker?.lastFix { myLocation = last.coordinate }
    drive = nil
    tracker = nil
    leaveRerouting()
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
      if let last {
        let seconds = min(now - last, Simulation.longestStep)
        if tracker == nil { drive(for: seconds) } else { followPhone(at: now, for: seconds) }
      }
      last = now
      guard isDriving, !hasArrived else { return }
    }
  }

  // MARK: - Driving for real

  /// Takes in where the phone is, until the truck has arrived or the drive or this is stopped.
  /// Does nothing in a simulated drive: then nothing asks the phone where it is.
  func runPhone() async {
    guard tracker != nil else { return }
    for await fix in phone.positions() {
      guard !Task.isCancelled, tracker != nil, !hasArrived else { return }
      take(fix)
    }
  }

  /// Where the phone is now; nil when it cannot find that out.
  private func freshPosition() async -> Coordinate? {
    if let good = await phonePosition() { return good }
    return try? await locationFinder.find()
  }

  /// A position of the phone from the first few seconds that is good enough to start from.
  private func phonePosition() async -> Coordinate? {
    let positions = phone.positions()
    return await withTaskGroup(of: Coordinate?.self) { group in
      group.addTask {
        for await fix in positions where fix.accuracy <= RouteTracker.worstAccuracy {
          return fix.coordinate
        }
        return nil
      }
      group.addTask {
        try? await Task.sleep(for: .seconds(5))
        return nil
      }
      defer { group.cancelAll() }
      return await group.next() ?? nil
    }
  }

  private func take(_ fix: Fix) {
    guard var tracker, let drive else { return }
    let event = tracker.take(fix)
    self.tracker = tracker
    // Too inaccurate or too old to say anything.
    guard tracker.lastFix == fix else { return }
    anchor = anchor ?? fix
    var here = fix
    here.course = tracker.course
    switch event {
    case .unsure:
      if offRoad != nil { glide { offRoad = here } }
    case .onRoute:
      leaveRerouting()
      anchor = fix
      if offRoad != nil {
        glide {
          offRoad = nil
          drivenKm = tracker.km
        }
      }
    case .offRoute:
      glide { offRoad = here }
      reroute(from: here, past: Array(drive.places.dropFirst(tracker.visited)))
    case .arrived:
      leaveRerouting()
      // No refresh of the screen follows any more: at once where the phone is.
      slip = Slip()
      offRoad = here
      drivenKm = drive.path.totalKm
      follow()
    }
    speedKmh = hasArrived ? 0 : fix.speedKmh
  }

  /// Asks for a route from here past what is left. Not when parked beside the road: only when the
  /// truck drives or has gone on, and not again before it is somewhere else. A question that
  /// failed is asked again after a while, also when the driver stands still to wait for it.
  private func reroute(from fix: Fix, past places: [Place]) {
    guard rerouting == nil else { return }
    let far = anchor.map { distanceKm($0.coordinate, fix.coordinate) >= 0.1 } ?? false
    if let last = lastQuestion {
      guard fix.time - last.time >= (last.failed ? 10 : 5), last.failed || far else { return }
    } else {
      guard far || RouteTracker.moves(fix) else { return }
    }
    anchor = fix
    lastQuestion = (fix.time, failed: true)
    notice = .newRoute
    rerouting = Task { [router] in
      let route = try? await router.route(
        through: [fix.coordinate] + places.map(\.coordinate), heading: fix.course,
        trucksOnly: true, intoDeadEnds: Self.deadEnds(places))
      guard !Task.isCancelled, isDriving else { return }
      rerouting = nil
      if let route { change(to: route, past: places, since: fix.time) }
    }
  }

  private func change(to route: Route, past places: [Place], since: Double) {
    let last = tracker?.lastFix
    let new = Drive(route, places: places)
    leaveRerouting()
    lastQuestion?.failed = false
    glide {
      drive = new
      drivenKm = 0
      offRoad = nil
    }
    tracker = RouteTracker(new.path, places: new.goals, since: since)
    // Meanwhile the truck drove on.
    if let last { take(last) }
    if let tracker, offRoad == nil, !hasArrived { glide { drivenKm = tracker.km } }
  }

  private func leaveRerouting() {
    rerouting?.cancel()
    rerouting = nil
    notice = nil
  }

  /// One refresh of the screen in a real drive.
  func followPhone(at now: Double, for seconds: Double) {
    guard isDriving, !hasArrived, let tracker else { return }
    if offRoad == nil {
      let next = tracker.shownKm(after: drivenKm, now: now, for: seconds)
      if abs(next - drivenKm) > 0.1 { glide { drivenKm = next } } else { drivenKm = next }
    }
    slip.fade(for: seconds)
    let blind = tracker.lastFix.map { now - $0.time } ?? .infinity
    // Standing still, the phone may have nothing new to tell for a while.
    let stands = tracker.lastFix.map { !RouteTracker.moves($0) } ?? true
    if blind > (stands ? 30 : RouteTracker.longestBlind) { speedKmh = nil }
    if notice != .newRoute { notice = blind > (stands ? 30 : 5) ? .searchingGPS : nil }
    turnMap(for: seconds)
    follow()
  }

  /// Changes where the truck is; on the map it glides there.
  private func glide(_ change: () -> Void) {
    let (place, heading) = (truckPosition, truckHeading)
    slip = Slip()
    change()
    guard let place, let now = truckPosition else { return }
    slip.heading = shortestTurn(from: truckHeading, to: heading)
    // Very far, as after a long tunnel: racing over the map there shows nothing.
    guard distanceKm(place, now) < 1 else { return }
    slip.latitude = place.latitude - now.latitude
    slip.longitude = place.longitude - now.longitude
  }

  // MARK: - Map

  /// The map turns after the truck: softly, and never so fast that you lose your way on it.
  private func turnMap(for seconds: Double) {
    let left = shortestTurn(from: mapHeading, to: truckHeading)
    guard abs(left) > 0.01 else { return }
    let turn = left * (1 - exp(-seconds / 0.35))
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
    guard let truckPosition else { return }
    let move = CameraMove.follow(truckPosition, heading: mapHeading)
    // Standing still there is nothing to do for the map.
    if move != camera { camera = move }
  }
}

private struct Drive {
  let path: DrivePath
  /// The stops and the end it goes to.
  let places: [Place]
  let durationMin: Double
  let forTrucks: Bool

  init(_ route: Route, places: [Place]) {
    path = DrivePath(route)
    self.places = places
    durationMin = route.durationMin
    forTrucks = route.forTrucks
  }

  /// Where the truck goes for each of the places.
  var goals: [Coordinate] { path.route.goals(places.map(\.coordinate)) }
}

private struct Slip {
  var latitude = 0.0, longitude = 0.0, heading = 0.0

  mutating func fade(for seconds: Double) {
    guard latitude != 0 || longitude != 0 || heading != 0 else { return }
    let left = exp(-seconds / 0.4)
    self = Slip(latitude: latitude * left, longitude: longitude * left, heading: heading * left)
    // Less than a centimeter and a tenth of a degree.
    if abs(latitude) < 1e-7, abs(longitude) < 1e-7, abs(heading) < 0.1 { self = Slip() }
  }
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
