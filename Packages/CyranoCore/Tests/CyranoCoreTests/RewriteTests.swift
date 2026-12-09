import Testing

@testable import CyranoCore

/// A version with 40% or more of its words new against the text before it is a rewrite: the card
/// shows it plainly, without changes or reasons, whatever made it (04 §2, 05 §2.4).
@MainActor @Suite(.inEnglish) struct RewriteTests {
  static let original =
    "I mean to add definition to terraform, you do not need permissions to do this if you have an access to the repository."
  static let corrected =
    "I mean adding the definition to Terraform. You do not need permissions to do this if you have access to the repository."
  static let rewritten =
    "Are you planning to create the function by hand in the console or define it in Terraform? Adding the definition only needs access to the repository; AWS permissions matter when the plan is applied."

  func session(_ engine: FakeEngine) -> ProofreadingSession {
    ProofreadingSession(
      original: Self.original, options: CheckOptions(), engine: engine, dictionary: dictionary())
  }

  /// Bug 10: the dialog asked to rewrite the message for a colleague, and most words are new.
  @Test func aVersionWithMostWordsNewIsShownAsARewrite() async throws {
    let engine = FakeEngine(fixes: [.version(Self.corrected), .version(Self.rewritten)])
    let session = session(engine)
    var heard: [String] = []
    session.announce = { heard.append($0) }
    await session.check()
    await session.send("Rewrite it so my colleague understands the question")

    let version = try #require(session.versions.last)
    let explainCalls: Int = engine.calls.count - engine.fixCalls.count
    #expect(version.edit == .rewrite && version.diff == nil)
    #expect(version.summary == "Rewritten")
    #expect(heard.last == "Version 2, rewritten")
    #expect(explainCalls == 1)
  }

  /// The diff decides, not what made the version: a first check can rewrite too.
  @Test func aCheckThatRewritesIsARewrite() async throws {
    let session = session(FakeEngine(fixes: [.version(Self.rewritten)]))
    await session.check()
    let edit = try #require(session.versions.first?.edit)
    #expect(edit == .rewrite)
  }

  @Test func anOrdinaryCorrectionShowsItsChanges() {
    let share: Double = newWordShare(of: Self.corrected, against: Self.original)
    let edit = Version.Edit(from: Self.original, to: Self.corrected)
    #expect(share < 0.15)
    #expect(edit.isCorrections)
  }

  /// A comma, a period or a capital letter doesn't make a word new; "I've" is one new word of six.
  @Test func punctuationAndCapitalsDoNotMakeAWordNew() {
    let share: Double = newWordShare(
      of: "Thanks, Pavel. I've noted your remarks.", against: "Thanks Pavel, I noted your remarks.")
    #expect(share == 1.0 / 6.0)
  }

  /// Two new words of five make 40%: a rewrite; one of five is a correction.
  @Test func fortyPercentNewWordsIsARewrite() {
    let rewrite = Version.Edit(from: "one two three four five", to: "one two three six seven")
    let correction = Version.Edit(from: "one two three four five", to: "one two three four six")
    #expect(rewrite == .rewrite)
    #expect(correction.isCorrections)
  }

  /// Removed words don't count: a shorter version keeps the struck-through words in its diff.
  @Test func cuttingWordsIsNotARewrite() {
    let edit = Version.Edit(
      from: "I just wanted to quickly ask you if you could send the report today",
      to: "Could you send the report today")
    #expect(edit.isCorrections)
  }
}

extension Version.Edit {
  fileprivate var isCorrections: Bool {
    if case .corrections = self { true } else { false }
  }
}
