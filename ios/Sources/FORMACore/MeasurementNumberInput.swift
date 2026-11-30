import Foundation

/// One full-string numeric contract for routine targets and workout drafts.
/// Grouping is deliberately unsupported; a point, comma or the locale's decimal
/// separator is treated as a decimal, except where it can only be a thousands
/// separator. Validation of field bounds is separate.
public enum MeasurementNumberInput {
  /// Reads plain decimal input: digits in any script, one decimal separator and
  /// an optional leading minus (so an out-of-range field can still be named).
  /// Refused rather than guessed:
  /// - Grouping. A point or comma that is not this locale's decimal separator,
  ///   after a non-zero whole number and followed by exactly three digits, is a
  ///   thousands separator: "1,500" m pasted in en_AU means fifteen hundred,
  ///   never 1.5.
  /// - Exponents ("1e3") and a plus sign, which no keypad types.
  /// Minus zero is read as zero, so a field never shows "-0".
  public static func parse(_ input: String, locale: Locale = .current) -> Double? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    let separator = locale.decimalSeparator ?? "."
    var normalized = ""
    var whole = ""
    var fraction = ""
    var used: Character?
    for character in text {
      if let digit = character.wholeNumberValue, (0...9).contains(digit) {
        if used == nil { whole += String(digit) } else { fraction += String(digit) }
        normalized += String(digit)
      } else if character == "." || character == "," || String(character) == separator {
        guard used == nil else { return nil }
        used = character
        normalized += "."
      } else if character == "-" {
        normalized.append(character)
      } else {
        return nil
      }
    }
    if let used, String(used) != separator, fraction.count == 3,
      whole.contains(where: { $0 != "0" })
    {
      return nil
    }
    guard let value = Double(normalized), value.isFinite else { return nil }
    return value == 0 ? 0 : value
  }

  public static func display(_ value: Double, locale: Locale = .current) -> String {
    // String(Double) retains a round-trippable representation rather than
    // rounding a stored measurement when another field is edited. Its exponent
    // form ("1e-07") is written out in full, because `parse` refuses exponents.
    let value = plainDecimal(String(value == 0 ? 0 : value))
    let text = value.hasSuffix(".0") ? String(value.dropLast(2)) : value
    return text.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
  }

  /// "1.25e-07" as "0.000000125", digit for digit. Plain text passes through.
  private static func plainDecimal(_ text: String) -> String {
    guard let marker = text.firstIndex(where: { $0 == "e" || $0 == "E" }),
      let exponent = Int(text[text.index(after: marker)...])
    else { return text }
    var mantissa = Substring(text[..<marker])
    let sign = mantissa.hasPrefix("-") ? "-" : ""
    if !sign.isEmpty { mantissa = mantissa.dropFirst() }
    let point = mantissa.firstIndex(of: ".").map { mantissa.distance(from: mantissa.startIndex, to: $0) }
      ?? mantissa.count
    var digits = mantissa.replacingOccurrences(of: ".", with: "")
    // A zero whole part ("0.5e-3") carries no significant digit.
    var shift = point + exponent
    while digits.count > 1, digits.hasPrefix("0") {
      digits.removeFirst()
      shift -= 1
    }
    let body: String
    if shift <= 0 {
      body = "0." + String(repeating: "0", count: -shift) + digits
    } else if shift >= digits.count {
      body = digits + String(repeating: "0", count: shift - digits.count)
    } else {
      let split = digits.index(digits.startIndex, offsetBy: shift)
      body = digits[..<split] + "." + digits[split...]
    }
    return sign + body
  }
}
