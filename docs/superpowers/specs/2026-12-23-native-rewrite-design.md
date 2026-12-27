# Trucky as two native apps: design

Status: approved by Chris on 2026-12-23
Date: 2026-12-23
Branch: `native-rewrite`, started from `dev` at commit `6d2a51b`

## Why

Trucky is now one React Native app built with Expo. Expo adds a lot of overhead, and
building natively has its own advantages. So Trucky becomes two native apps: one in Swift
for iOS, one in Kotlin for Android.

**The rule that follows from this:** use what Apple and Google provide. Add an outside
library only when there is no reasonable alternative.

## What was decided

Decided by Chris:

- Two separate apps, with no shared code.
- iOS first, then Android.
- The app is a 1:1 copy of the original. Sophie checks it when it is finished.
- The truck is a new model made with ChatGPT Astra 6.3: Kestrel. Chris decided on 2026-12-24
  that it goes into the new apps right away. It is the one thing that differs from the original.
- The order of work starts with a small throwaway test of the painted 3D truck on both
  platforms.

Everything marked **(my call)** below was filled in by Claude and is open to correction.

## Goals

1. An iOS app that looks and works 1:1 like the Expo app on an iPhone at commit `6d2a51b`.
2. Early proof that the painted truck can be made on both platforms.
3. An Android app that matches the finished iOS app.
4. A truck model that can be replaced without rewriting the garage.

This document covers goals 1, 2 and 4 completely. For goal 3 it only fixes the main choices.
Android gets its own design document once iOS is finished.

## Not part of this

- New features. Season, cabin, XP, levels and friends stay previews with example data.
- The Rust server, accounts and syncing.
- A trailer. `trailerPaint` is stored today but nothing uses it, so it is dropped.
- Spoken directions, warning sounds, and driving on while the app is in the background.
- Moving saved data over from the Expo app. You choose your truck and profile again.
- App Store and Play Store release.
- Making the new truck models, or choosing between several trucks in the garage.

## What would make this a failure

- Someone who knows the original sees a difference in a screen, a color, an icon or an animation,
  other than the new truck.
- The truck looks worse than in the current app.
- The app collects outside libraries until it has the overhead we wanted to get rid of.
- Anything other than the map, the route with its directions and speed, and the small drive bar is
  reachable while driving.
- User-facing text that exists in only one language.

## Approaches considered

| Approach | Good | Bad |
|---|---|---|
| **iOS first, then Android (chosen)** | Design questions are settled once. Android can follow a finished app. | No usable Android app until later. |
| Both at once, screen by screen | Both phones can be tested throughout. | Every design change is made twice while things still move. |
| Map and route first on both, garage later | Fastest to something you can drive with. | The hardest part comes last. |

The weak spot of the chosen approach is finding out late that the truck does not work on
Android. That is why the 3D test covers both platforms before anything else is built.

## Repository

The Expo code stays on this branch as the reference, and is deleted when both apps are done.

```
ios/            the iOS app (new)
android/        the Android app (new, later)
src/, App.tsx   the Expo app: reference only, no more changes
assets/         original pictures and the truck model
```

To do first, before any app code:

- Remove `/ios` and `/android` from `.gitignore`. Git ignores them now, so new code would
  silently not be committed. Add the usual ignore rules for Xcode and Gradle.
- `CLAUDE.md`: describe the two native apps instead of Expo, and allow the `native-rewrite`
  branch. The Git, language and safety rules stay as they are.
- `AGENTS.md`: replace the Expo instructions, including the rule never to touch `ios/` and
  `android/`, with how to build and test the native apps.
- `.claude/settings.json`: turn off the Expo plugin.

**Changes on `dev` (my call):** the rewrite copies the app as it was at `6d2a51b`. If `dev`
changes in the meantime, those changes are listed and carried over at the end of the iOS work.

**Merging (my call):** `native-rewrite` goes to `dev` with a pull request once both apps are
done and Sophie agrees. Not after iOS alone: until Android is finished, the Expo app on `dev`
is the only Android version, and Expo treats `ios/` and `android/` as its own folders. It can
delete them or build the wrong project.

## Step 1: the 3D truck test

Throwaway code, outside `ios/` and `android/`, not committed. It answers one question: can we
get the look of the current garage on each platform?

Each test shows the truck on the garage picture, slowly turning, with:

- normal paint and metallic paint
- the stripes, flames and blotches patterns
- chrome parts, and the ring on the tires, including the glowing one
- headlight beams
- a still picture with a see-through background, for the truck on the map

**iOS** uses RealityKit. Known facts:

- RealityKit does not read `.glb`, so `assets/models/trucky-tractor.glb` is converted to USDZ.
  Blender and Apple's `usdchecker` are both available.
- All patterns are calculated from the position on the model: y up, front at z = -3.75, sides
  at x = ±1.31, roof at y = 3.54. Blender turns the axes when it exports. The test must
  confirm that positions inside the shader still match these numbers.
- The patterns become a Metal surface shader on `CustomMaterial`. The pattern color and number
  are passed to the shader per material, and so are the settings of the tire ring. From iOS 18
  a material can take its own set of values (`withMutableUniforms`).
- For a 1:1 look the shader can do the lighting itself with the formulas three.js uses
  (`CustomMaterial` in its `unlit` mode). RealityKit's own lighting would look different. The
  test must also check that RealityKit's tone mapping does not change the colors.
- The garage reflections are generated by `src/three/garageReflections.ts` and become the
  environment light. The same formula is used to make that image.
- The camera uses a cut-out of a larger picture (`garageCamera`). On iOS 18 this is possible
  with `ProjectiveTransformCameraComponent`.
- The still picture is made with `RealityRenderer` (iOS 18 and up).

**Android** uses Filament, Google's 3D engine, which reads `.glb` directly. The patterns
become a Filament material.

**To install first:** Xcode's Metal Toolchain (`xcodebuild -downloadComponent MetalToolchain`),
without which no shader can be compiled, and Filament's material compiler (`matc`).

**Where it runs (my call):** iOS on a real iPhone; an iPhone 15 Pro is already paired with this
Mac. Android on an emulator for the look, and on a real phone if one is available. An emulator
says nothing useful about speed.

**When it passes:**
- **Look:** screenshots next to the current app, covering everything in the list above. Chris
  sees no difference that matters at normal size on a phone.
- **Speed:** on the iPhone it stays at 60 frames per second for 10 minutes with every accessory
  and all lights on, without the phone reporting that it is too hot.

**If iOS fails:** there are two fallbacks: our own Metal drawing code (no library, but more
work) or Filament on iOS too (an outside library). Chris chooses. **If Android fails:** Chris
decides whether to go on with iOS anyway.

The test uses the current model. It does not wait for the new ones.

### Result of the test

Decided by Chris on 2026-12-23: the truck looks the same as in the original, and **iOS uses
RealityKit**. The fallbacks are not needed.

| | iOS (RealityKit) | Android (Filament) |
|---|---|---|
| 17 pictures next to the original | mean difference at most 0.78% | at most 0.74% |
| 10 minutes with everything on | iPhone 15 Pro: 60 pictures per second, none dropped, never warm | not tested on a real phone |
| First start after installing | 5.5 seconds until the truck appears, later under 0.5 | about 4 seconds, on the emulator |

What the real apps have to do differently from the test:

- Show the garage photo at once and let the truck appear when it is ready.
- Turn the truck by elapsed time, not per picture. A 120 Hz phone would turn it twice as fast.
- Take the numbers of the blotches pattern from a table made in normal code. Graphics chips
  round differently, and the patches change shape.

Two small differences remain on iOS. The garage photo is slightly lighter behind a light beam
than in the original. And seen from behind, part of the headlight beam is missing in our
captures of the original; its own calculations say there is light, so the new app shows it.

Before the Android garage is built, Filament has to pass the same speed test on a real phone.

## Step 2: the iOS app

### Basics (my calls)

- Swift 6, SwiftUI, iOS 26 and up: on iOS 18, RealityKit writes outside its own memory on every
  frame, which made drawings fail and the app crash now and then. iPhone XR, XS and XS Max cannot
  run iOS 26, so they cannot run the app.
- iPhone and iPad, portrait, always dark. As in the original, iPad has no layout of its own.
- A normal Xcode project in `ios/`, no project generator and no outside packages.
- App name Trucky, with the current icon and start screen color `#091224`.
- Saved choices are stored on the phone with `UserDefaults`.

### Parts

Each part has its own folder and can be understood without reading the others.

| Part | What it does | Based on |
|---|---|---|
| `App` | Start, loading screen, tabs, hiding the tabs while driving | `App.tsx`, `LoadingScreen`, `TabBar` |
| `Design` | Colors, text styles, sizes, buttons, glass cards, option tiles | `theme.ts`, `ui.tsx`, `options.tsx`, `GradientButton` |
| `Route` | Places, distance, search, truck stops, route, simulation. No screens. | `src/route/` |
| `Map` | Map, pins, route line, route panel, drive bar, truck marker | `MapScreen`, `RoutePanel`, `DriveBar`, `MapPin`, `TruckMarker` |
| `Truck` | The 3D truck: model, paint, patterns, accessories, lights, wheels, map picture | `src/three/` |
| `Garage` | Choosing how the truck looks, and saving it | `GarageScreen`, `storage/garage.ts` |
| `Profile` | Profile, settings, picture picker, skies | `ProfileScreen`, `SettingsScreen`, `AvatarPickerScreen`, `Avatar*` |
| `Previews` | Season and cabin with example data | `SeasonScreen`, `CabinScreen`, `previewData.ts` |

`Truck` only receives a finished look (colors, pattern, parts), as `TruckLook` does today. It
knows nothing about the garage or about saving.

### Replacing the truck model

Now the measurements of the model are spread over `livery.ts`, `truckExtras.ts`, `wheels.ts`
and `garageScene.ts`. In the new app they sit in **one truck description** per model: the size,
the front, sides and roof, where the headlights and accessories go, the axles and wheel sizes,
and which part of the model is the paint, rims, tires and lamps. The other code reads that
description and holds no measurements of its own. A new model then means a new model file and a
new description. There is one truck at a time.

What a new model must have, to work with the garage:

- A `.glb` file, facing -z, standing on y = 0, about as long as the current one (8 units).
- **Separate parts** for at least the cab paint, rims, tires and headlights. If it is one fused
  piece, the paint and the wheels cannot be changed separately, and it has to be cut up in
  Blender first.
- Round wheels standing straight, so the ring on the tires fits.
- A similar level of detail: the current model has about 19,000 points and is 600 KB.
- Permission to use it in an app that may be sold.

**The truck of the new apps: Kestrel.** Checked on 2026-12-24:

- The files in `assets/models/kestrel/` meet everything above, for both platforms: 24,060
  triangles, and 5,584 more for all seven accessories.
- The accessories are files of their own that hang on fixed points of the truck. The app no longer
  builds them itself. `kestrel.json` is the truck description.
- Each part has its own origin, so the app moves the patterns along with it.
- The patterns are calculated from the shape and fall differently on this cab. The side stripes
  stop before the front corners.
- Metallic paint and chrome need one addition: narrow edges look dotted unless the reflection is
  averaged there.
- The old truck stays in the tests, to prove that paint, patterns, wheels and lights are drawn as
  in the original.

### Behavior that must stay the same

**Start.** The loading screen shows for at least 1.6 seconds and until the map knows your
location or was refused, with a maximum of about 6 seconds.

**Planning.**
- Add stops by name or address, move them up, remove them, add breaks, choose an end point.
- Customer stops are numbered; breaks are not.
- Search near the last stop, or near you if there are none. Order: Photon, Photon with a space
  between letters and numbers, then Apple's own address search.
- Truck stops within 25 km, at most 15, nearest first, from our own server. If it does not answer,
  two public Overpass servers, the second asked 3 seconds after the first instead of 20.
- The panel starts folded, and unfolds or folds by tapping or dragging.
- The map zooms so that all points stay visible above the panel.

**Route.** From our own routing server, with truck rules (see "Routing server"). If that server
does not answer or does not know the area, the OSRM demo server gives a car route, as now.

**Driving.**
- The truck moves along the route at 80 km/h, 30 times faster than real time.
- The map follows it. Only the map, the route with its directions and speed, and the drive bar are
  visible. See "Directions, speed and real driving".
- The drive bar shows the time and distance left, then "arrived".

**Garage.** Everything in `GarageScreen`: 20 paints in two rows, four liveries with five
colors, seven accessories that can be combined, light color or off, five rims, four tires.
Changes only count after Save. The truck on the map is redrawn after saving.

**Profile.** Name (at most 30 characters), about text (at most 140), 42 characters, 7 skies.

### 1:1 with the original

Colors, sizes, spacing, texts, icons, animations and the way screens open are all copied.

- **Icons:** the same MaterialCommunityIcons, included as a file. Not Apple's SF Symbols.
- **Screens:** settings and the picture picker open over the profile, as they do now.
- **Checking it:** before building, the Expo app runs in the simulator and every screen and state
  is captured there. Each new screen is put next to its capture on the same simulated iPhone.
  Maps, blur and text may differ by a few pixels; anything else is a mistake to fix.

Only these things differ:

- **Routes and truck stops come from our own server,** with truck rules (see "Routing server").
- **The location question, the default name "Driver" and the season theme "Retro Trucks" get
  translated.** They exist only in English now, which breaks the language rule in `CLAUDE.md`.
- **Saved choices use names, not positions (my call).** Today a paint is stored as its place in a
  list, so the list may never be reordered. A fixed name such as `racing-red` removes that
  limit. Android and the later server can use the same names.
- **Labels for screen readers** are added to buttons that only have an icon.

Faults of the original that are not copied, decided by Chris on 2026-12-26:

- **The simulated drive is smooth.** The original moves the truck 133 meters every 0.2 seconds, and
  the map jumps along with it. The speed is the same.
- **Pins and truck stand on their place.** In the original the truck stands next to the blue line,
  and the ring around it is flat instead of round.
- **The "Apple Maps" logo and "Legal" stay in sight** above the cards on the map. Apple requires it.
- **Without internet the address search says so,** instead of "Address not found".
- **A location that is allowed later in Settings** is found without starting the app again.
- **Long texts stay inside their card:** "arrived" in the drive bar, and the about text of the profile.
- **Starting a drive always shows the map.** In the original another tab can stay in front of it.
- **`maps.mail.ru` is not asked for truck stops.** That server is in Russia, and would get to see where
  the driver is.

### Places offered while you type

Asked for by Chris on 2026-12-26. The original has none of this either.

- **From the third letter on,** at most four places appear under both address fields: a stop, and a
  place of your own for a break or the end point. A tap adds the place at once, without the button.
- **They come from Apple's maps** (`MKLocalSearchCompleter`), as in Chris's driver app: free, without a key, and made
  for half a word. Photon, asked for "stationsw", gives the same street in Bunnik three times.
- **Nearby first:** within 50 km of the last stop, or of you if there are none; places further away
  come after that. The driver app looks within 200 km, but then Apple no longer puts the nearest street first.
- **The button and its search stay as they were,** for a full address and for when Apple offers nothing.
- What you type goes to Apple while you type, with the area to look in.
- The places know nothing of trucks; the route does.

### A truck never has to back out

Asked for by Chris on 2026-12-27: "no route ever puts a truck in a position that they need to back out".
Valhalla lets every vehicle turn round on the road at a stop; measured, that happened at two of three
addresses. The server now plans truck routes like this (`traffic/forwards.py`):

- **After a stop the truck drives on,** round the block if need be.
- **Before a dead end the route stops,** just before the last junction from which the truck can still
  leave forwards. About one in four addresses is in one; measured, that is 20 to 890 meters before the
  address, mostly around 180.
- **A street closed to trucks:** the route stops at the nearest street within 200 meters that is open to
  them, instead of giving no route.
- **The driver decides, before the drive starts** (Chris's choice). After "Start route" a card names the
  places the route does not come to, and how far before them it stops. "Start route" again agrees.
  "Drive to the address anyway" is for a driver who knows that there is room to turn, as in the yard of a
  warehouse; the app keeps that for as long as the place is in the plan.
- **When it finds no safe place** it says that a truck may have to turn or back out there.
- **What the map does not know** the server does not know either: turning circles, yards, and streets
  that are too narrow. A truck that is in a dead end already gets a route out of it. And the car route of
  a simulated drive, when our server does not answer, does not look at any of this.
- The app waits 20 seconds for the server: right through Europe these checks take 5 to 6 seconds, a normal
  route takes half a second to a second.

### Directions, speed and real driving

Asked for by Chris on 2026-12-26, the same as in Chris's driver app. The original has none of
this, so Sophie checks it as something new.

- **Directions** at the top while driving: an arrow, the distance and the street or signpost of the
  next turn. At a stop or the end: its name. They come from our own server in the app's language.
- **Speed limit** as a round sign on the left, and your own speed below it, red when it is over the
  limit. The server gives the limit for cars. The sign shows the lowest of that and what a truck of
  40 tonnes may drive in that country, on a motorway or elsewhere. Where two sources differ, the
  lowest counts. Unknown country: 80, but see "Routing server". Unknown limit of a road: no sign.
- **The map turns** with the road, so ahead is up. It stays flat (the driver app tilts it), and the truck
  stands below the middle so more of the road ahead is in view.
- **The small truck** is seen from behind while driving, and points where it drives. Before a drive
  it looks as before.
- **The simulation** drives as fast as the limit allows, at most 80. Around turns it runs 5 times
  faster than real life instead of 30: in a town the turns would otherwise pass in under a second.
  The sharper the road bends, the slower it goes, so that the map can turn along.
- **Settings get a "Developer" card** with the switch "Simulate driving", on by default. Off: the
  drive follows the phone's own position. It leaves the route? Then a new one is planned from there
  past the stops that are left. It needs our server: a car route could lead a truck under a low
  bridge, so without a truck route the drive does not start.
- **In a real drive** a position counts when it is within 50 meters sure. Three in a row beside the
  route mean that the truck left it. A stop counts as visited on the route itself, or when the truck
  stands within 150 meters of it, because parking is often beside the road. Passing by at speed is no
  visit, and a stop is never skipped: a new route goes past it again until the truck has been there. In a tunnel the truck drives on for 3 seconds and then waits; the card at the
  top says that it searches for GPS, or that a new route is being planned.
- Real driving works while the app is open: it does not follow the phone in the background.
- Without our server the simulation still drives a car route, without directions and limits.

Approaches for the directions: read them from the answer of our server (chosen: they are in it
already, in four languages), or take Ferrostar, the library of the driver app. That one also draws its own map
and would replace Apple's map and most of what is built.

Sources for the truck limits: DHL Freight "Truck speed limits in Europe" (2024) and the list of legal
limits of OpenStreetMap (`westnordost/osm-legal-default-speeds`).

### Texts

The texts in four languages move from `translations.ts` to one Xcode String Catalog, using a
one-time script so nothing gets mistyped. The phone's language decides, with English as the
fallback.

- Of the 120 texts, 117 move. `truck`, `trailer` and `longHaul` are not used anywhere. `remove` is
  not used either, but becomes the screen reader label of the remove button.
- Two texts sit outside the translations today and are added in all four languages: the default
  name "Driver" and the season theme "Retro Trucks".
- Paint names stay English, as they are now.

### Routing server

Decided by Chris on 2026-12-23: the app uses the routing server of Chris's driver app
(Valhalla, with a traffic service in front of it), adjusted for trucks. The
OpenRouteService key is not needed any more.

- **Truck size:** 4.0 m high, 2.55 m wide, 16.5 m long, 40 tonnes, 11.5 tonnes per axle, 5 axles
  (my call: the largest normal truck with trailer in Europe). It can become a setting later.
- **Top speed 90 km/h**, the limiter in European trucks. Tested: with 80 the server leaves the
  motorway for provincial roads, because those are then just as fast.
- **Closures:** the traffic service now ignores closures that only apply to trucks or tall
  vehicles. For trucks they have to count. Nothing changes for the driver app.
- **Truck stops** come from the same map data, because this is what was slow: of the three public
  servers one was broken, one refused, and one sometimes gave no answer for 25 seconds.
- **Area:** all of Europe, since 2026-12-27. Everywhere else, and when the server does not answer, the
  app falls back to a car route and the public truck stop servers. Current closures are known for the
  Netherlands only.
- **Known limit of this map:** it has no country for the Netherlands, Norway, Slovakia, Spain and the
  United Kingdom. The speed sign uses 80 there, which is right for the first three; Spain and the United
  Kingdom the app tells by the position.
- **Real driving** has no silent fallback to a car route. A car route can lead a truck under a low
  bridge. For the simulated drive it is fine.

**Running it online:** since 2026-12-26, with https and a key against use by strangers. The app sends
the key only to this server. The server writes down no positions, also when something goes wrong. How it
is set up is in `online/README.md` of its own repository.

It is a DigitalOcean droplet in Amsterdam, chosen by Chris: 4 GB of memory and 80 GB of disk, $24 a
month. It only holds the finished map, 35 GB for all of Europe with 6455 truck stops. That map was made in
15 hours on a second, temporary droplet with 8 GB of memory and 160 GB of disk. The map does not renew
itself: for newer roads it has to be made again.

The address and the key of the server are build settings (`ios/Config/Local.example.xcconfig`). A phone can only reach a server on this Mac over the
same Wi-Fi, so for use elsewhere it has to run somewhere on the internet, with https.

### When something goes wrong

The current messages stay: location refused, address not found, truck stops not loading (with
"Try again"), and route failed. If the 3D truck does not load, the garage keeps working
without it, and the map shows a layered picture as in `assets/truck-layers`, made again from Kestrel.

### Testing

- **Automatic tests for `Route`:** distance, position along the route, stop numbers, fixing
  capitals, reading the answers of all four services, and moving on to the next server when
  one fails. Tests use saved example answers and never call the real services.
- **Automatic tests for saving:** save and load, missing fields, and unknown names falling
  back to the default.
- **Automatic test for texts:** every text exists in all four languages.
- **By hand, in the simulator:** each screen next to its capture of the Expo app, and once
  through the whole app in each of the four languages.
- **On a real iPhone:** the garage, for speed and heat as in step 1, the location question, and
  a truck route from the routing server.

### Order

1. Capture every screen of the Expo app
2. Project, `Design`, tabs and loading screen
3. `Route` with its tests
4. `Map`: planning, then driving
5. `Truck`, then `Garage`, then the truck on the map
6. `Profile`
7. `Previews`
8. Compare everything with the captures and carry over changes from `dev`
9. Sophie checks the finished app

The iOS app is finished when everything under "Behavior that must stay the same" works on a
real iPhone, every screen matches its capture, the automatic tests pass and Sophie has approved
it. Android starts after that (my call), so it copies a version Sophie agrees with.

## Step 3: the Android app

Fixed now: Kotlin, Jetpack Compose, Google Maps, Filament for the truck, and the same parts,
names and behavior as iOS. Google Maps needs an API key from a Google Cloud account.

The rest is decided in its own design document after iOS.

## Needed from people

- **Sophie:** agreement with the extra branch, because `CLAUDE.md` allows only `main` and `dev`.
- **Sophie, at the end:** a check of the finished iOS app. It gets on Sophie's phone with a cable
  and this Mac, or with TestFlight and a paid Apple developer account. To be chosen by then.
- **App ID:** `nl.lekkerontwerp.truckapp`, chosen by Chris.
- **The DigitalOcean account and a web address for the routing server,** before Sophie or anyone else
  uses the app away from this Mac.
- **A Google Maps key:** only for the Android step.

## Left to the builder

- SwiftUI `Map` or a wrapped `MKMapView`, whichever handles the camera and route line well.
- How the glass effects are made, as long as they match the captures.
- Converting the truck model, as long as positions match the numbers under step 1.
- File layout inside each part.
