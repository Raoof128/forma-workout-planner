import Foundation

/// Exercise guide text as it should read. Some imported guides carry Markdown (headings,
/// bold, bullets), and `Text(String)` shows those symbols literally. Headings become bold
/// lines, list markers become bullets and inline emphasis is applied. Links and images are
/// shown as their words only: a guide never opens anything.
public enum GuideText {
  public static func attributed(_ guide: String) -> AttributedString {
    let lines = guide.components(separatedBy: "\n").map(blockLine)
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
