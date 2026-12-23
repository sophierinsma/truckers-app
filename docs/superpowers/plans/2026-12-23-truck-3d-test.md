# 3D Truck Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Find out whether RealityKit (iOS) and Filament (Android) can draw the garage truck 1:1 like the Expo app, and fast enough on a real iPhone.

**Architecture:** Three small throwaway apps draw the same list of scenes to PNG files: the original three.js code, a RealityKit app and a Filament app. A script puts the pictures side by side and measures the difference. The native shaders do not use the engine's lighting; they repeat the formulas of three.js 0.162.

**Tech Stack:** Expo SDK 58 (reference), Swift 6 with RealityKit and Metal, Kotlin with Filament 1.82.0, Blender 5.2.1, Node 22.

**Spec:** `docs/superpowers/specs/2026-12-23-native-rewrite-design.md`, "Step 1: the 3D truck test"

**After this:** the plan for the iOS app is written once this test has chosen the 3D engine.

## Global Constraints

- Everything lives in `spike/`, listed in `.git/info/exclude`. Nothing in this plan is committed, and no file outside `spike/` changes except that one line.
- The Expo code in `src/` is read, never changed. The reference app is a copy in `spike/expo/`.
- iOS 18.0 minimum. No outside Swift packages.
- The test uses the current model, `assets/models/trucky-tractor.glb`.
- Positions in shaders are model positions: y up, front z = -3.75, sides x = ±1.31, cab roof y = 3.54.
- All model measurements sit in one `TruckDescription` per app, as the design asks for the real app.
- Pictures are 1179 × 1050 px (the 393 × 350 pt garage view at 3x), see-through where there is no truck.
- Colors are compared as sRGB, with no tone mapping: three.js runs with its default, `NoToneMapping`.
- App ID for the test: `app.trucky.trucktest`.

## Scenes

`spike/scenes.json` is read by all three apps. Paint and color numbers are places in the lists in `src/mock/previewData.ts`. Every scene is drawn at turntable angles 0.6 and 3.9 rad, with animation time 0.

| Name | Paint | Livery, color | Accessories | Light | Rims, tires |
|---|---|---|---|---|---|
| `white-plain` | 1 | none | none | off | steel, standard |
| `red-plain` | 2 | none | none | 0 | black, whitewall |
| `gold-metal` | 11 | none | none | 0 | gold, redLine |
| `blue-stripes` | 0 | stripes, 2 | none | 1 | chrome, standard |
| `red-flames` | 2 | flames, 2 | none | 2 | paint, standard |
| `green-blotches` | 6 | blotches, 3 | none | off | steel, neon |
| `everything` | 0 | flames, 0 | all seven | 3 | chrome, neon |

Three extra pictures, 432 × 432 px, use the map camera from `mapTruckScene.ts` with the beams hidden: `map-white-plain`, `map-blue-stripes`, `map-everything`. That makes 17 pictures per app.

## Review Focus

- **Another screen width:** the truck must stay on the platform. Task 3 adds a 440 × 350 pt picture.
- **Changing the look while it turns:** the new look shows in the next frame, without flicker. Task 5.
- **Going to the background and back:** drawing stops and resumes, without a crash. Task 5.
- **Very dark or light metallic paint:** patterns stay visible. Task 4 adds paints 16 and 19 with stripes.
- **A converted model with turned axes:** everything looks fine until a pattern is on. Task 2 checks the measurements.

---

### Task 1: Reference pictures from the original

**Files:**
- Create: `spike/scenes.json`, `spike/expo/` (copy of the app), `spike/expo/CaptureApp.tsx`, `spike/compare.mjs`
- Modify: `.git/info/exclude` (add `/spike/`)

**Interfaces:**
- Produces: `spike/out/expo/<scene>-<angle>.png` (`0.6` or `3.9`) and `spike/out/expo/map-<scene>.png`
- Produces: `node spike/compare.mjs <ios|android>`, which writes `spike/out/<app>-sheet.png` (original, new, difference) and prints the mean difference per picture

- [ ] **Step 1:** Add `/spike/` to `.git/info/exclude`. Write `scenes.json` from the table above. Run `git status --short`; `spike/` must not be listed.
- [ ] **Step 2:** Copy the tracked files to `spike/expo/` with `git archive 6d2a51b | tar -x -C spike/expo`, and run `npm ci` there.
- [ ] **Step 3:** Write `CaptureApp.tsx` and point `spike/expo/index.ts` to it. It builds the scene with the original `buildGarage`, `garageCamera`, `loadTruck`, `applyLook` and `truckShadow`, the same way as `Truck3D.tsx` (turntable at z = -1.2, scale `TRUCK_SCALE`). It sets the angle, calls `animate(0)`, renders, and saves with `GLView.takeSnapshotAsync`. The map pictures use `mapTruckScene` and `setBeams(false)`. It logs each file path.
- [ ] **Step 4:** Make a simulator for this test only: `xcrun simctl create "Trucky Test" "iPhone 15 Pro"` with iOS 27.0. The other simulators on this Mac belong to other projects. Run the capture app there in Expo Go, and copy the 17 files to `spike/out/expo/`. If the simulator draws them wrong or not at all, use Expo Go on the paired iPhone.
- [ ] **Step 5:** Write `compare.mjs` with `pngjs`. The difference is the mean of |a - b| over R, G and B, as a percentage, counted only where either picture is not see-through.
- [ ] **Step 6:** Check the script: comparing `out/expo` with itself prints `0.0%` for all 17.
- [ ] **Step 7:** Look at every picture. Compare `everything-0.6.png` with the garage in the running original, to be sure the reference is right.

### Task 2: The truck model for iOS

**Files:**
- Create: `spike/convert_model.py`, `spike/ios/project.yml`, `spike/ios/App/TruckDescription.swift`, `spike/ios/Tests/ModelTests.swift`

**Interfaces:**
- Produces: `spike/ios/App/truck.usdz` and `struct TruckDescription` with `static let current`
- Produces: `func loadTruck(_ d: TruckDescription) async throws -> Entity`, with parts found by the names in `TruckDescription`

- [ ] **Step 1:** Install the Metal compiler: `xcodebuild -downloadComponent MetalToolchain`. Check with `xcrun metal --version`.
- [ ] **Step 2:** Make the Xcode project with the installed `xcodegen`: an app and a test target, iOS 18.0.
- [ ] **Step 3:** Write `TruckDescription` with the numbers from `livery.ts`, `truckExtras.ts`, `wheels.ts` and `garageScene.ts`: front, sides, roof, headlight positions, accessory positions, axles (y 0.64; z -1.83, 1.38, 2.92), and part names. Part names are lists, one for each role: `paint: ["head_paint"]`, `rims: ["wheels"]`, `tires: ["tyres"]`, `lamps: ["light_emit"]`. The coming Kestrel model has several painted parts and a separate part for each wheel.
- [ ] **Step 4:** Write the failing test. Bounds are measured in the space of the part itself, because that is what the shader sees.

```swift
@Test(arguments: [
  ("head_paint", SIMD3<Float>(-1.31, 0.34, -3.75), SIMD3<Float>(1.31, 3.54, -1.03)),
  ("tyres",      SIMD3<Float>(-1.38, 0.00, -2.47), SIMD3<Float>(1.38, 1.98, 3.56)),
  ("wheels",     SIMD3<Float>(-1.39, 0.26, -2.22), SIMD3<Float>(1.39, 1.79, 3.30)),
])
func partKeepsItsMeasurements(name: String, min: SIMD3<Float>, max: SIMD3<Float>) async throws {
  let part = try #require(try await loadTruck(.current).findEntity(named: name))
  let b = part.visualBounds(recursive: true, relativeTo: part)
  #expect(simd_distance(b.min, min) < 0.02)
  #expect(simd_distance(b.max, max) < 0.02)
}
```

- [ ] **Step 5:** Run `xcodebuild test` on the `Trucky Test` simulator. Expected: FAIL, there is no model.
- [ ] **Step 6:** Write `convert_model.py` for `Blender --background --python`: import the `.glb`, export USDZ with -Z forward and Y up. Apply the position, rotation and scale of every part to its points, so that all parts share the space of the whole truck. The current model already does; Kestrel's parts each have their own origin, and the patterns would shift per part without this. Also write the result as `truck.glb` for Android. Run `usdchecker` on the result.
- [ ] **Step 7:** Run the tests again. Expected: PASS. If Blender's export cannot meet the measurements, read the `.glb` directly in Swift into `MeshDescriptor`: the file has 16 meshes with only positions and normals, and no textures.

### Task 3: Camera, background and plain paint on iOS

**Files:**
- Create: `spike/ios/App/TruckRenderer.swift`, `spike/ios/App/GarageCamera.swift`, `spike/ios/App/Truck.metal`, `spike/ios/App/CaptureRunner.swift`, `spike/ios/Tests/CameraTests.swift`

**Interfaces:**
- Consumes: `loadTruck(_:)`, `TruckDescription`, `scenes.json`
- Produces: `@MainActor final class TruckRenderer` with `init(size: CGSize, scale: CGFloat) async throws`, `func apply(_ look: TruckLook)`, `func render(angle: Float, time: Float, camera: TruckCamera, to: MTLTexture) throws`
- Produces: `enum TruckCamera { case garage, map }` and `struct TruckLook`, with the same fields as in `loadTruck.ts` minus `trailer`
- Produces: `func garageProjection(viewSize: CGSize) -> simd_float4x4`

- [ ] **Step 1:** Print the expected camera values from the original with Node and `three@0.162.0`: `garageCamera(w, 350).projectionMatrix` for w = 393 and 440. Put them in `CameraTests.swift`. Test `garageProjection` with a tolerance of 0.0001, leaving out the third row: Metal and WebGL store depth differently.
- [ ] **Step 2:** Run the test, see it fail, write `garageProjection`, run it again. Expected: PASS.
- [ ] **Step 3:** Write `TruckRenderer` on `RealityRenderer`, with `isToneMappingEnabled = false` and a see-through `colorBackground`. The camera uses `ProjectiveTransformCameraComponent`.
- [ ] **Step 4:** Check the colors first: draw a flat square with an unlit material in `#d6334a` and `#33e3fc`, and read back the pixels. Expected: the same values, at most 1 step off per channel. Everything after this depends on it.
- [ ] **Step 5:** Write the surface shader `truckStandard` for `CustomMaterial` with `lightingModel: .unlit`, writing its result with `set_emissive_color`. It repeats `MeshStandardMaterial` from `spike/expo/node_modules/three/src/renderers/shaders/`, with the lights from `buildGarage` and `mapTruckScene`. All model parts use it, with their color, metalness and roughness from the `.glb`.
- [ ] **Step 6:** Add the soft shadow from `truckShadow()`, and `CaptureRunner`, which writes all scenes to the app's documents folder. Copy them to `spike/out/ios/`.
- [ ] **Step 7:** Run `node spike/compare.mjs ios`. `white-plain` and `map-white-plain` must be under 2%, and the outline of the truck must match. Also draw the 440 pt picture over the garage photo and check that the truck stands on the platform.

### Task 4: Metallic paint, patterns, wheels, accessories and lights on iOS

**Files:**
- Modify: `spike/ios/App/Truck.metal`, `spike/ios/App/TruckRenderer.swift`
- Create: `spike/ios/App/TruckExtras.swift`

**Interfaces:**
- Consumes: everything from Task 3
- Produces: all 17 pictures in `spike/out/ios/`

- [ ] **Step 1:** Add the patterns: port `liveryMask` and its helpers from `livery.ts` line by line, using `params.geometry().model_position()`. Values per material: `baseColor.tint` = paint, `custom.value` = pattern color (xyz) and pattern number (w), `metallic.scale` = 1 for metallic paint. The metallic tints follow from these with the factors 0.45, 0.35 and 0.15 in `setPaint` and `updateLiveryColors`.
- [ ] **Step 2:** Add metallic paint, chrome and gold: `MeshPhongMaterial` with shininess 70 for paint (reflectivity 0.8) and 90 for chrome (reflectivity 0.75). Calculate `garageColor(x, y, z)` from `garageReflections.ts` in the shader instead of loading an image. Treat its result as sRGB and convert it to linear, as three.js does with that texture.
- [ ] **Step 3:** Compare the paint and patterns by eye in the sheet. The percentages do not count yet, because the wheels and lights are missing. Also look at paints 16 and 19 with stripes: the stripes must be clearly visible.
- [ ] **Step 4:** Add the rims and the tire ring from `wheels.ts`, with the glowing neon line. Lights are off in `green-blotches`, so that picture is complete now: under 3%.
- [ ] **Step 5:** Add the seven accessories from `truckExtras.ts`, built from the same shapes and measurements, plus the spotlights and the beacon light in the shader.
- [ ] **Step 6:** Add the light beams as `UnlitMaterial` with `blendMode: .add`, and a gradient that follows strength × fade². Hide them for the map camera.
- [ ] **Step 7:** Compare all 17. Every picture under 3%. For each one above that, write down in `spike/out/notes.md` what differs and why.
- [ ] **Step 8 (only if a finished Kestrel `.glb` exists by then):** Convert it, write a second `TruckDescription`, and draw `blue-stripes` and `everything`. This shows whether a model can be replaced by changing only those two things. There is no original to compare with. If the file is not there, skip this step; nothing waits for it.

### Task 5: Speed and behavior on the real iPhone

**Files:**
- Create: `spike/ios/App/LiveTruckView.swift`, `spike/ios/App/SpeedLog.swift`

**Interfaces:**
- Consumes: `TruckRenderer`
- Produces: `spike/out/ios-speed.csv` with, every 10 seconds: frames per second, slowest frame in ms, `ProcessInfo.thermalState`

- [ ] **Step 1:** Show `TruckRenderer` live over `garage-background.jpg` in a see-through `MTKView` at 60 frames per second, turning 0.004 rad per frame, with a button for the next scene.
- [ ] **Step 2:** Ask Chris to unlock the paired iPhone 15 Pro and confirm that the test app may be installed. Signing uses the development certificate on this Mac and registers `app.trucky.trucktest` with that Apple account.
- [ ] **Step 3:** Run the `everything` scene for 10 minutes. Pass: at least 59 frames per second in every 10-second line, and `thermalState` never `serious` or `critical`.
- [ ] **Step 4:** Tap quickly through all scenes, send the app to the background and bring it back, three times. Pass: no flicker, no crash, and it keeps turning.
- [ ] **Step 5:** Take a screenshot of three scenes on the phone and compare them with the simulator pictures by eye.

### Task 6: The same truck on Android

**Files:**
- Create: `spike/android/` (one app module), with `TruckDescription.kt`, `TruckRenderer.kt`, `MainActivity.kt`, `materials/truck_standard.mat`, `materials/truck_metal.mat`, `materials/beam.mat`

**Interfaces:**
- Consumes: `scenes.json`, `truck.glb` from Task 2, and the finished formulas in `Truck.metal`
- Produces: all 17 pictures in `spike/out/android/`

- [ ] **Step 1:** Make the project: Android Gradle Plugin 9.5.3, Kotlin 2.5.0, minSdk 29, compileSdk 37, and `filament-android`, `gltfio-android` and `filament-utils-android` 1.82.0. Get `matc` from `filament-v1.82.0-mac.tgz` (GitHub release) into `spike/tools/`. It must be the same version as the libraries.
- [ ] **Step 2:** Load the `.glb` with gltfio, and check the bounds of `head_paint`, `tyres` and `wheels` against the numbers in Task 2, in an instrumented test.
- [ ] **Step 3:** Set up a see-through view with post-processing off, and repeat the flat color check from Task 3 step 4.
- [ ] **Step 4:** Port the shaders to `shadingModel : unlit` materials, passing the model position from the vertex to the fragment stage. Set them on the parts by name, in place of the materials from the `.glb`.
- [ ] **Step 5:** Add the accessories, beams and shadow with the same measurements.
- [ ] **Step 6:** Draw all scenes on the `Pixel_10_Pro` emulator at 1179 × 1050 px, whatever the screen size, and run `node spike/compare.mjs android`. Every picture under 3%, with exceptions in `notes.md`.
- [ ] **Step 7:** If a real Android phone is available, run `everything` for 10 minutes as in Task 5. If not, write in `notes.md` that speed on Android is untested.

### Task 7: The decision

**Files:**
- Modify: `docs/superpowers/specs/2026-12-23-native-rewrite-design.md` (a short "Result of the test" part under Step 1)

- [ ] **Step 1:** Show Chris `ios-sheet.png`, `android-sheet.png`, the speed numbers and the notes. The percentages are a help; Chris decides whether it looks 1:1.
- [ ] **Step 2:** If iOS does not pass, lay out the two fallbacks from the design (own Metal code, or Filament on iOS) with what the test taught us, and let Chris choose.
- [ ] **Step 3:** Write the result, the chosen engine and the lessons for the real app in the design.
- [ ] **Step 4:** Keep `spike/` until the iOS garage is finished, because its pictures are the reference. Then ask Chris before deleting it.
