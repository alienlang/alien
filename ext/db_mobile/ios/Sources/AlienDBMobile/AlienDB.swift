import Foundation
import AlienDBMobileCore

/// Result metadata returned when opening a database handle.
public struct AlienDBOpenResult: Sendable, Equatable, Hashable {
    public let writable: Bool
    public let durabilityDegraded: Bool

    public init(writable: Bool, durabilityDegraded: Bool) {
        self.writable = writable
        self.durabilityDegraded = durabilityDegraded
    }
}

/// Typed ADMQ v1 value tree with signed 61-bit integer and finite f64 validation.
public indirect enum ADMQValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case int64(Int64)
    case double(Double)
    case string(String)
    case bytes(Data)
    case list([ADMQValue])

    /// Maximum nesting depth permitted by ADMQ v1 (body is level 1).
    public static let maxDepth = 8

    /// Encode an ADMQ v1 request envelope (magic, version, length, opcode, body, CRC32C).
    public static func encodeRequest(opCode: UInt32, body: ADMQValue) throws -> Data {
        var payload = Data()
        payload.reserveCapacity(64)
        // Header placeholder: 16 bytes (magic "ADMQ", version=1, total_len, opcode).
        payload.append(contentsOf: [0x41, 0x44, 0x4D, 0x51])
        appendLE32(&payload, 1)
        appendLE32(&payload, 0)
        appendLE32(&payload, opCode)
        try encodeValue(body, depth: 1, into: &payload)
        let totalLen = payload.count + 4
        guard totalLen <= AlienDB.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(totalLen)
        }
        writeLE32(&payload, at: 8, value: UInt32(totalLen))
        let crc = crc32c(payload)
        appendLE32(&payload, crc)
        return payload
    }

    private static func encodeValue(_ val: ADMQValue, depth: Int, into out: inout Data) throws {
        guard depth <= maxDepth else {
            throw AlienDBError.nestingTooDeep
        }
        switch val {
        case .null:
            out.append(0)
        case let .bool(flag):
            out.append(flag ? 2 : 1)
        case let .int64(num):
            let checked = try AlienDBIntegerLimits.validate(num)
            out.append(3)
            appendLE64(&out, UInt64(bitPattern: checked))
        case let .double(dbl):
            guard dbl.isFinite else {
                throw AlienDBError.nonFiniteDouble
            }
            let canonical = (dbl == 0.0) ? 0.0 : dbl
            out.append(4)
            appendLE64(&out, canonical.bitPattern)
        case let .string(str):
            let utf8 = Array(str.utf8)
            out.append(5)
            appendLE32(&out, UInt32(utf8.count))
            out.append(contentsOf: utf8)
        case let .bytes(raw):
            out.append(6)
            appendLE32(&out, UInt32(raw.count))
            out.append(raw)
        case let .list(items):
            out.append(7)
            appendLE32(&out, UInt32(items.count))
            for item in items {
                try encodeValue(item, depth: depth + 1, into: &out)
            }
        }
    }

    private static func appendLE32(_ out: inout Data, _ v: UInt32) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func writeLE32(_ out: inout Data, at offset: Int, value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { bytes in
            out.replaceSubrange(offset..<(offset + 4), with: bytes)
        }
    }

    private static func appendLE64(_ out: inout Data, _ v: UInt64) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func crc32c(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0x82F6_3B78
                } else {
                    crc >>= 1
                }
            }
        }
        return crc ^ 0xFFFF_FFFF
    }
}

/// Thread-confined Swift actor owning an AlienDB Mobile native shell and database handle.
/// All native operations execute on a dedicated single-pthread SerialExecutor so OS-thread handles never hop.
public actor AlienDB {
    /// Maximum ADMQ request payload size (16 MiB, design section 5.5).
    public static let maxRequestBytes = 16 * 1024 * 1024

    /// Maximum ADMR response payload size (4 MiB, design section 5.5).
    public static let maxResponseBytes = 4 * 1024 * 1024

    /// Maximum database name length (120 ASCII bytes, storage design section 6.6).
    public static let maxDatabaseNameBytes = 120

    /// Maximum coalesced live-generation entries tracked per handle.
    public static let maxLiveGenerationEntries = 256

    /// Default per-process memory budget (64 MiB).
    public static let defaultProcessBudgetBytes: UInt64 = 64 * 1024 * 1024

    /// Default open-slot cap per shell.
    public static let defaultMaxOpenSlots: UInt32 = 4

    /// Relative storage root inside the app's own private container (no shared App Group containers).
    public static let relativeStorageRoot = "Library/Application Support/AlienDB-Mobile-v1"

    /// Thread-safe synchronous delivery hub for durability-lost callbacks so events fired during
    /// adm_db_close reach still-open observers before observation streams are finished.
    private final class DurabilityHub: @unchecked Sendable {
        private let lock = NSLock()
        private var observers: [UUID: AsyncStream<AlienDBDurabilityLossEvent>.Continuation] = [:]
        private var lastLoss: AlienDBDurabilityLossEvent?

        func addObserver(_ id: UUID, continuation: AsyncStream<AlienDBDurabilityLossEvent>.Continuation) {
            lock.lock()
            observers[id] = continuation
            lock.unlock()
        }

        func removeObserver(_ id: UUID) {
            lock.lock()
            observers.removeValue(forKey: id)
            lock.unlock()
        }

        func deliver(_ event: AlienDBDurabilityLossEvent) {
            lock.lock()
            if let prev = lastLoss {
                lastLoss = AlienDBDurabilityLossEvent(
                    fromLsn: min(prev.fromLsn, event.fromLsn),
                    toLsn: max(prev.toLsn, event.toLsn)
                )
            } else {
                lastLoss = event
            }
            let targets = Array(observers.values)
            lock.unlock()

            for continuation in targets {
                continuation.yield(event)
            }
        }

        func takeLastLoss() -> AlienDBDurabilityLossEvent? {
            lock.lock()
            let val = lastLoss
            lastLoss = nil
            lock.unlock()
            return val
        }

        func finishAll() {
            lock.lock()
            let targets = Array(observers.values)
            observers.removeAll()
            lock.unlock()

            for continuation in targets {
                continuation.finish()
            }
        }
    }

    private let executor: AlienDBSerialExecutor
    private let ownsExecutor: Bool
    private let rootPath: String
    private let containerPath: String
    private let processBudgetBytes: UInt64
    private let maxOpenSlots: UInt32
    private var isShutdown = false
    private var shell: OpaquePointer?
    private var handle: OpaquePointer?
    private var responseBuffer: [UInt8] = []
    private let durabilityHub = DurabilityHub()
    private var liveObservers: [UUID: (queryTag: String, continuation: AsyncStream<AlienDBLiveHint>.Continuation)] = [:]
    private var liveGenerations: [String: UInt64] = [:]
    private let bridgeEmitter = AlienDBBridgeEmitter()

    /// Dedicated custom SerialExecutor preventing actor jobs from hopping across OS threads.
    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        executor.asUnownedSerialExecutor()
    }

    /// Compute the private app-container storage root without creating directories prematurely.
    /// Shared App Group containers are explicitly unsupported in v1 (design section 5.6).
    public static func defaultStoragePaths() -> (rootDir: URL, containerDir: URL) {
        let homePath = NSHomeDirectory()
        let containerURL = URL(fileURLWithPath: homePath, isDirectory: true)
        let rootURL = containerURL.appendingPathComponent(relativeStorageRoot, isDirectory: true)
        return (rootURL, containerURL)
    }

    /// Validate an Int64 value against Alien's signed 61-bit fixnum range before ADMQ encoding.
    @discardableResult
    public static func validateSigned61(_ value: Int64) throws -> Int64 {
        try AlienDBIntegerLimits.validate(value)
    }

    /// Initialize an AlienDB Mobile instance strictly scoped to the app's private container.
    /// Native shell creation runs lazily on the dedicated executor pthread.
    public init(
        processBudgetBytes: UInt64 = defaultProcessBudgetBytes,
        maxOpenSlots: UInt32 = defaultMaxOpenSlots,
        executor: AlienDBSerialExecutor? = nil
    ) throws {
        let defaults = Self.defaultStoragePaths()
        try self.init(
            rootDirectory: defaults.rootDir,
            containerDirectory: defaults.containerDir,
            processBudgetBytes: processBudgetBytes,
            maxOpenSlots: maxOpenSlots,
            executor: executor
        )
    }

    /// Test-only initializer permitting explicit root/container paths while still rejecting shared App Group containers.
    internal init(
        rootDirectory: URL,
        containerDirectory: URL,
        processBudgetBytes: UInt64 = defaultProcessBudgetBytes,
        maxOpenSlots: UInt32 = defaultMaxOpenSlots,
        executor: AlienDBSerialExecutor? = nil
    ) throws {
        let resolvedRoot = rootDirectory.standardizedFileURL.path
        let resolvedContainer = containerDirectory.standardizedFileURL.path

        if Self.isForbiddenSharedContainerPath(resolvedRoot) || Self.isForbiddenSharedContainerPath(resolvedContainer) {
            throw AlienDBError.badArg
        }
        guard !resolvedRoot.isEmpty && !resolvedContainer.isEmpty && maxOpenSlots > 0 else {
            throw AlienDBError.badArg
        }

        self.rootPath = resolvedRoot
        self.containerPath = resolvedContainer
        self.processBudgetBytes = processBudgetBytes
        self.maxOpenSlots = maxOpenSlots

        if let provided = executor {
            self.executor = provided
            self.ownsExecutor = false
        } else {
            self.executor = AlienDBSerialExecutor()
            self.ownsExecutor = true
        }
    }

    private struct UncheckedOpaquePtr: @unchecked Sendable {
        let raw: OpaquePointer?
    }

    deinit {
        let leakedHandle = UncheckedOpaquePtr(raw: handle)
        let leakedShell = UncheckedOpaquePtr(raw: shell)
        handle = nil
        shell = nil
        let hub = durabilityHub
        let exec = executor
        let shouldShutdown = ownsExecutor

        if leakedHandle.raw != nil || leakedShell.raw != nil {
            let scheduled = exec.scheduleCleanup {
                if let h = leakedHandle.raw {
                    _ = adm_db_set_durability_lost_cb(h, nil, nil)
                    _ = adm_db_close(h)
                }
                if let s = leakedShell.raw {
                    _ = adm_shell_destroy(s)
                }
                hub.finishAll()
            }
            if !scheduled {
                // Injected executor was already shut down; synchronously clear callback, close handle,
                // and destroy shell before releasing `hub` so no native callback can UAF or leak FDs.
                if let h = leakedHandle.raw {
                    _ = adm_db_set_durability_lost_cb(h, nil, nil)
                    _ = adm_db_close(h)
                }
                if let s = leakedShell.raw {
                    _ = adm_shell_destroy(s)
                }
                hub.finishAll()
            }
        } else {
            hub.finishAll()
        }
        if shouldShutdown {
            exec.shutdown()
        }
    }

    private static func isForbiddenSharedContainerPath(_ path: String) -> Bool {
        path.contains("/GroupContainers/")
            || path.contains("/Group Containers/")
            || path.contains("/Shared/AppGroup/")
    }

    private func ensureShell() throws -> OpaquePointer {
        guard !isShutdown else { throw AlienDBError.poisoned }
        if let existing = shell {
            return existing
        }
        var createdShell: OpaquePointer?
        let status: Int32 = rootPath.withCString { cRoot in
            containerPath.withCString { cContainer in
                var cfg = AdmConfig(
                    root_dir: cRoot,
                    container_dir: cContainer,
                    process_budget_bytes: processBudgetBytes,
                    max_open_slots: maxOpenSlots,
                    reserved: 0
                )
                return adm_shell_create(&cfg, &createdShell)
            }
        }
        try AlienDBError.throwIfError(status)
        guard let validShell = createdShell else {
            throw AlienDBError.io
        }
        self.shell = validShell
        return validShell
    }

    private func ensureResponseBuffer() {
        if responseBuffer.count != Self.maxResponseBytes {
            responseBuffer = [UInt8](repeating: 0, count: Self.maxResponseBytes)
        }
    }

    /// Create a new database under the private container root with bounded ADMQ create request.
    public func create(
        name: String,
        durabilityMode: AlienDBDurabilityMode = .full,
        heapBudgetBytes: UInt64 = 32 * 1024 * 1024,
        createRequest: Data
    ) async throws -> Data {
        let s = try ensureShell()
        try validateDatabaseName(name)
        guard !createRequest.isEmpty && createRequest.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(createRequest.count)
        }

        ensureResponseBuffer()
        var respLen: Int = 0
        let status: Int32 = name.withCString { cName in
            createRequest.withUnsafeBytes { reqPtr in
                responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                    let reqBase = reqPtr.bindMemory(to: UInt8.self).baseAddress
                    return adm_db_create(
                        s,
                        cName,
                        durabilityMode.rawValue,
                        heapBudgetBytes,
                        reqBase,
                        createRequest.count,
                        dstPtr.baseAddress,
                        dstPtr.count,
                        &respLen
                    )
                }
            }
        }
        try AlienDBError.throwIfError(status)
        guard respLen <= Self.maxResponseBytes else {
            throw AlienDBError.responseTooLarge(respLen)
        }
        return Data(responseBuffer[0..<respLen])
    }

    /// Open an existing database and attach the durability-lost observation callback.
    public func open(name: String, requireWritable: Bool = true) async throws -> AlienDBOpenResult {
        let s = try ensureShell()
        guard handle == nil else { throw AlienDBError.locked }
        try validateDatabaseName(name)

        var newHandle: OpaquePointer?
        var outWritable: Int32 = 0
        var outDegraded: Int32 = 0
        let status: Int32 = name.withCString { cName in
            adm_db_open(s, cName, requireWritable ? 1 : 0, &newHandle, &outWritable, &outDegraded)
        }
        try AlienDBError.throwIfError(status)
        guard let opened = newHandle else {
            throw AlienDBError.io
        }
        self.handle = opened
        _ = durabilityHub.takeLastLoss()

        let rawHub = Unmanaged.passUnretained(durabilityHub).toOpaque()
        _ = adm_db_set_durability_lost_cb(opened, { ctx, fromLsn, toLsn in
            guard let ctx = ctx else { return }
            let target = Unmanaged<DurabilityHub>.fromOpaque(ctx).takeUnretainedValue()
            target.deliver(AlienDBDurabilityLossEvent(fromLsn: fromLsn, toLsn: toLsn))
        }, rawHub)

        return AlienDBOpenResult(
            writable: outWritable != 0,
            durabilityDegraded: outDegraded != 0
        )
    }

    /// Execute one framed ADMQ request on the open database handle and return the ADMR response.
    public func execRaw(_ request: Data) async throws -> Data {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        guard !request.isEmpty && request.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(request.count)
        }

        ensureResponseBuffer()
        var respLen: Int = 0
        let status: Int32 = request.withUnsafeBytes { reqPtr in
            responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                let reqBase = reqPtr.bindMemory(to: UInt8.self).baseAddress
                return adm_db_exec_raw(
                    h,
                    reqBase,
                    request.count,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &respLen
                )
            }
        }
        if status == Int32(ADM_ERR_DURABILITY_LOST) {
            let loss = durabilityHub.takeLastLoss()
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
        guard respLen <= Self.maxResponseBytes else {
            throw AlienDBError.responseTooLarge(respLen)
        }
        return Data(responseBuffer[0..<respLen])
    }

    /// Synchronous actor-isolated close helper (no suspension points; safe against actor reentrancy).
    private func closeSync() throws {
        guard let h = handle else {
            finishAllStreams()
            return
        }
        let status = adm_db_close(h)
        self.handle = nil
        let loss = durabilityHub.takeLastLoss()
        finishAllStreams()
        if status == Int32(ADM_ERR_DURABILITY_LOST) {
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
    }

    /// Run the clean close fence on the open database handle, keeping the durability-lost callback
    /// registered across adm_db_close so final-flush failures reach still-open observers before streams finish.
    public func close() async throws {
        try closeSync()
    }

    /// Destroy a database by name under lifecycle exclusion (S9).
    public func destroy(name: String) async throws {
        let s = try ensureShell()
        try validateDatabaseName(name)
        let status: Int32 = name.withCString { cName in
            adm_db_destroy(s, cName)
        }
        try AlienDBError.throwIfError(status)
    }

    /// Detect the platform durability class for the configured storage root.
    public func detectDurabilityClass() async throws -> AlienDBDurabilityClass {
        let s = try ensureShell()
        var cls: Int32 = 0
        let status = adm_shell_detect_class(s, &cls)
        try AlienDBError.throwIfError(status)
        return AlienDBDurabilityClass(rawCode: cls)
    }

    /// Query available free space bytes for the configured storage root.
    public func freeSpaceBytes() async throws -> UInt64 {
        let s = try ensureShell()
        var bytes: UInt64 = 0
        let status = adm_shell_free_space(s, &bytes)
        try AlienDBError.throwIfError(status)
        return bytes
    }

    /// Return the compiled engine profile level (0=local, 1=core, 2=search, 3=full; -1 on error).
    public func profileLevel() async -> Int32 {
        guard let s = try? ensureShell() else { return -1 }
        return adm_db_profile_level(s)
    }

    /// Observe durability-lost flush failures until the database handle closes.
    public func durabilityLossEvents() -> AsyncStream<AlienDBDurabilityLossEvent> {
        let id = UUID()
        let hub = durabilityHub
        return AsyncStream(bufferingPolicy: .bufferingNewest(16)) { continuation in
            if isShutdown {
                continuation.finish()
                return
            }
            hub.addObserver(id, continuation: continuation)
            continuation.onTermination = { _ in
                hub.removeObserver(id)
            }
        }
    }

    /// Observe coalesced live-query invalidation hints for a validated queryTag (zero result payloads).
    public func observeLiveHints(queryTag: String) -> AsyncStream<AlienDBLiveHint> {
        let id = UUID()
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            guard !isShutdown, (try? AlienDBBridgeEmitter.validateQueryTag(queryTag)) != nil else {
                continuation.finish()
                return
            }
            liveObservers[id] = (queryTag: queryTag, continuation: continuation)
            continuation.onTermination = { [weak self] _ in
                Task { [weak self] in
                    await self?.removeLiveObserver(id)
                }
            }
        }
    }

    /// Emit a validated touch.bridge.db.v1 hint to matching live-query observers and the bridge emitter.
    public func notifyLiveHint(storeId: String, queryTag: String, generation: UInt64) throws {
        guard !isShutdown else { throw AlienDBError.poisoned }
        try bridgeEmitter.emitHint(storeId: storeId, queryTag: queryTag, generation: generation)
        let key = "\(storeId)\u{0}\(queryTag)"
        let prev = liveGenerations[key] ?? 0
        guard generation >= prev else { return }
        if liveGenerations[key] == nil && liveGenerations.count >= Self.maxLiveGenerationEntries {
            if let oldest = liveGenerations.min(by: { $0.value < $1.value })?.key {
                liveGenerations.removeValue(forKey: oldest)
            }
        }
        liveGenerations[key] = generation
        let hint = AlienDBLiveHint(storeId: storeId, queryTag: queryTag, generation: generation)
        for (_, entry) in liveObservers where entry.queryTag == queryTag {
            entry.continuation.yield(hint)
        }
    }

    /// Close any open handle and destroy the native shell on the dedicated executor thread (zero suspension points).
    public func shutdown() async throws {
        guard !isShutdown else { return }
        isShutdown = true
        var closeErr: Error?
        do {
            try closeSync()
        } catch {
            closeErr = error
        }
        if let s = shell {
            let rc = adm_shell_destroy(s)
            if rc == Int32(ADM_OK) {
                shell = nil
            } else if closeErr == nil {
                closeErr = AlienDBError.fromStatus(rc)
            }
        }
        responseBuffer.removeAll(keepingCapacity: false)
        if let err = closeErr {
            throw err
        }
    }

    private func removeLiveObserver(_ id: UUID) {
        liveObservers.removeValue(forKey: id)
    }

    private func finishAllStreams() {
        durabilityHub.finishAll()
        for (_, entry) in liveObservers {
            entry.continuation.finish()
        }
        liveObservers.removeAll()
        liveGenerations.removeAll()
    }

    private func validateDatabaseName(_ name: String) throws {
        let utf8 = Array(name.utf8)
        guard !utf8.isEmpty && utf8.count <= Self.maxDatabaseNameBytes else {
            throw AlienDBError.badArg
        }
        for b in utf8 {
            let ok = (b >= 48 && b <= 57)
                || (b >= 65 && b <= 90)
                || (b >= 97 && b <= 122)
                || b == 45 || b == 95
            if !ok {
                throw AlienDBError.badArg
            }
        }
    }
}
