import Darwin
import Foundation

final class CommandRunner {
    private let overlap = OverlapGuard()
    private let state = NSLock()
    private var process: Process?
    private var cancelRequested = false
    private var stopped = false

    func run(_ command: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard overlap.begin() else {
            state.lock()
            cancelRequested = true
            let running = process
            state.unlock()
            stopProcess(running)
            return
        }
        state.lock()
        cancelRequested = false
        stopped = false
        state.unlock()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", command]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.qualityOfService = .utility
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        let stdoutCapture = BoundedBytes(limit: CommandText.displayLimit * 4)
        let stderrCapture = BoundedBytes(limit: 16 * 1024)
        let drained = DispatchGroup()
        Self.drain(stdout, into: stdoutCapture, group: drained)
        Self.drain(stderr, into: stderrCapture, group: drained)
        process.terminationHandler = { [weak self] process in
            drained.wait()
            let outputCapture = stdoutCapture.snapshot()
            let errorCapture = stderrCapture.snapshot()
            let output = String(decoding: outputCapture.data, as: UTF8.self)
            let errorText = String(decoding: errorCapture.data, as: UTF8.self)
            let outcome = self?.finish(
                process,
                output: output,
                outputTruncated: outputCapture.truncated,
                errorText: errorText
            )
            switch outcome {
            case .rerun:
                DispatchQueue.main.async {
                    self?.run(command, completion: completion)
                }
            case .report(let result):
                completion(result)
            case .ignore, nil:
                break
            }
        }
        self.process = process
        do {
            try process.run()
        } catch {
            overlap.end()
            self.process = nil
            completion(.failure(error))
        }
    }

    func stop() {
        state.lock()
        stopped = true
        cancelRequested = false
        let running = process
        state.unlock()
        stopProcess(running)
    }

    private func stopProcess(_ process: Process?) {
        guard let process, process.isRunning else { return }
        let pid = process.processIdentifier
        guard pid > 0 else { return }
        kill(pid, SIGTERM)
    }

    private enum Finish {
        case rerun
        case report(Result<String, Error>)
        case ignore
    }

    private static func drain(_ pipe: Pipe, into capture: BoundedBytes, group: DispatchGroup) {
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            let handle = pipe.fileHandleForReading
            while true {
                let chunk: Data
                do {
                    guard let data = try handle.read(upToCount: 65_536), !data.isEmpty else { break }
                    chunk = data
                } catch {
                    break
                }
                capture.append(chunk)
            }
            group.leave()
        }
    }

    private func finish(_ process: Process, output: String, outputTruncated: Bool, errorText: String) -> Finish {
        state.lock()
        let cancelled = cancelRequested && !stopped
        let shouldReport = !stopped
        cancelRequested = false
        state.unlock()
        overlap.end()
        self.process = nil
        if cancelled {
            return .rerun
        }
        guard shouldReport else { return .ignore }
        if process.terminationStatus == 0 {
            let text = CommandText.limited(output.trimmingCharacters(in: .newlines), truncated: outputTruncated)
            return .report(.success(text))
        }
        let detail = errorText.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = detail.isEmpty ? "終了コード \(process.terminationStatus)" : "終了コード \(process.terminationStatus): \(detail)"
        return .report(.failure(CommandError(message: String(message.prefix(500)))))
    }
}

struct CommandError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}
