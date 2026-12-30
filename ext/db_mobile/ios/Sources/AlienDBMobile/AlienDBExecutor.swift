import Foundation

#if !canImport(Darwin)
/// Only Darwin has Objective-C autorelease pools.
private func autoreleasepool(_ body: () -> Void) { body() }
#endif

/// Dedicated single-pthread SerialExecutor ensuring AlienDB actor jobs never hop OS threads.
public final class AlienDBSerialExecutor: SerialExecutor, @unchecked Sendable {
    private enum QueueItem {
        case swiftJob(UnownedJob)
        case cleanup(@Sendable () -> Void)
    }

    private final class QueueState {
        private let mutex = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
        private let cond = UnsafeMutablePointer<pthread_cond_t>.allocate(capacity: 1)
        var pending: [QueueItem] = []
        var stopped = false
        var workerThread: pthread_t?
        let threadName: String
        weak var executorRef: AlienDBSerialExecutor?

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

        /// Queue an item, unless the thread was told to stop.
        func enqueue(_ item: QueueItem) -> Bool {
            withLock {
                guard !stopped else { return false }
                pending.append(item)
                pthread_cond_signal(cond)
                return true
            }
        }

        func runLoop() {
            #if canImport(Darwin)
            _ = pthread_setname_np(threadName)
            #endif
            while let batch = nextBatch() {
                for item in batch { autoreleasepool { run(item) } }
            }
        }

        /// Wait for items and take them all in order, or nil once the thread was told to stop and none are left.
        private func nextBatch() -> [QueueItem]? {
            withLock {
                while pending.isEmpty && !stopped { pthread_cond_wait(cond, mutex) }
                defer { pending = [] }
                return pending.isEmpty ? nil : pending
            }
        }

        private func run(_ item: QueueItem) {
            switch item {
            case let .swiftJob(job):
                guard let exec = executorRef else { return }
                job.runSynchronously(on: exec.asUnownedSerialExecutor())
            case let .cleanup(work):
                work()
            }
        }

        /// Tell the thread to stop. The first caller also joins it, or detaches it when called on it.
        func stopAndJoin() {
            let worker = withLock {
                defer { stopped = true }
                pthread_cond_broadcast(cond)
                return stopped ? nil : workerThread
            }
            guard let worker else { return }
            _ = isCurrentThread() ? pthread_detach(worker) : pthread_join(worker, nil)
        }

        func isCurrentThread() -> Bool {
            guard let worker = withLock({ workerThread }) else { return false }
            return pthread_equal(pthread_self(), worker) != 0
        }
    }

    private let state: QueueState

    /// Create and launch a dedicated POSIX thread backing this SerialExecutor.
    public init(threadName: String = "com.alien.dbmobile.executor") {
        state = QueueState(threadName: threadName)
        state.executorRef = self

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
        if !state.enqueue(.swiftJob(job)) {
            preconditionFailure("AlienDBSerialExecutor: cannot enqueue job after shutdown")
        }
    }

    /// Schedule an internal native cleanup closure on the dedicated POSIX thread.
    @discardableResult
    internal func scheduleCleanup(_ work: @escaping @Sendable () -> Void) -> Bool {
        state.enqueue(.cleanup(work))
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
