// What the panel's chat feed shows. See docs/specs/05-ui.md §2.4.

public struct Explanation: Hashable, Sendable, Decodable {
  public enum Category: String, Hashable, Sendable, Decodable {
    case grammar
    case spelling
    case punctuation
    case wordChoice
    case style
  }

  public let category: Category
  public let reason: String
}

/// One text version from the model and how it differs from the version before it.
public struct Version: Hashable, Sendable {
  public enum Origin: Hashable, Sendable {
    case check
    case recheck
    case request
    case rejection
  }

  public enum Explanations: Hashable, Sendable {
    case pending
    case ready([Int: Explanation])
    case unavailable
  }

  /// How this version relates to the one before it.
  public enum Edit: Hashable, Sendable {
    /// Word-level corrections; their reasons arrive after the version appears.
    case corrections(TextDiff, Explanations)
    /// The previous text in another language, by its code ("de"): a word diff would mark every
    /// word as an error.
    case translation(into: String)
    /// A text with 40% or more of its words new: a diff of it can't be read, and its parts can't
    /// be rejected one by one.
    case rewrite
  }

  public let number: Int
  public let text: String
  public internal(set) var edit: Edit
  public let origin: Origin

  public var diff: TextDiff? {
    guard case .corrections(let diff, _) = edit else { return nil }
    return diff
  }
}

extension Version.Edit {
  /// From this share of new words on, a version is a rewrite (04 §2).
  static let rewriteShare = 0.4

  /// How a version from the model relates to the text before it, whatever made it: another
  /// language, a rewrite or corrections.
  init(from previous: String, to text: String) {
    if let language = Language.translation(from: previous, to: text) {
      self = .translation(into: language)
    } else if newWordShare(of: text, against: previous) >= Self.rewriteShare {
      self = .rewrite
    } else {
      let diff = TextDiff(old: previous, new: text)
      self = .corrections(diff, diff.changes.isEmpty ? .ready([:]) : .pending)
    }
  }
}

public enum FeedItem: Hashable, Sendable, Identifiable {
  case version(Version)
  /// The author's dialog message.
  case request(id: Int, text: String)
  /// An explanation or a question back, instead of a new version.
  case answer(id: Int, text: String)

  public var id: Int {
    switch self {
    case .version(let version): -version.number
    case .request(let id, _), .answer(let id, _): id
    }
  }
}
