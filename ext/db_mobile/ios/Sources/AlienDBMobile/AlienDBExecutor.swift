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

    private final class JobNode {
        let item: QueueItem
        var next: JobNode?

        init(item: QueueItem) {
            self.item = item
        }
    }

    private final class QueueState {
        let mutex: UnsafeMutablePointer<pthread_mutex_t>
        let cond: UnsafeMutablePointer<pthread_cond_t>
        var head: JobNode?
        var tail: JobNode?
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

        func enqueueJob(_ job: UnownedJob) {
            let node = JobNode(item: .swiftJob(job))
            pthread_mutex_lock(mutex)
            if stopped {
                pthread_mutex_unlock(mutex)
                preconditionFailure("AlienDBSerialExecutor: cannot enqueue job after shutdown")
            }
            appendLocked(node)
            pthread_cond_signal(cond)
            pthread_mutex_unlock(mutex)
        }

        func enqueueCleanup(_ work: @escaping @Sendable () -> Void) -> Bool {
            let node = JobNode(item: .cleanup(work))
            pthread_mutex_lock(mutex)
            if stopped {
                pthread_mutex_unlock(mutex)
                return false
            }
            appendLocked(node)
            pthread_cond_signal(cond)
            pthread_mutex_unlock(mutex)
            return true
        }

        private func appendLocked(_ node: JobNode) {
            if let currentTail = tail {
                currentTail.next = node
                tail = node
            } else {
                head = node
                tail = node
            }
        }

        func runLoop() {
            #if canImport(Darwin)
            threadName.withCString { cName in
                _ = pthread_setname_np(cName)
            }
            #endif
            while true {
                pthread_mutex_lock(mutex)
                while head == nil && !stopped {
                    pthread_cond_wait(cond, mutex)
                }
                if let node = head {
                    head = node.next
                    if head == nil {
                        tail = nil
                    }
                    pthread_mutex_unlock(mutex)
                    runItem(node.item)
                } else {
                    pthread_mutex_unlock(mutex)
                    break
                }
            }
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
            if let th = candidate {
                if pthread_equal(pthread_self(), th) != 0 {
                    reaped = true
                    pthread_cond_broadcast(cond)
                    pthread_mutex_unlock(mutex)
                    _ = pthread_detach(th)
                    return
                }
                reaped = true
            }
            pthread_cond_broadcast(cond)
            pthread_mutex_unlock(mutex)

            if let th = candidate {
                _ = pthread_join(th, nil)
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
        state.enqueueJob(job)
    }

    /// Schedule an internal native cleanup closure on the dedicated POSIX thread.
    @discardableResult
    internal func scheduleCleanup(_ work: @escaping @Sendable () -> Void) -> Bool {
        state.enqueueCleanup(work)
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
