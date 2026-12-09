import Testing

@testable import CyranoCore

/// The diff cuts the text into the smallest edits; Explain joins the parts of one rephrasing into
/// one item, and the app joins them into one change if they follow each other on one line
/// (04 §2, §4.4).
@MainActor @Suite(.inEnglish) struct ExplainGroupingTests {
  static let original = "Tell me if something in the report for the client is ready."
  static let corrected = "Please let me know if anything in the report for the client is ready."
  /// Changes 1 "Tell → Please let" and 2 "→ know" are one rephrasing, 3 is its own fix.
  static let grouped = """
    {"items":[{"ids":[1,2],"category":"style","reason":"A polite request."},\
    {"ids":[3],"category":"wordChoice","reason":"Anything fits a question."}]}
    """

  func checked(
    _ original: String = original, to corrected: String = corrected,
    explaining answer: String = grouped
  ) async -> (ProofreadingSession, Version?) {
    let engine = FakeEngine(fixes: [.version(corrected)], explanation: answer)
    let session = ProofreadingSession(
      original: original, options: CheckOptions(), engine: engine, dictionary: dictionary())
    var heard: [String] = []
    session.announce = { heard.append($0) }
    await session.check()
    return (session, session.versions.first)
  }

  @Test func aRephrasingBecomesOneChangeWhenItsReasonArrives() async {
    let (_, version) = await checked()
    let changes: [[String]] = version?.diff?.changes.map(\.words) ?? []
    let reasons: [String] =
      version?.diff?.changes.compactMap { version?.reason(for: $0)?.reason } ?? []
    #expect(changes == [["Tell me", "Please let me know"], ["something", "anything"]])
    #expect(reasons == ["A polite request.", "Anything fits a question."])
  }

  /// Until the reasons come, and when Explain fails, the smallest edits stay.
  @Test func withoutReasonsTheSmallestEditsStay() async {
    let (session, version) = await checked(explaining: "Sorry, I can't.")
    let changes: Int = version?.diff?.changes.count ?? 0
    #expect(changes == 3)
    #expect(session.versions.first?.summary == "3 changes")
  }

  /// The bug 9 case: politeness and a preposition are two items, so two changes.
  @Test func separateFixesStaySeparate() async {
    let answer = """
      {"items":[{"ids":[1],"category":"style","reason":"Politeness."},\
      {"ids":[2],"category":"grammar","reason":"Pensar en."}]}
      """
    let (_, version) = await checked(
      "y hay una tarea más: piensa una persona de la clase",
      to: "y hay una tarea más: por favor, piensa en una persona de la clase", explaining: answer)
    let changes: [[String]] = version?.diff?.changes.map(\.words) ?? []
    #expect(changes == [["", "por favor,"], ["", "en"]])
  }

  /// The same typo on two lines: one reason for both, but two changes.
  @Test func changesOnDifferentLinesAreNotJoined() async {
    let answer = #"{"items":[{"ids":[1,2],"category":"spelling","reason":"Spelling."}]}"#
    let (_, version) = await checked(
      "We recieve mail every day.\nThey recieve calls every day.",
      to: "We receive mail every day.\nThey receive calls every day.",
      explaining: answer)
    let changes: [[String]] = version?.diff?.changes.map(\.words) ?? []
    let reasons: [String] =
      version?.diff?.changes.compactMap { version?.reason(for: $0)?.reason } ?? []
    #expect(changes == [["recieve", "receive"], ["recieve", "receive"]])
    #expect(reasons == ["Spelling.", "Spelling."])
  }

  /// Changes 1 and 3 with change 2 between them don't follow each other: not joined.
  @Test func changesWithAnotherBetweenAreNotJoined() async {
    let answer = """
      {"items":[{"ids":[1,3],"category":"style","reason":"Tone."},\
      {"ids":[2],"category":"grammar","reason":"Verb."}]}
      """
    let (_, version) = await checked(explaining: answer)
    let changes: Int = version?.diff?.changes.count ?? 0
    let kinds: [ChangeKind] = version?.diff?.changes.compactMap { version?.kind(of: $0) } ?? []
    #expect(changes == 3)
    #expect(kinds == [.style, .error, .style])
  }

  /// Unknown numbers are dropped; a number in two items counts in the first.
  @Test func unknownAndRepeatedNumbersAreIgnored() async {
    let answer = """
      {"items":[{"ids":[1,2,9],"category":"style","reason":"A polite request."},\
      {"ids":[2,3],"category":"wordChoice","reason":"Anything fits a question."}]}
      """
    let (_, version) = await checked(explaining: answer)
    let changes: [[String]] = version?.diff?.changes.map(\.words) ?? []
    #expect(changes == [["Tell me", "Please let me know"], ["something", "anything"]])
  }

  @Test func rejectingAJoinedChangeRevertsTheWholeRephrasing() async throws {
    let (session, version) = await checked()
    let rephrasing = try #require(version?.diff?.changes.first)
    session.reject(rephrasing)
    #expect(session.latestText == "Tell me if anything in the report for the client is ready.")
  }

  @Test func neverChangeOnAJoinedChangeKeepsTheOldWord() async throws {
    let (session, version) = await checked()
    let rephrasing = try #require(version?.diff?.changes.first)
    let added: Bool = session.neverChange(rephrasing, keeping: "Tell")
    #expect(added)
    #expect(session.latestText == "Tell me if anything in the report for the client is ready.")
  }
}
