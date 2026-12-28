import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Dedicated single-pthread SerialExecutor ensuring AlienDB actor jobs never hop OS threads.
public final class AlienDBSerialExecutor: SerialExecutor, @unchecked Sendable {
    private enum QueueItem {
        case swiftJob(UnownedJob)
        case cleanup(@Sendable () -> Void)
    }

    private final class QueueState {
        let mutex: UnsafeMutablePointer<pthread_mutex_t>
        let cond: UnsafeMutablePointer<pthread_cond_t>
        var pending: [QueueItem] = []
        var stopped = false
        var reaped = false
        var workerThread: pthread_t?
        let threadName: String
        weak var executorRef: AlienDBSerialExecutor?

        init(threadName: String) {
            self.threadName = threadName
            self.mutex = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
            self.cond = UnsafeMutablePointer<pthread_cond_t>.allocate(capacity: 1)
            pthread_mutex_init(self.mutex, nil)
            pthread_cond_init(self.cond, nil)
        }

        deinit {
            pthread_cond_destroy(cond)
            cond.deallocate()
            pthread_mutex_destroy(mutex)
            mutex.deallocate()
        }

        /// Queue an item, unless the thread was told to stop.
        func enqueue(_ item: QueueItem) -> Bool {
            pthread_mutex_lock(mutex)
            defer { pthread_mutex_unlock(mutex) }
            if stopped {
                return false
            }
            pending.append(item)
            pthread_cond_signal(cond)
            return true
        }

        func runLoop() {
            #if canImport(Darwin)
            threadName.withCString { cName in
                _ = pthread_setname_np(cName)
            }
            #endif
            while let batch = nextBatch() {
                for item in batch {
                    runItem(item)
                }
            }
        }

        /// Wait for items and take them all in order, or nil once the thread was told to stop and none are left.
        private func nextBatch() -> [QueueItem]? {
            pthread_mutex_lock(mutex)
            defer { pthread_mutex_unlock(mutex) }
            while pending.isEmpty && !stopped {
                pthread_cond_wait(cond, mutex)
            }
            defer { pending = [] }
            return pending.isEmpty ? nil : pending
        }

        private func runItem(_ item: QueueItem) {
            #if canImport(Darwin)
            autoreleasepool {
                executeItem(item)
            }
            #else
            executeItem(item)
            #endif
        }

        private func executeItem(_ item: QueueItem) {
            switch item {
            case let .swiftJob(job):
                guard let exec = executorRef else { return }
                job.runSynchronously(on: exec.asUnownedSerialExecutor())
            case let .cleanup(work):
                work()
            }
        }

        func stopAndJoin() {
            pthread_mutex_lock(mutex)
            stopped = true
            let candidate = reaped ? nil : workerThread
            if candidate != nil { reaped = true }
            pthread_cond_broadcast(cond)
            pthread_mutex_unlock(mutex)

            if let th = candidate {
                if pthread_equal(pthread_self(), th) != 0 {
                    _ = pthread_detach(th)
                } else {
                    _ = pthread_join(th, nil)
                }
            }
        }

        func isCurrentThread() -> Bool {
            pthread_mutex_lock(mutex)
            let th = workerThread
            pthread_mutex_unlock(mutex)
            guard let worker = th else { return false }
            return pthread_equal(pthread_self(), worker) != 0
        }
    }

    private let state: QueueState

    /// Create and launch a dedicated POSIX thread backing this SerialExecutor.
    public init(threadName: String = "com.alien.dbmobile.executor") {
        self.state = QueueState(threadName: threadName)
        self.state.executorRef = self

        let retained = Unmanaged.passRetained(self.state).toOpaque()
        var th: pthread_t?
        let rc = pthread_create(&th, nil, { rawCtx in
            let queueState = Unmanaged<QueueState>.fromOpaque(rawCtx).takeRetainedValue()
            queueState.runLoop()
            return nil
        }, retained)

        if rc == 0, let created = th {
            pthread_mutex_lock(self.state.mutex)
            self.state.workerThread = created
            pthread_mutex_unlock(self.state.mutex)
        } else {
            // Thread creation failed: balance the retained reference to avoid leaking QueueState.
            Unmanaged<QueueState>.fromOpaque(retained).release()
            preconditionFailure("AlienDBSerialExecutor failed to create dedicated pthread (errno=\(rc))")
        }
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
