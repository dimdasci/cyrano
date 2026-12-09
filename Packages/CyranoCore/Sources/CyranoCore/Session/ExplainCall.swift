// Explain: reasons for numbered changes as JSON. See docs/specs/04-prompts.md §4.4.

import Foundation

enum ExplainCall {
  static let schema: JSONValue = [
    "type": "object", "additionalProperties": false, "required": ["items"],
    "properties": [
      "items": [
        "type": "array",
        "items": [
          "type": "object", "additionalProperties": false,
          "required": ["ids", "category", "reason"],
          "properties": [
            "ids": ["type": "array", "items": ["type": "integer"]],
            "category": [
              "type": "string",
              "enum": ["grammar", "spelling", "punctuation", "wordChoice", "style"],
            ],
            "reason": ["type": "string"],
          ],
        ],
      ]
    ],
  ]

  static func call(model: Model, instructions: String, old: String, diff: TextDiff) -> ModelCall {
    ModelCall(
      model: model, instructions: instructions,
      input: [ChatMessage(.user, Prompts.explainInput(old: old, diff: diff))],
      schema: schema)
  }

  /// The diff with the changes Explain gave one reason joined, where they follow each other on
  /// one line, and the reasons by the new change numbers. Unknown numbers are dropped, and a
  /// number in two items counts in the first (04 §4.4).
  static func parse(_ output: String, diff: TextDiff) throws -> (TextDiff, [Int: Explanation]) {
    struct Item: Decodable {
      let ids: [Int]
      let category: Explanation.Category
      let reason: String
    }
    struct Result: Decodable { let items: [Item] }
    let items = try JSONDecoder().decode(Result.self, from: Data(output.utf8)).items
    var unclaimed = Set(diff.changes.map(\.id))
    var explained: [(run: [Int], reason: Explanation)] = []
    for item in items {
      let ids = item.ids.filter { unclaimed.remove($0) != nil }
      let reason = Explanation(category: item.category, reason: item.reason)
      explained += diff.runs(of: ids).map { ($0, reason) }
    }
    let (joined, numbers) = diff.joining(explained.map(\.run))
    let reasons = explained.compactMap { run, reason in numbers[run[0]].map { ($0, reason) } }
    return (joined, Dictionary(reasons, uniquingKeysWith: { first, _ in first }))
  }
}
