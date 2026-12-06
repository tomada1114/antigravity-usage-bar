import AntigravityUsageBarCore
import Foundation
import os

/// What running the command came to.
private enum Outcome: Sendable {
    case cancelledBeforeLaunch
    case finished(UsageReport)
    case launchFailed
    case timedOut
}

/// The `agy`-backed adapter for ``AntigravityUsageBarCore/UsageReading``.
///
/// It runs `agy usage --json` from the first of
/// ``AntigravityUsageBarCore/AgyCLI/candidatePaths(home:)`` that is executable, and hands
/// back the exit status, standard output, and standard error untouched; what they mean is
/// ``AntigravityUsageBarCore/UsageReport/snapshot()``'s decision
/// (`docs/architecture/adr/0004-agy-usage-data-source.md`).
///
/// Translation only: no executable becomes ``AntigravityUsageBarCore/UsageError/cliNotFound``,
/// a failed launch ``AntigravityUsageBarCore/UsageError/cliFailed(status:)`` with a `nil`
/// status, a run past `timeout` is terminated and becomes
/// ``AntigravityUsageBarCore/UsageError/timedOut``, and a cancelled task terminates the
/// run and becomes ``AntigravityUsageBarCore/UsageError/cancelled``. Nothing the command
/// prints is logged. Checked by `AgyCLIUsageReaderTests` under `just test-local`.
public struct AgyCLIUsageReader: UsageReading {
    private let timeout: Duration
    private let candidates: [String]
    private let arguments: [String]

    /// - Parameters:
    ///   - timeout: How long one run may take, from ``AntigravityUsageBarCore/Tuning``.
    ///   - candidates: Where to look for the executable, in order; Core's list for the
    ///     current user by default. A test passes its own.
    ///   - arguments: What to run it with; ``AntigravityUsageBarCore/AgyCLI/arguments``
    ///     by default. A test passes its own, to run a stand-in executable.
    public init(
        timeout: Duration,
        candidates: [String] = AgyCLI.candidatePaths(home: NSHomeDirectory()),
        arguments: [String] = AgyCLI.arguments,
    ) {
        self.timeout = timeout
        self.candidates = candidates
        self.arguments = arguments
    }

    /// Runs `process` to completion, or terminates it after `timeout` seconds.
    ///
    /// `cancelled` is held while launching, and by the cancellation handler while it
    /// terminates: `Process.terminate()` raises an exception for a child not yet launched,
    /// so the handler terminates only a running child, and a launch after a cancellation
    /// never starts.
    private static func run(
        _ process: Process,
        timeout: TimeInterval,
        cancelled: OSAllocatedUnfairLock<Bool>,
    ) -> Outcome {
        let output = Pipe()
        let errorOutput = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errorOutput
        let launch: Outcome? = cancelled.withLock { isCancelled in
            if isCancelled {
                return .cancelledBeforeLaunch
            }
            do {
                try process.run()
                return nil
            } catch {
                return .launchFailed
            }
        }
        if let launch {
            return launch
        }
        let timedOut = OSAllocatedUnfairLock(initialState: false)
        let watchdog = DispatchWorkItem {
            guard process.isRunning else {
                return
            }
            timedOut.withLock { $0 = true }
            process.terminate()
        }
        DispatchQueue.global(qos: .utility).asyncAfter(
            deadline: .now() + timeout,
            execute: watchdog,
        )
        // Both pipes are drained at once: a child blocked writing to a full pipe never
        // exits, and reading one to its end first could wait on the other forever.
        let errorData = OSAllocatedUnfairLock(initialState: Data())
        let group = DispatchGroup()
        DispatchQueue.global(qos: .utility).async(group: group) {
            let data = errorOutput.fileHandleForReading.readDataToEndOfFile()
            errorData.withLock { $0 = data }
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()
        watchdog.cancel()
        if timedOut.withLock({ $0 }) {
            return .timedOut
        }
        return .finished(UsageReport(
            exitStatus: process.terminationStatus,
            output: data,
            errorOutput: errorData.withLock { $0 },
        ))
    }

    public func readUsage() async throws(UsageError) -> UsageReport {
        guard let path = candidates.first(where: FileManager.default.isExecutableFile(atPath:))
        else {
            throw .cliNotFound
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let timeoutSeconds = timeout / .seconds(1)
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        let outcome = await withTaskCancellationHandler {
            // `Process` blocks until the child exits, so it runs on a Dispatch thread
            // rather than on the cooperative pool Swift concurrency shares with the app.
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(returning: Self.run(
                        process,
                        timeout: timeoutSeconds,
                        cancelled: cancelled,
                    ))
                }
            }
        } onCancel: {
            cancelled.withLock { isCancelled in
                isCancelled = true
                if process.isRunning {
                    process.terminate()
                }
            }
        }
        if Task.isCancelled {
            throw .cancelled
        }
        switch outcome {
        case .cancelledBeforeLaunch:
            throw .cancelled

        case .launchFailed:
            throw .cliFailed(status: nil)

        case .timedOut:
            throw .timedOut

        case let .finished(report):
            return report
        }
    }
}
