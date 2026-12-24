/// The choices of one visit to the garage, which may not be saved yet.
struct GarageDraft {
  enum SaveButton {
    /// Nothing to save.
    case quiet
    /// There are changes.
    case bright
    /// Just saved.
    case saved
  }

  private(set) var choices: GarageChoices
  private var justSaved = false

  init(_ saved: GarageChoices) {
    choices = saved
  }

  mutating func change(_ update: (inout GarageChoices) -> Void) {
    update(&choices)
    justSaved = false
  }

  /// Adds an accessory, or takes it off again.
  mutating func toggle(_ accessory: TruckLook.Accessory) {
    change { $0.accessories.formSymmetricDifference([accessory]) }
  }

  @MainActor mutating func save(to store: GarageStore) {
    store.save(choices)
    justSaved = true
  }

  func button(saved: GarageChoices) -> SaveButton {
    if justSaved { .saved } else if choices != saved { .bright } else { .quiet }
  }
}
