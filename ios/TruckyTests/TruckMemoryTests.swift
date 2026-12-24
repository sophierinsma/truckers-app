import Metal
import UIKit
import XCTest

@testable import Trucky

// XCTest, not Swift Testing: the memory is that of the whole process, and Xcode runs these
// alone, before the other tests start side by side.
@MainActor final class TruckMemoryTests: XCTestCase {
  // As the map does: a renderer for one picture, dropped afterwards, while another one draws.
  func testRenderersComeAndGo() async throws {
    let shown = try await TruckRenderer(size: size)
    try shown.apply(look(0xd6334a, metallic: true))
    func onePicture(_ i: Int) async throws {
      let once = try await TruckRenderer(size: size)
      _ = try await once.mapPicture(look(metallic: i % 2 == 0, rims: .chrome), pixels: 144)
      _ = try await shown.picture(width: 64, height: 64, angle: 0.6, time: 0, camera: .garage)
    }
    for i in 0..<3 { try await onePicture(i) }
    let before = try footprint()
    for i in 0..<8 { try await onePicture(i) }
    let grown = try footprint() - before
    print("8 map pictures, each with a renderer of its own: \(grown) bytes more")
    XCTAssertLessThan(grown, 40_000_000, "grew \(grown) bytes")
  }

  func testManyLooksInARowLeaveTheLastOneAndKeepNoMemory() async throws {
    let renderer = try await TruckRenderer(size: size)
    let looks = (0..<24).map { i in
      look(
        [0x2f6bff, 0xd6334a, 0x2e8b57][i % 3], metallic: i % 2 == 0,
        livery: [.none, .stripes, .flames, .blotches][i % 4], accessories: i % 5 == 0 ? Set(kestrelParts) : [],
        lights: i % 3 == 0 ? nil : [0xffc985, 0x5f9bff][i % 2],
        rims: [.steel, .chrome, .gold, .paint][i % 4], tires: [.standard, .neon, .whitewall][i % 3])
    }
    let texture = renderer.makeTexture(width: 393, height: 350)
    func round() async throws {
      for one in looks {
        try renderer.apply(one)
        try renderer.render(angle: 0.6, time: 1, camera: .garage, to: texture)
      }
      _ = try await renderer.picture(width: 64, height: 64, angle: 0.6, time: 0, camera: .garage)
    }
    for _ in 0..<3 { try await round() }
    let before = try footprint()
    for _ in 0..<10 { try await round() }
    let grown = try footprint() - before
    XCTAssertLessThan(grown, 20_000_000, "grew \(grown) bytes")
    print("130 rounds of looks: \(grown) bytes more")

    let last = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage)
    let fresh = try await TruckRenderer(size: size)
    try fresh.apply(looks.last!)
    let again = try await fresh.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage)
    XCTAssertEqual(again, last)
  }

  private func footprint() throws -> Int {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    // A measurement that failed must not pass for no growth.
    return try XCTUnwrap(
      result == KERN_SUCCESS && info.phys_footprint > 0 ? Int(info.phys_footprint) : nil,
      "task_info: \(result)")
  }
}
