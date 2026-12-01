import Foundation
import Testing
@testable import Sumika

struct CommandRunnerTests {
    @Test func standardOutputIsReturnedWithoutTrailingNewlines() async throws {
        #expect(try await CommandRunner.run("printf 'a\\nb\\n\\n'") == "a\nb")
    }

    @Test func commandsRunInTheHomeDirectory() async throws {
        #expect(try await CommandRunner.run("pwd") == NSHomeDirectory())
    }

    @Test func largeOutputIsCut() async throws {
        let text = try await CommandRunner.run("/usr/bin/python3 -c 'print(\"x\" * 400000, end=\"\")'")
        #expect(text.hasPrefix(String(repeating: "x", count: 100)))
        #expect(text.hasSuffix(OutputLimit.truncationNotice))
        #expect(text.count == OutputLimit.characters + 1 + OutputLimit.truncationNotice.count)
    }

    @Test func failureReportsTheExitCodeAndStandardError() async {
        await #expect(throws: CommandFailure(termination: .exit(3), standardError: "oops")) {
            try await CommandRunner.run("echo oops >&2; exit 3")
        }
    }

    @Test func cancellationStopsTheWholeProcessGroup() async throws {
        let marker = "31.\(Int.random(in: 100_000...999_999))"
        let task = Task {
            try await CommandRunner.run("sleep \(marker) & wait")
        }
        try await Task.sleep(for: .milliseconds(300))
        let started = ContinuousClock.now
        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
        #expect(ContinuousClock.now - started < .seconds(3))
        let check = Process()
        check.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        check.arguments = ["-f", "sleep \(marker)"]
        try check.run()
        check.waitUntilExit()
        #expect(check.terminationStatus == 1)
    }
}

struct OutputLimitTests {
    @Test func shortTextStays() {
        #expect(OutputLimit.apply(to: "12:00", truncated: false) == "12:00")
    }

    @Test func truncatedTextShowsTheNotice() {
        #expect(OutputLimit.apply(to: "12:00", truncated: true) == "12:00\n" + OutputLimit.truncationNotice)
    }

    @Test func boundedDataKeepsOnlyTheLimit() {
        var data = BoundedData(limit: 4)
        data.append(Data("abc".utf8))
        data.append(Data("def".utf8))
        #expect(data.data == Data("abcd".utf8))
        #expect(data.isTruncated)
    }
}
