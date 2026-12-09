// Runs every case through the panel's session — Fix, Explain, then the dialog — and prints a
// Markdown report of what the panel would show, with the criteria to judge it by.

import CyranoCore
import Foundation

struct CaseReport {
  let markdown: String
  /// A call failed, so the case did not run to the end.
  let failed: Bool
}

@MainActor
struct FixRun {
  let engine: any CorrectionEngine
  let models: ModelChoice
  /// The reasons and the panel's texts are in this language; English keeps reports comparable
  /// whatever language the Mac is in.
  var language = InterfaceLanguage(preferences: ["en"])

  /// True when every case ran without an error.
  func run(_ casesFile: URL) async throws -> Bool {
    let cases = try JSONDecoder().decode([FixCase].self, from: Data(contentsOf: casesFile))
    print("# Fix eval: \(models.proofreading.rawValue)\n")
    print(
      "\(Date.now.formatted(date: .abbreviated, time: .shortened)) · \(cases.count) cases · "
        + "explanations: \(models.explanations.rawValue) in \(language.code)\n")
    let reports = await reports(cases)
    for report in reports { print(report.markdown) }
    let failed = reports.count { $0.failed }
    print("---\n\n\(cases.count) cases, \(failed) with errors")
    return failed == 0
  }

  /// Runs a few cases at a time, so a run takes minutes; the reports keep the cases' order.
  private func reports(_ cases: [FixCase], atOnce limit: Int = 4) async -> [CaseReport] {
    await withTaskGroup(of: (Int, CaseReport).self) { group in
      var reports = [CaseReport?](repeating: nil, count: cases.count)
      for (index, item) in cases.enumerated() {
        if index >= limit, let (done, report) = await group.next() { reports[done] = report }
        group.addTask { (index, await report(item)) }
      }
      for await (done, report) in group { reports[done] = report }
      return reports.compactMap(\.self)
    }
  }

  /// One case as one panel: the first check, then each dialog message in turn.
  func report(_ item: FixCase) async -> CaseReport {
    await InterfaceLanguage.$current.withValue(language) { await panel(item) }
  }

  private func panel(_ item: FixCase) async -> CaseReport {
    let dictionaryFile = URL.temporaryDirectory.appending(path: "cyrano-eval-\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: dictionaryFile) }
    let dictionary = TermDictionary(file: dictionaryFile)
    for term in item.dictionary { dictionary.add(term) }
    let timed = TimedEngine(engine)
    let session = ProofreadingSession(
      original: item.text, context: item.context, options: item.options, models: models,
      engine: timed, dictionary: dictionary)
    var report = ReportWriter(session: session, engine: timed)
    report.header(item)
    guard await report.step(criteria: item.criteria, { await session.check() }) else {
      return report.finish(failed: true)
    }
    for turn in item.turns {
      guard await report.step(criteria: turn.criteria, { await session.send(turn.message) })
      else { return report.finish(failed: true) }
    }
    return report.finish(failed: false)
  }
}

/// Writes the feed of one session as it grows, step by step.
@MainActor
private struct ReportWriter {
  let session: ProofreadingSession
  let engine: TimedEngine
  private var lines: [String] = []
  /// Feed items already written.
  private var shown = 0
  /// Calls already counted.
  private var timed = 0

  init(session: ProofreadingSession, engine: TimedEngine) {
    self.session = session
    self.engine = engine
  }

  mutating func header(_ item: FixCase) {
    let options = item.options
    lines.append("## \(item.id) · \(item.source.rawValue)\(item.heldOut ? " · held out" : "")\n")
    lines.append(
      [options.textType.title, options.tone.title, options.level.title, options.language.title]
        .joined(separator: " · "))
    if !options.customInstructions.isEmpty {
      lines.append("Custom instructions: \(Self.oneLine(options.customInstructions))")
    }
    if !item.context.isEmpty { lines.append("Context: \(Self.oneLine(item.context))") }
    if !item.dictionary.isEmpty {
      lines.append("Dictionary: \(item.dictionary.joined(separator: ", "))")
    }
    if let notes = item.notes { lines.append("Notes: \(notes)") }
    lines.append("\n**Text**\n\n" + Self.quoted(item.text))
  }

  /// Runs one call of the session and writes what it added to the feed. False when it failed.
  mutating func step(criteria: [String], _ action: () async -> Void) async -> Bool {
    let start = ContinuousClock.now
    await action()
    let elapsed = (ContinuousClock.now - start).inSeconds
    for item in session.feed[shown...] { lines.append(Self.markdown(item)) }
    shown = session.feed.count
    if case .failed(let error) = session.activity {
      lines.append("**ERROR**: \(error) in \(elapsed)")
      return false
    }
    lines.append("_\(elapsed), \(session.tokens) tokens so far\(explainTime())_")
    lines.append("\nCriteria:\n" + criteria.map { "- \($0)" }.joined(separator: "\n"))
    return true
  }

  /// The step's calls after its first, Fix, are Explain.
  private mutating func explainTime() -> String {
    let calls = engine.calls
    let explain = calls[timed...].dropFirst()
    timed = calls.count
    guard !explain.isEmpty else { return "" }
    let duration = explain.map(\.duration).reduce(.zero, +)
    return "; Explain \(duration.inSeconds), \(explain.map(\.tokens).reduce(0, +)) tokens"
  }

  func finish(failed: Bool) -> CaseReport {
    CaseReport(markdown: lines.joined(separator: "\n") + "\n", failed: failed)
  }

  private static func markdown(_ item: FeedItem) -> String {
    switch item {
    case .version(let version):
      "\n**Version \(version.number)** (\(origin(version.origin)))\n\n" + quoted(version.text)
        + "\n\n" + edit(version.edit)
    case .request(_, let text):
      "\n**Message**: \(text)"
    case .answer(_, let text):
      "\n**Answer**: \(text)"
    }
  }

  private static func edit(_ edit: Version.Edit) -> String {
    switch edit {
    case .translation(let language):
      return "Translated to \(language)"
    case .rewrite:
      return "Rewritten"
    case .corrections(let diff, let explanations):
      if diff.changes.isEmpty { return "No changes" }
      let reasons: [Int: Explanation]
      if case .ready(let ready) = explanations { reasons = ready } else { reasons = [:] }
      return diff.changes.map { change in
        let words = change.words
        let reason = reasons[change.id].map { "\($0.category.rawValue): \($0.reason)" }
        return "\(change.id). \"\(words[0])\" → \"\(words[1])\" — \(reason ?? "NO EXPLANATION")"
      }.joined(separator: "\n")
    }
  }

  private static func origin(_ origin: Version.Origin) -> String {
    switch origin {
    case .check: "check"
    case .recheck: "recheck"
    case .request: "request"
    case .rejection: "rejection"
    }
  }

  /// Every line of the text kept as it is, as a quote.
  private static func quoted(_ text: String) -> String {
    text.split(separator: "\n", omittingEmptySubsequences: false).map { "> \($0)" }
      .joined(separator: "\n")
  }

  private static func oneLine(_ text: String) -> String {
    text.split(whereSeparator: \.isNewline).joined(separator: " / ")
  }
}
