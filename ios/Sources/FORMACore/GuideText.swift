import Foundation

/// Exercise guide text as it should read. Some imported guides carry Markdown (headings,
/// bold, bullets), and `Text(String)` shows those symbols literally. Headings become bold
/// lines, list markers become bullets and inline emphasis is applied. Links and images are
/// shown as their words only: a guide never opens anything.
public enum GuideText {
  public static func attributed(_ guide: String) -> AttributedString {
    let lines = guide.components(separatedBy: "\n").flatMap(unflattened).map(blockLine)
    let source = lines.joined(separator: "\n")
    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace, failurePolicy: .returnPartiallyParsedIfPossible)
    guard var text = try? AttributedString(markdown: source, options: options) else {
      return AttributedString(guide)
    }
    for run in text.runs where run.link != nil || run.imageURL != nil {
      text[run.range].link = nil
      text[run.range].imageURL = nil
    }
    return text
  }

  /// Some imported guides are a single line that opens with a heading and carries its steps
  /// inline: "### **Execution** 1. **Hold:** * Lower… * Keep… 2. **Static hold:** * …". Only a
  /// heading line that carries inline bullets or numbered steps is split, before each " N. "
  /// step and each " * " bullet, so the heading is just its words. Prose is never split.
  private static func unflattened(_ line: String) -> [String] {
    guard line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("#"),
      line.contains(" * ") || (line.contains(" 1. ") && line.contains(" 2. "))
    else { return [line] }
    var lines: [String] = []
    var current = ""
    var index = line.startIndex
    while index < line.endIndex {
      let rest = line[index...]
      if line[index] == " ", let marker = listMarker(rest.dropFirst()) {
        lines.append(current)
        current = marker
        index = line.index(index, offsetBy: 1 + marker.count)
        if marker == "* " { current = "  * " }
        continue
      }
      current.append(line[index])
      index = line.index(after: index)
    }
    lines.append(current)
    return lines
  }

  /// "* " (a bullet) or "1. " to "99. " (a step) at the start of `text`.
  private static func listMarker(_ text: Substring) -> String? {
    if text.hasPrefix("* ") { return "* " }
    let digits = text.prefix { $0.isASCII && $0.isNumber }
    guard (1...2).contains(digits.count), text.dropFirst(digits.count).hasPrefix(". ") else {
      return nil
    }
    return digits + ". "
  }

  /// One line's block syntax, rewritten as inline Markdown.
  private static func blockLine(_ line: String) -> String {
    let indent = line.prefix { $0 == " " || $0 == "\t" }
    let body = line.dropFirst(indent.count)
    // "## Benefits" or "### **Execution**": a heading, shown bold.
    let hashes = body.prefix { $0 == "#" }
    if (1...6).contains(hashes.count), body.dropFirst(hashes.count).first == " " {
      let title = body.dropFirst(hashes.count).trimmingCharacters(in: .whitespaces)
      let plain = title.replacingOccurrences(of: "**", with: "")
      return plain.isEmpty ? "" : "**\(plain)**"
    }
    // "* item", "- item" or "+ item": a bullet.
    if let marker = body.first, "*-+".contains(marker), body.dropFirst().first == " " {
      return indent + "• " + body.dropFirst(2)
    }
    return line
  }
}
