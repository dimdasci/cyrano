// Word-level diff between two versions of a text. See docs/specs/04-prompts.md §2.

import Foundation

/// One edit between two versions. `old` and `new` keep the exact characters of the edit,
/// so the segments of a diff rebuild either version.
public struct Change: Hashable, Sendable, Identifiable {
  /// 1-based number, the one Explain refers to.
  public let id: Int
  public let old: String
  public let new: String

  /// Old and new text without surrounding whitespace, for the list of changes.
  public var words: [String] { [old, new].map(\.trimmed) }
}

public enum DiffSegment: Hashable, Sendable {
  case same(String)
  case changed(Change)
}

public struct TextDiff: Hashable, Sendable {
  public let segments: [DiffSegment]

  private init(segments: [DiffSegment]) {
    self.segments = segments
  }

  /// The smallest edits: edits with only spaces between them on one line are one change, and every
  /// kept word separates changes. Explain joins the parts of one rephrasing later (`joining`).
  public init(old: String, new: String) {
    var builder = SegmentBuilder()
    for operation in WordAlignment(old: words(old), new: words(new)).operations() {
      builder.add(operation)
    }
    segments = builder.finish()
  }

  public var changes: [Change] {
    segments.compactMap { segment in
      guard case .changed(let change) = segment else { return nil }
      return change
    }
  }

  public var newText: String { text(rejecting: nil) }

  /// The new text with one change reverted to the old words.
  public func text(rejecting rejected: Change?) -> String {
    segments.map { segment in
      switch segment {
      case .same(let text): text
      case .changed(let change): change == rejected ? change.old : change.new
      }
    }.joined()
  }
}

/// Changes Explain gave one reason are joined into one change, if they follow each other on one
/// line. See docs/specs/04-prompts.md §2, §4.4.
extension TextDiff {
  /// The numbers split into runs of changes that follow each other, with no other change and no
  /// line break between them.
  func runs(of ids: [Int]) -> [[Int]] {
    var runs: [[Int]] = []
    for id in ids.sorted() {
      if let last = runs.last?.last, last + 1 == id, !lineBreak(after: last) {
        runs[runs.count - 1].append(id)
      } else {
        runs.append([id])
      }
    }
    return runs
  }

  /// Each run becomes one change, with the unchanged text between its parts; the changes are
  /// numbered again. Returns the new number of every old one.
  func joining(_ runs: [[Int]]) -> (diff: TextDiff, numbers: [Int: Int]) {
    let runOf = Dictionary(
      runs.flatMap { run in run.map { ($0, run) } }, uniquingKeysWith: { first, _ in first })
    var joined: [DiffSegment] = []
    var open: (old: String, new: String, last: Int)?
    var numbers: [Int: Int] = [:]
    for segment in segments {
      switch segment {
      case .same(let text):
        if let current = open {
          open = (current.old + text, current.new + text, current.last)
        } else {
          joined.append(segment)
        }
      case .changed(let change):
        let current = open ?? ("", "", runOf[change.id]?.last ?? change.id)
        let id = joined.count(where: \.isChange) + 1
        numbers[change.id] = id
        open = nil
        let old = current.old + change.old
        let new = current.new + change.new
        if change.id == current.last {
          joined.append(.changed(Change(id: id, old: old, new: new)))
        } else {
          open = (old, new, current.last)
        }
      }
    }
    return (TextDiff(segments: joined), numbers)
  }

  private func lineBreak(after id: Int) -> Bool {
    guard let index = segments.firstIndex(where: { $0.changeID == id }),
      index + 1 < segments.count, case .same(let text) = segments[index + 1]
    else { return false }
    return text.contains(where: \.isNewline)
  }
}

extension DiffSegment {
  fileprivate var changeID: Int? {
    if case .changed(let change) = self { change.id } else { nil }
  }

  fileprivate var isChange: Bool { changeID != nil }
}

extension String {
  var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Splits text into alternating runs of whitespace and non-whitespace.
private func words(_ text: String) -> [String] {
  var result: [String] = []
  var current = ""
  for character in text {
    if let last = current.last, last.isWhitespace != character.isWhitespace {
      result.append(current)
      current = ""
    }
    current.append(character)
  }
  if !current.isEmpty { result.append(current) }
  return result
}

private enum Operation {
  case same(String)
  case delete(String)
  case insert(String)
}

/// Longest common subsequence alignment of two token lists. Runs of whitespace match when they
/// hold the same line breaks, so a changed space is no change and a paragraph stays a boundary.
private struct WordAlignment {
  let old: [String]
  let new: [String]
  private let oldKeys: [String]
  private let newKeys: [String]
  private var table: [Int]

  init(old: [String], new: [String]) {
    self.old = old
    self.new = new
    oldKeys = old.map(Self.key)
    newKeys = new.map(Self.key)
    table = Array(repeating: 0, count: (old.count + 1) * (new.count + 1))
    for i in stride(from: old.count - 1, through: 0, by: -1) {
      for j in stride(from: new.count - 1, through: 0, by: -1) {
        let value =
          matches(i, j) ? length(i + 1, j + 1) + 1 : max(length(i + 1, j), length(i, j + 1))
        table[i * (new.count + 1) + j] = value
      }
    }
  }

  private static func key(_ token: String) -> String {
    guard token.first?.isWhitespace == true else { return token }
    return String(repeating: "\n", count: token.count(where: \.isNewline))
  }

  private func matches(_ i: Int, _ j: Int) -> Bool { oldKeys[i] == newKeys[j] }

  private func length(_ i: Int, _ j: Int) -> Int { table[i * (new.count + 1) + j] }

  func operations() -> [Operation] {
    var result: [Operation] = []
    var i = 0
    var j = 0
    while i < old.count || j < new.count {
      if i < old.count, j < new.count, matches(i, j) {
        result.append(.same(new[j]))
        i += 1
        j += 1
      } else if j < new.count, i == old.count || length(i, j + 1) >= length(i + 1, j) {
        result.append(.insert(new[j]))
        j += 1
      } else {
        result.append(.delete(old[i]))
        i += 1
      }
    }
    return result
  }
}

/// A segment before the changes are numbered.
private enum Draft {
  case same(String)
  case changed(old: String, new: String)
}

/// Turns aligned operations into segments: edits with only spaces between them on one line form
/// one change, and every kept word or line break ends it.
private struct SegmentBuilder {
  private var drafts: [Draft] = []
  private var open: (old: String, new: String)?
  private var gap: [String] = []

  mutating func add(_ operation: Operation) {
    switch operation {
    case .same(let token): addSame(token)
    case .delete(let token): extendChange(old: token, new: "")
    case .insert(let token): extendChange(old: "", new: token)
    }
  }

  mutating func finish() -> [DiffSegment] {
    closeChange()
    var nextID = 0
    return drafts.map { draft in
      switch draft {
      case .same(let text):
        return .same(text)
      case .changed(let old, let new):
        nextID += 1
        return .changed(Change(id: nextID, old: old, new: new))
      }
    }
  }

  /// A kept word or a line break ends the open change.
  private mutating func addSame(_ token: String) {
    guard open != nil else { return appendSame(token) }
    gap.append(token)
    if !token.trimmed.isEmpty || token.contains(where: \.isNewline) { closeChange() }
  }

  /// Adds to the open change; the spaces since it become part of it.
  private mutating func extendChange(old: String, new: String) {
    let between = gap.joined()
    gap = []
    let current = open ?? ("", "")
    open = (current.old + between + old, current.new + between + new)
  }

  private mutating func closeChange() {
    guard let change = open else { return }
    open = nil
    if change.old.trimmed == change.new.trimmed {
      appendSame(change.new)
    } else {
      drafts.append(.changed(old: change.old, new: change.new))
    }
    for token in gap { appendSame(token) }
    gap = []
  }

  private mutating func appendSame(_ text: String) {
    if case .same(let previous) = drafts.last {
      drafts[drafts.count - 1] = .same(previous + text)
    } else {
      drafts.append(.same(text))
    }
  }
}
