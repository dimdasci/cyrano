import Testing

@testable import CyranoCore

@Suite struct TextDiffTests {
  @Test func identicalTextsHaveNoChanges() {
    let diff = TextDiff(old: "Hello there", new: "Hello there")
    #expect(diff.changes.isEmpty)
    #expect(diff.segments == [.same("Hello there")])
  }

  @Test func replacedWordIsOneChange() {
    let diff = TextDiff(old: "yes I noted this.", new: "yes I noticed this.")
    #expect(diff.changes.map(\.words) == [["noted", "noticed"]])
  }

  /// Every kept word separates edits: Explain decides which of them are one rephrasing (04 §2).
  @Test func aKeptWordSeparatesEdits() {
    let politeness = TextDiff(
      old: "piensa una persona", new: "por favor, piensa en una persona")
    let rephrasing = TextDiff(
      old: "Tell me if something is ready.", new: "Please let me know if anything is ready.")
    #expect(politeness.changes.map(\.words) == [["", "por favor,"], ["", "en"]])
    #expect(
      rephrasing.changes.map(\.words) == [
        ["Tell", "Please let"], ["", "know"], ["something", "anything"],
      ])
  }

  @Test func changesAreNotMergedAcrossAParagraph() {
    let old = "they might me adjusted. \n\nPlease validate if we agree."
    let new = "they may be adjusted.\n\nPlease confirm whether we agree."
    let diff = TextDiff(old: old, new: new)
    #expect(
      diff.changes.map(\.words) == [
        ["might me", "may be"],
        ["validate if", "confirm whether"],
      ])
    #expect(diff.newText == new)
  }

  @Test func wordsOnBothSidesOfABlankLineAreTwoChanges() {
    let diff = TextDiff(
      old: "Hi Jhon,\n\nthanks for the quote.", new: "Hi John,\n\nThanks for the quote.")
    #expect(diff.changes.map(\.words) == [["Jhon,", "John,"], ["thanks", "Thanks"]])
  }

  @Test func changesAreNotMergedAcrossALineBreak() {
    let diff = TextDiff(old: "check a\nlogs write", new: "check the\nreports logs write")
    #expect(diff.changes.map(\.words) == [["a", "the"], ["", "reports"]])
  }

  @Test func rejectingAChangeNextToAParagraphKeepsTheOtherOne() throws {
    let diff = TextDiff(old: "Hi Jhon,\n\nthanks.", new: "Hi John,\n\nThanks.")
    let name = try #require(diff.changes.first)
    #expect(diff.text(rejecting: name) == "Hi Jhon,\n\nThanks.")
  }

  @Test func changesAreNumberedFromOne() {
    let diff = TextDiff(old: "one two three four five", new: "uno two three four cinco")
    #expect(diff.changes.map(\.id) == [1, 2])
  }

  @Test func segmentsRebuildTheNewText() {
    let old = "Meanwhie I want to sketch\nsome dashboards"
    let new = "Meanwhile, I want to sketch\nsome dashboards today"
    #expect(TextDiff(old: old, new: new).newText == new)
  }

  @Test func whitespaceOnlyEditsAreNotChanges() {
    let diff = TextDiff(old: "Hi  there", new: "Hi there")
    #expect(diff.changes.isEmpty)
    #expect(diff.newText == "Hi there")
  }
}
