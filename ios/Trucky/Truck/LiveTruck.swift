import MetalKit
import SwiftUI

/// Your truck in 3D on the platform of the garage picture, slowly turning around.
struct LiveTruck: View {
  let look: TruckLook
  @State private var turntable: Turntable
  @Environment(\.scenePhase) private var scenePhase

  init(look: TruckLook) {
    self.look = look
    _turntable = State(
      initialValue: Turntable(look: look, still: Self.still) { try await TruckRenderer(size: $0, before: $1) })
  }

  private static var still: Float? {
    #if DEBUG
      CaptureMode.current.still.map { Float($0) }
    #else
      nil
    #endif
  }

  var body: some View {
    GeometryReader { view in
      let cover = photoCover(view.size)
      ZStack {
        Image(decorative: "GaragePhoto")
          .resizable()
          .frame(width: cover.width, height: cover.height)
          .position(x: cover.midX, y: cover.midY)
        if turntable.isDrawable {
          TruckView(turntable: turntable, paused: turntable.inBackground)
        }
        if turntable.phase == .loading {
          ProgressView().tint(Theme.colors.cyan)
        }
      }
      // The picture sticks out at the sides.
      .clipped()
      .task { await turntable.load(size: view.size) }
      .onChange(of: view.size) { turntable.resize(to: view.size) }
    }
    .onChange(of: look, initial: true) { turntable.look = look }
    .onChange(of: scenePhase, initial: true) { turntable.inBackground = scenePhase == .background }
  }
}

/// The surface the truck is drawn on, see-through around the truck.
private struct TruckView: UIViewRepresentable {
  let turntable: Turntable
  let paused: Bool

  func makeCoordinator() -> Coordinator { Coordinator(turntable: turntable) }

  func makeUIView(context: Context) -> MTKView {
    let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
    view.colorPixelFormat = .bgra8Unorm
    view.framebufferOnly = false
    // Also on a screen that can do more.
    view.preferredFramesPerSecond = 60
    view.isOpaque = false
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    let layer = view.layer as! CAMetalLayer
    layer.isOpaque = false
    layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
    view.delegate = context.coordinator
    return view
  }

  func updateUIView(_ view: MTKView, context: Context) { view.isPaused = paused }

  @MainActor final class Coordinator: NSObject, MTKViewDelegate {
    let turntable: Turntable

    init(turntable: Turntable) { self.turntable = turntable }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
      guard let drawable = view.currentDrawable else { return }
      nonisolated(unsafe) let shown = drawable
      turntable.frame(to: drawable.texture, at: CACurrentMediaTime()) { shown.present() }
    }
  }
}
