# Directions, speed and real driving: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan
> task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While driving, the iOS app shows the next turn, the speed limit and your speed, the map and
the small truck point the way you go, and a developer switch makes the drive follow the real phone.

**Architecture:** `Router` reads turns and limits from the answer of our own server. `DrivePath` knows
for every kilometer the place, direction, limit and next turn. `MapModel` moves along it: by the clock
(`Simulation`) or by the phone (`RouteTracker`). `MapCanvas` turns the map, `DriveSigns` shows the rest.

**Tech stack:** Swift 6, SwiftUI, MapKit, Core Location, Swift Testing. No new libraries.

**Spec:** `docs/superpowers/specs/2026-12-23-native-rewrite-design.md`, "Directions, speed and real driving".

## Global constraints

- iOS 26.0. Every text in en, nl, de and fr, in `Localizable.xcstrings`; none in the code.
- While driving only the map, the route with its directions and speed, and the drive bar.
- `src/`, `App.tsx`: reference only. The API key is never printed or committed.
- The simulation is on by default. Without the switch nothing asks the phone where it is during a drive.
- Real driving never uses a car route.

## Review focus

- A route answer without, or with broken, directions: the route still counts, without signs.
- Parked beside the road at the start: no endless new routes.
- A stop reached on a parking lot beside the road is not visited again by the next route.
- No GPS for a while (tunnel): the truck stops after 3 seconds and goes on without a jump back.
- Two parts of the route over the same road: the truck does not jump to the later one.

## Tasks

### Task 1: turns and limits from the server
**Files:** create `ios/Trucky/Route/Maneuver.swift`, `ios/Trucky/Route/TruckLimits.swift`,
`ios/TruckyTests/DirectionTests.swift`; modify `Route/Router.swift`, `ServiceTests.swift`.
**Produces:** `Maneuver { kind: .turn(Double) | .roundabout(exit: Int?) | .arrive, text, spoken, at, end }`;
`Route.maneuvers: [Maneuver]`, `Route.limits: [Double?]` (one per piece of the path, km/h),
`Route.legEnds: [Int]`; `TruckLimits.limit(sign:country:motorway:) -> Double?`;
`Router.route(through:heading:trucksOnly:)`.
- [x] Tests on a recorded answer with a stop (Utrecht, Breda, Antwerp): kinds, texts, places, limits
  130 → 80 in the Netherlands and 120 → 90 on a Belgian motorway, `legEnds`; broken directions keep the
  route; `trucksOnly` throws instead of asking OSRM; the question holds language, filters and heading.
- [x] Implement, tests pass, commit.

### Task 2: the drive knows its road
**Files:** modify `Route/DrivePath.swift`; create `Route/Simulation.swift`; test `DirectionTests.swift`.
**Produces:** `DrivePath(Route)`, `heading(atKm:) -> Double`, `limit(atKm:) -> Double?`,
`next(atKm:) -> (maneuver: Maneuver, km: Double)?`, `turn(of:) -> Double`, `stopKms: [Double]`,
`nearest(to:from:to:) -> (km: Double, meters: Double)`; `Simulation.step(path:km:speed:seconds:)`.
- [x] Tests: headings before, in and after a corner; a roundabout stays next until its exit; limits;
  30 times faster far from bends and 5 times near them; never above the limit. Implement, commit.

### Task 3: the truck from behind
**Files:** `Truck/GarageCamera.swift`, `Truck/TruckRenderer.swift`, `Garage/MapTruck.swift`,
`Map/TruckMarker.swift`, `MapTruckTests.swift`.
**Produces:** `TruckCamera.drive`; `final class TruckPictures { parked, driving: UIImage }`;
`MapTruck.pictures`.
- [x] Test: both pictures differ, nothing cut off at the edges, the front points up. Implement, commit.

### Task 4: the map turns
**Files:** `Map/MapCanvas.swift`, `Map/Glide.swift`, `Map/MapModel.swift`, `MapViewTests.swift`.
**Produces:** `CameraMove.follow(Coordinate, heading: Double)`, `MapLayers.truckHeading: Double?`.
- [x] Tests: what is ahead is straight above the truck, the truck stands at the same place on the
  screen for every heading, the marker points along the road, a stop turns the map back to the north,
  the glide ends turned. Implement, commit.

### Task 5: the signs
**Files:** create `Map/DriveSigns.swift`, `Map/TurnArrow.swift`, `TruckyTests/SignTests.swift`; modify
`Map/MapScreen.swift`, the texts.
**Produces:** `DriveSigns(model:)`, `turnDistanceText(_ km: Double) -> String`.
- [x] Tests: distances as text, red over the limit, nothing without directions, texts fit at the
  largest text sizes on the narrowest screen. Implement, commit.

### Task 6: the switch and real driving
**Files:** create `App/DriveSettings.swift`, `Route/RouteTracker.swift`, `Map/PhonePositions.swift`,
`TruckyTests/RealDriveTests.swift`; modify `Profile/SettingsScreen.swift`, `Map/MapModel.swift`,
`App/RootView.swift`, the texts.
**Produces:** `DriveSettings.simulates: Bool`; `Fix { coordinate, accuracy, speedKmh, course, time }`;
`protocol PositionSource { func positions() -> AsyncStream<Fix> }`; `RouteTracker.take(_:) -> Event`.
- [x] Tests: each line of the review focus above, arrival, new route past the stops that are left,
  switch saved and on by default, no car route. Implement, commit.

### Task 7: check
- [ ] Full suite on iOS 27 and 26; a simulated drive and a real one with `simctl location` in the
  simulator, also off the route; pictures; one fresh reviewer; notes for Sophie; install on the phone.
