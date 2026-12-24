import Foundation

/// A whole number as the phone's region writes it: 7.250 in the Netherlands, 7,250 in the US.
func grouped(_ number: Int, locale: Locale = .current) -> String {
  number.formatted(.number.locale(locale))
}
