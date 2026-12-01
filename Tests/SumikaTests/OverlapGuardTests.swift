import Foundation
import Testing
@testable import Sumika

struct OverlapGuardTests {
    @Test func secondBeginIsRejectedUntilEnd() {
        let guard_ = OverlapGuard()
        #expect(guard_.begin())
        #expect(!guard_.begin())
        guard_.end()
        #expect(guard_.begin())
    }
}

struct CommandTextTests {
    @Test func shortTextStays() {
        #expect(CommandText.limited("12:00") == "12:00")
    }

    @Test func flaggedShortTextShowsTheCut() {
        let text = CommandText.limited("12:00", truncated: true)
        #expect(text.hasPrefix("12:00"))
        #expect(text.hasSuffix("… (表示を切り詰めました)"))
    }

    @Test func longTextIsCut() {
        let text = String(repeating: "a", count: CommandText.displayLimit + 3)
        let limited = CommandText.limited(text)
        #expect(limited.hasPrefix(String(repeating: "a", count: CommandText.displayLimit)))
        #expect(limited.hasSuffix("… (表示を切り詰めました)"))
        #expect(limited.count == CommandText.displayLimit + "\n… (表示を切り詰めました)".count)
    }
}

struct WebURLTests {
    @Test func acceptsHTTP() {
        #expect(webURL(from: "https://example.com/a.svg")?.host == "example.com")
        #expect(webURL(from: "http://example.com") != nil)
    }

    @Test func rejectsOtherSchemes() {
        #expect(webURL(from: "file:///tmp/a.svg") == nil)
        #expect(webURL(from: "https://") == nil)
        #expect(webURL(from: "") == nil)
        #expect(webURL(from: nil) == nil)
    }
}

struct RefreshIntervalTests {
    @Test func subsecondBecomesOneSecond() {
        #expect(RefreshInterval.normalized(0.2) == 1)
        #expect(RefreshInterval.normalized(10) == 10)
        #expect(RefreshInterval.normalized(nil) == nil)
        #expect(RefreshInterval.normalized(0) == nil)
    }
}

struct BoundedBytesTests {
    @Test func keepsOnlyTheLimit() {
        let bytes = BoundedBytes(limit: 4)
        bytes.append(Data("abcdef".utf8))
        let snap = bytes.snapshot()
        #expect(String(decoding: snap.data, as: UTF8.self) == "abcd")
        #expect(snap.truncated)
    }
}

struct CommandRunnerTests {
    @Test func largeOutputFinishes() async {
        let runner = CommandRunner()
        let result: Result<String, Error> = await withCheckedContinuation { continuation in
            runner.run("/usr/bin/python3 -c 'print(\"x\"*200000, end=\"\")'") { result in
                continuation.resume(returning: result)
            }
        }
        guard case .success(let text) = result else {
            Issue.record("コマンドが失敗しました")
            return
        }
        #expect(text.hasSuffix("… (表示を切り詰めました)"))
        #expect(text.hasPrefix(String(repeating: "x", count: 100)))
        #expect(text.count < 200_000)
    }
}

struct InstanceLockTests {
    @Test func secondProcessIsRejected() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("instance.lock")
        let holder = InstanceLock()
        #expect(holder.acquire(at: url))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [
            "-c",
            """
            import fcntl, os, sys
            fd = os.open(sys.argv[1], os.O_CREAT | os.O_RDWR)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                print("ok")
            except OSError:
                print("busy")
            """,
            url.path,
        ]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        #expect(output?.trimmingCharacters(in: .whitespacesAndNewlines) == "busy")
    }
}
