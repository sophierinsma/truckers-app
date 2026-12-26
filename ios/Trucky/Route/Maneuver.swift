/// Something the driver has to do on the route: a turn, a roundabout, or arriving.
struct Maneuver: Equatable, Sendable {
  enum Kind: Equatable, Sendable {
    /// Which way, in degrees to the right: -90 is left, 0 straight on, 180 back.
    case turn(Double)
    /// With the number of the exit to take.
    case roundabout(exit: Int?)
    /// At a stop or at the end.
    case arrive
  }

  var kind: Kind
  /// The street or the signpost to follow, in the language of the app. Empty for `arrive`.
  var text: String
  /// The whole sentence, for a screen reader.
  var spoken: String
  /// The point of the path where it is, and for a roundabout the point where you leave it.
  var at: Int
  var end: Int
}
