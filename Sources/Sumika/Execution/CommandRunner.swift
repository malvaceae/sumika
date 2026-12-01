import Darwin
import Foundation
import os

struct CommandFailure: LocalizedError, Equatable, Sendable {
    enum Termination: Equatable, Sendable {
        case exit(Int32)
        case signal(Int32)
        case launch(Int32)
    }

    var termination: Termination
    var standardError: String

    var errorDescription: String? {
        let summary = switch termination {
        case .exit(let code): "終了コード\(code)"
        case .signal(let signal): "シグナル\(signal)で終了"
        case .launch(let code): "起動できませんでした (\(String(cString: strerror(code))))"
        }
        return standardError.isEmpty ? summary : "\(summary): \(standardError)"
    }
}

enum CommandRunner {
    static let shellPath = "/bin/zsh"
    static let terminationGracePeriod: TimeInterval = 2
    static let drainTimeout: TimeInterval = 1

    static func run(_ command: String) async throws -> String {
        let execution = try ShellExecution(command: command)
        return try await withTaskCancellationHandler {
            try await execution.result()
        } onCancel: {
            execution.cancel()
        }
    }
}

private final class ShellExecution: Sendable {
    private struct State {
        var output = BoundedData(limit: OutputLimit.bytes)
        var errors = BoundedData(limit: OutputLimit.errorBytes)
        var streams: [DispatchIO] = []
        var openStreams = 2
        var exitStatus: Int32?
        var isCancelled = false
        var outcome: Result<String, any Error>?
        var continuation: CheckedContinuation<String, any Error>?
    }

    private let processGroup: pid_t
    private let queue = DispatchQueue(label: "app.sumika.command", qos: .utility)
    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    init(command: String) throws {
        let output = try Self.makePipe()
        let errors: (read: Int32, write: Int32)
        do {
            errors = try Self.makePipe()
        } catch {
            close(output.read)
            close(output.write)
            throw error
        }
        let spawned = Self.spawn(command: command, output: output.write, errors: errors.write)
        close(output.write)
        close(errors.write)
        switch spawned {
        case .failure(let failure):
            close(output.read)
            close(errors.read)
            throw failure
        case .success(let pid):
            processGroup = pid
        }
        startReading(output.read, isOutput: true)
        startReading(errors.read, isOutput: false)
        startWaiting()
    }

    func result() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let outcome = state.withLockUnchecked { state -> Result<String, any Error>? in
                if state.outcome == nil {
                    state.continuation = continuation
                }
                return state.outcome
            }
            if let outcome {
                continuation.resume(with: outcome)
            }
        }
    }

    func cancel() {
        let alreadyFinished = state.withLockUnchecked { state -> Bool in
            state.isCancelled = true
            return state.outcome != nil
        }
        guard !alreadyFinished else { return }
        killpg(processGroup, SIGTERM)
        queue.asyncAfter(deadline: .now() + CommandRunner.terminationGracePeriod) { [self] in
            let running = state.withLockUnchecked { $0.exitStatus == nil || $0.openStreams > 0 }
            if running {
                killpg(processGroup, SIGKILL)
            }
        }
    }

    private func startReading(_ descriptor: Int32, isOutput: Bool) {
        let stream = DispatchIO(type: .stream, fileDescriptor: descriptor, queue: queue) { _ in
            close(descriptor)
        }
        stream.setLimit(lowWater: 1)
        state.withLockUnchecked { $0.streams.append(stream) }
        stream.read(offset: 0, length: Int.max, queue: queue) { [self] done, data, _ in
            if let data, !data.isEmpty {
                state.withLockUnchecked { state in
                    if isOutput {
                        state.output.append(data)
                    } else {
                        state.errors.append(data)
                    }
                }
            }
            if done {
                state.withLockUnchecked { $0.openStreams -= 1 }
                finishIfComplete()
            }
        }
    }

    private func startWaiting() {
        let pid = processGroup
        DispatchQueue.global(qos: .utility).async { [self] in
            var status: Int32 = 0
            while waitpid(pid, &status, 0) == -1 && errno == EINTR {}
            state.withLockUnchecked { $0.exitStatus = status }
            queue.asyncAfter(deadline: .now() + CommandRunner.drainTimeout) { [self] in
                let streams = state.withLockUnchecked { $0.streams }
                streams.forEach { $0.close(flags: .stop) }
            }
            finishIfComplete()
        }
    }

    private func finishIfComplete() {
        let ready = state.withLockUnchecked { state -> (CheckedContinuation<String, any Error>?, Result<String, any Error>)? in
            guard state.outcome == nil, state.openStreams == 0, let status = state.exitStatus else { return nil }
            let outcome = Self.outcome(
                status: status,
                isCancelled: state.isCancelled,
                output: state.output,
                errors: state.errors
            )
            state.outcome = outcome
            state.streams = []
            let continuation = state.continuation
            state.continuation = nil
            return (continuation, outcome)
        }
        if let (continuation, outcome) = ready {
            continuation?.resume(with: outcome)
        }
    }

    private static func outcome(status: Int32, isCancelled: Bool, output: BoundedData, errors: BoundedData) -> Result<String, any Error> {
        if isCancelled {
            return .failure(CancellationError())
        }
        let signal = status & 0x7F
        if signal == 0 && (status >> 8) & 0xFF == 0 {
            let text = String(decoding: output.data, as: UTF8.self).trimmingCharacters(in: .newlines)
            return .success(OutputLimit.apply(to: text, truncated: output.isTruncated))
        }
        let standardError = String(decoding: errors.data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let termination: CommandFailure.Termination = signal == 0 ? .exit((status >> 8) & 0xFF) : .signal(signal)
        return .failure(CommandFailure(termination: termination, standardError: String(standardError.prefix(500))))
    }

    private static func makePipe() throws -> (read: Int32, write: Int32) {
        var descriptors: [Int32] = [0, 0]
        guard pipe(&descriptors) == 0 else {
            throw CommandFailure(termination: .launch(errno), standardError: "")
        }
        for descriptor in descriptors {
            _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        }
        return (descriptors[0], descriptors[1])
    }

    private static func spawn(command: String, output: Int32, errors: Int32) -> Result<pid_t, CommandFailure> {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, output, STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions, errors, STDERR_FILENO)
        posix_spawn_file_actions_addchdir_np(&actions, NSHomeDirectory())

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        let flags = POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK
        posix_spawnattr_setflags(&attributes, Int16(flags))
        posix_spawnattr_setpgroup(&attributes, 0)
        var defaultSignals = sigset_t()
        sigfillset(&defaultSignals)
        posix_spawnattr_setsigdefault(&attributes, &defaultSignals)
        var emptyMask = sigset_t()
        sigemptyset(&emptyMask)
        posix_spawnattr_setsigmask(&attributes, &emptyMask)

        let arguments = [CommandRunner.shellPath, "-c", command].map { strdup($0) }
        let environment = ProcessInfo.processInfo.environment.map { strdup("\($0.key)=\($0.value)") }
        defer { (arguments + environment).forEach { free($0) } }

        var pid: pid_t = 0
        let code = posix_spawn(&pid, CommandRunner.shellPath, &actions, &attributes, arguments + [nil], environment + [nil])
        guard code == 0 else {
            return .failure(CommandFailure(termination: .launch(code), standardError: ""))
        }
        return .success(pid)
    }
}
