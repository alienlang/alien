import Foundation

#if !canImport(Darwin)
/// Only Darwin has Objective-C autorelease pools.
private func autoreleasepool(_ body: () -> Void) { body() }
#endif

/// Dedicated single-pthread SerialExecutor ensuring AlienDB actor jobs never hop OS threads.
public final class AlienDBSerialExecutor: SerialExecutor, @unchecked Sendable {
    private final class QueueState {
        private let mutex = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
        private let cond = UnsafeMutablePointer<pthread_cond_t>.allocate(capacity: 1)
        // Jobs and cleanups queue alike, in arrival order.
        var pending: [() -> Void] = []
        var stopped = false
        var workerThread: pthread_t?
        let threadName: String

        init(threadName: String) {
            self.threadName = threadName
            pthread_mutex_init(mutex, nil)
            pthread_cond_init(cond, nil)
        }

        deinit {
            pthread_cond_destroy(cond)
            cond.deallocate()
            pthread_mutex_destroy(mutex)
            mutex.deallocate()
        }

        func withLock<R>(_ body: () -> R) -> R {
            pthread_mutex_lock(mutex)
            defer { pthread_mutex_unlock(mutex) }
            return body()
        }

        /// Queue work, unless the thread was told to stop.
        func enqueue(_ work: @escaping () -> Void) -> Bool {
            withLock {
                guard !stopped else { return false }
                pending.append(work)
                pthread_cond_signal(cond)
                return true
            }
        }

        func runLoop() {
            #if canImport(Darwin)
            _ = pthread_setname_np(threadName)
            #endif
            // Wait for work and take it all in order, ending once the thread was told to stop and none is left.
            while let batch: [() -> Void] = withLock({
                while pending.isEmpty && !stopped { pthread_cond_wait(cond, mutex) }
                defer { pending = [] }
                return pending.isEmpty ? nil : pending
            }) {
                for work in batch { autoreleasepool { work() } }
            }
        }

        /// Tell the thread to stop. The first caller also joins it, or detaches it when called on it.
        func stopAndJoin() {
            let worker = withLock {
                defer { stopped = true }
                pthread_cond_broadcast(cond)
                return stopped ? nil : workerThread
            }
            if let worker { _ = isCurrentThread() ? pthread_detach(worker) : pthread_join(worker, nil) }
        }

        func isCurrentThread() -> Bool {
            withLock({ workerThread }).map { pthread_equal(pthread_self(), $0) != 0 } ?? false
        }
    }

    private let state: QueueState

    /// Create and launch a dedicated POSIX thread backing this SerialExecutor.
    public init(threadName: String = "com.alien.dbmobile.executor") {
        state = QueueState(threadName: threadName)

        var th: pthread_t?
        let rc = pthread_create(&th, nil, { rawCtx in
            Unmanaged<QueueState>.fromOpaque(rawCtx).takeRetainedValue().runLoop()
            return nil
        }, Unmanaged.passRetained(state).toOpaque())
        guard rc == 0, let worker = th else {
            preconditionFailure("AlienDBSerialExecutor failed to create dedicated pthread (errno=\(rc))")
        }
        state.withLock { state.workerThread = worker }
    }

    deinit {
        state.stopAndJoin()
    }

    /// Enqueue a runtime-retained UnownedJob onto the dedicated POSIX thread (Swift 5.9 SerialExecutor contract).
    public func enqueue(_ job: UnownedJob) {
        // Weakly held, so a job whose executor is going away does not run.
        let queued = state.enqueue { [weak self] in
            if let self { job.runSynchronously(on: self.asUnownedSerialExecutor()) }
        }
        if !queued {
            preconditionFailure("AlienDBSerialExecutor: cannot enqueue job after shutdown")
        }
    }

    /// Schedule an internal native cleanup closure on the dedicated POSIX thread.
    @discardableResult
    internal func scheduleCleanup(_ work: @escaping @Sendable () -> Void) -> Bool {
        state.enqueue(work)
    }

    /// Return the UnownedSerialExecutor handle for actor unownedExecutor pinning.
    public func asUnownedSerialExecutor() -> UnownedSerialExecutor {
        UnownedSerialExecutor(ordinary: self)
    }

    /// Return true when called on this executor's dedicated OS thread.
    public func isCurrentThread() -> Bool {
        state.isCurrentThread()
    }

    /// Drain pending jobs and join (or detach if called on worker) the dedicated OS thread cleanly.
    public func shutdown() {
        state.stopAndJoin()
    }
}
