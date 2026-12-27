import Foundation

/// Every text of the app. The texts themselves are in Localizable.xcstrings.
enum TextKey: String, CaseIterable {
  case locationPermissionTitle
  case locationPermissionText
  case locationLoading
  case routeTitle
  case start
  case yourLocation
  case stops
  case noStops
  case addStopPlaceholder
  case add
  case remove
  case addressNotFound
  case noConnection
  case endPoint
  case chooseTruckStop
  case change
  case truckStopsNearby
  case searchingTruckStops
  case noTruckStops
  case truckStopsError
  case back
  case settings
  case name
  case namePlaceholder
  case bioPlaceholder
  case noBio
  case loading
  case background
  case bgSunset
  case bgSunny
  case bgMorning
  case bgClear
  case bgRainy
  case bgAutumn
  case bgWinter
  case save
  case saved
  case liveryNone
  case liveryStripes
  case liveryFlames
  case liveryBlotches
  case patternColor
  case horns
  case beacon
  case lightBar
  case sunVisor
  case exhausts
  case bullBar
  case spoiler
  case chooseMore
  case lightsOff
  case lightWarm
  case lightCold
  case lightWhite
  case lightBlue
  case metallic
  case paintNormal
  case rims
  case tires
  case rimSteel
  case rimChrome
  case rimBlack
  case rimGold
  case rimPaint
  case tireStandard
  case tireWhitewall
  case tireRedLine
  case tireNeon
  case profilePicture
  case avatar
  case addStops
  case editRoute
  case stopsCount
  case startRoute
  case routeError
  case deadEnd
  case deadEndTurn
  case closedToTrucks
  case driveIntoDeadEnd
  case stopRoute
  case arrived
  case done
  case addBreak
  case chooseBreakSpot
  case breakLabel
  case tabMap
  case tabGarage
  case tabCabin
  case tabSeason
  case tabProfile
  case preview
  case paint
  case livery
  case accessories
  case lights
  case wheels
  case rare
  case myCabin
  case tapToCustomise
  case seat
  case dashboard
  case bedding
  case plushies
  case flags
  case season
  case daysLeft
  case battlePass
  case challenges
  case levelShort
  case level
  case freeTrack
  case premiumTrack
  case upgradePremium
  case driverProfile
  case totalDistance
  case countries
  case achievements
  case about
  case friends
  case tryAgain
  case endPointPlaceholder
  case choose
  case defaultName
  case seasonTheme
  case moveUp
  case close
  case foldPanel
  case colorNumber
  case speedLimitLabel
  case yourSpeedLabel
  case newRoute
  case searchingGPS
  case developer
  case simulateDrive
  case simulateDriveHint
  case speedUnit
}

/// Where `t` finds the texts. The tests set another language here.
enum Texts {
  @TaskLocal static var bundle = Bundle.main
}

/// The text in the phone's language, English if the app does not have that language.
/// Blanks like {days} are filled in from `values`.
func t(_ key: TextKey, _ values: [String: CustomStringConvertible] = [:]) -> String {
  fill(Texts.bundle.localizedString(forKey: key.rawValue, value: nil, table: nil), values)
}

func fill(_ text: String, _ values: [String: CustomStringConvertible]) -> String {
  var text = text
  for (name, value) in values {
    if let blank = text.range(of: "{\(name)}") {
      text.replaceSubrange(blank, with: value.description)
    }
  }
  return text
}
