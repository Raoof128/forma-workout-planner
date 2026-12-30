import Foundation

/// A development-only executable. Compile alongside the real FORMACore sources
/// so the comparison cannot pass by accidentally using a second copy of a rule.
@main
private enum CompareSessionCuts {
  struct Input: Decodable {
    let routine: Routine
    let restSeconds: Int
    let minutes: Int
    let pinned: Set<Int>
    let excludedEquipment: Set<String>
  }

  struct Outcome: Encodable {
    let originalSeconds: Int
    let estimatedSeconds: Int
    let counts: [Int]
    let issue: String?
    let result: Routine?
  }

  static func main() throws {
    let decoder = JSONDecoder()
    let encoder = JSONEncoder()
    let url = URL(fileURLWithPath: "ios/FORMA/Resources/catalog.json")
    let catalog = try decoder.decode([Exercise].self, from: Data(contentsOf: url))

    // Process a line at a time to keep the size of each decode bounded.
    while let line = readLine() {
      let input = try decoder.decode(Input.self, from: Data(line.utf8))
      let cut = SessionCut.make(
        routine: input.routine, catalog: catalog,
        restSeconds: input.restSeconds, minutes: input.minutes,
        pinned: input.pinned, excludedEquipment: input.excludedEquipment)
      let row = Outcome(
        originalSeconds: cut.originalSeconds, estimatedSeconds: cut.estimatedSeconds,
        counts: cut.counts, issue: cut.issue, result: cut.result)
      let data = try encoder.encode(row)
      print(String(decoding: data, as: UTF8.self))
    }
  }
}
