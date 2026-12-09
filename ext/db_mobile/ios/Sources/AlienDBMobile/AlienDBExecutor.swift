import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Dedicated single-pthread SerialExecutor ensuring AlienDB actor jobs never hop OS threads.
public final class AlienDBSerialExecutor: SerialExecutor, @unchecked Sendable {
    private final class JobNode {
        let job: UnownedJob
        var next: JobNode?

        init(job: UnownedJob) {
            self.job = job
        }
    }

    private final class QueueState {
        var mutex = pthread_mutex_t()
        var cond = pthread_cond_t()
        var head: JobNode?
        var tail: JobNode?
        var stopped = false
        var joined = false
        var workerThread: pthread_t?
        let threadName: String
        unowned(unsafe) var executorRef: AlienDBSerialExecutor?

        init(threadName: String) {
            self.threadName = threadName
            pthread_mutex_init(&mutex, nil)
            pthread_cond_init(&cond, nil)
        }

        deinit {
            pthread_cond_destroy(&cond)
            pthread_mutex_destroy(&mutex)
        }

        func enqueue(_ job: UnownedJob) {
            let node = JobNode(job: job)
            pthread_mutex_lock(&mutex)
            if stopped {
                pthread_mutex_unlock(&mutex)
                return
            }
            if let currentTail = tail {
                currentTail.next = node
                tail = node
            } else {
                head = node
                tail = node
            }
            pthread_cond_signal(&cond)
            pthread_mutex_unlock(&mutex)
        }

        func runLoop() {
            #if canImport(Darwin)
            threadName.withCString { cName in
                _ = pthread_setname_np(cName)
            }
            #endif
            while true {
                pthread_mutex_lock(&mutex)
                while head == nil && !stopped {
                    pthread_cond_wait(&cond, &mutex)
                }
                if let node = head {
                    head = node.next
                    if head == nil {
                        tail = nil
                    }
                    pthread_mutex_unlock(&mutex)
                    guard let exec = executorRef else { continue }
                    let unownedExec = exec.asUnownedSerialExecutor()
                    #if canImport(Darwin)
                    autoreleasepool {
                        node.job.runSynchronously(on: unownedExec)
                    }
                    #else
                    node.job.runSynchronously(on: unownedExec)
                    #endif
                } else {
                    pthread_mutex_unlock(&mutex)
                    break
                }
            }
        }

        func stopAndJoin() {
            pthread_mutex_lock(&mutex)
            stopped = true
            let threadToJoin = joined ? nil : workerThread
            if threadToJoin != nil {
                joined = true
            }
            pthread_cond_broadcast(&cond)
            pthread_mutex_unlock(&mutex)

            if let th = threadToJoin {
                if pthread_equal(pthread_self(), th) == 0 {
                    _ = pthread_join(th, nil)
                }
            }
        }

        func isCurrentThread() -> Bool {
            pthread_mutex_lock(&mutex)
            let th = workerThread
            pthread_mutex_unlock(&mutex)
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
            pthread_mutex_lock(&self.state.mutex)
            self.state.workerThread = created
            pthread_mutex_unlock(&self.state.mutex)
        } else {
            // Thread creation failed: balance the retained reference to avoid leaking QueueState.
            Unmanaged<QueueState>.fromOpaque(retained).release()
            preconditionFailure("AlienDBSerialExecutor failed to create dedicated pthread (errno=\(rc))")
        }
    }

    deinit {
        state.stopAndJoin()
    }

    /// Enqueue an actor job onto the dedicated POSIX thread.
    public func enqueue(_ job: consuming ExecutorJob) {
        state.enqueue(UnownedJob(job))
    }

    /// Return the UnownedSerialExecutor handle for actor unownedExecutor pinning.
    public func asUnownedSerialExecutor() -> UnownedSerialExecutor {
        UnownedSerialExecutor(ordinary: self)
    }

    /// Return true when called on this executor's dedicated OS thread.
    public func isCurrentThread() -> Bool {
        state.isCurrentThread()
    }

    /// Drain pending jobs and join the dedicated OS thread cleanly.
    public func shutdown() {
        state.stopAndJoin()
    }
}
