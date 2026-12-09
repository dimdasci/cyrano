// How much of a version is new: the measure that tells a rewrite from corrections. See
// docs/specs/04-prompts.md §2.

import Foundation

/// The share of the new text's words that the old text doesn't have in the same order: 0 when every
/// word was kept, 1 when all are new. Removed words don't count. Words compare without case and
/// without the punctuation at their edges, so a comma, a period or a capital letter doesn't make a
/// word new.
func newWordShare(of new: String, against old: String) -> Double {
  let newWords = comparableWords(new)
  guard !newWords.isEmpty else { return 0 }
  let kept = commonLength(comparableWords(old), newWords)
  return Double(newWords.count - kept) / Double(newWords.count)
}

private func comparableWords(_ text: String) -> [String] {
  let edges = CharacterSet.punctuationCharacters.union(.symbols)
  return text.split(whereSeparator: \.isWhitespace).compactMap { word in
    let bare = word.lowercased().trimmingCharacters(in: edges)
    return bare.isEmpty ? nil : bare
  }
}

/// The length of the longest common subsequence, one row at a time.
private func commonLength(_ old: [String], _ new: [String]) -> Int {
  var previous = Array(repeating: 0, count: new.count + 1)
  for word in old {
    var row = [0]
    for (j, other) in new.enumerated() {
      row.append(word == other ? previous[j] + 1 : max(previous[j + 1], row[j]))
    }
    previous = row
  }
  return previous[new.count]
}
