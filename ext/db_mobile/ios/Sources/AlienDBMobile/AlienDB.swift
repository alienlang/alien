import Foundation
import AlienDBMobileCore

/// Result metadata returned when opening a database handle.
public struct AlienDBOpenResult: Sendable, Equatable, Hashable {
    public let writable: Bool
    public let durabilityDegraded: Bool
    public let manifestGeneration: UInt64

    public init(writable: Bool, durabilityDegraded: Bool, manifestGeneration: UInt64 = 0) {
        self.writable = writable
        self.durabilityDegraded = durabilityDegraded
        self.manifestGeneration = manifestGeneration
    }
}

/// Opt-in ADME v1 sealing key configuration for Swift callers.
/// Note: Foundation `Data` is a value type whose caller-owned backing storage is not automatically
/// zeroed when dropped; callers holding long-lived key material should wipe their own buffers.
/// When passing keys across the C ABI, `AlienDB` copies key bytes into temporary stack/heap buffers
/// and zeroes those temporary copies via `adm_seal_wipe_bytes` immediately after each call.
public struct SealConfig: Sendable {
    public let dbId: Data
    public let dekAtRest: Data
    public let groupId: UInt64
    public let dekSync: Data?
    public let minGeneration: UInt64

    public init(
        dbId: Data,
        dekAtRest: Data,
        groupId: UInt64 = 0,
        dekSync: Data? = nil,
        minGeneration: UInt64 = 0
    ) {
        self.dbId = dbId
        self.dekAtRest = dekAtRest
        self.groupId = groupId
        self.dekSync = dekSync
        self.minGeneration = minGeneration
    }

    internal func withCKeyConfig<R>(_ body: (UnsafePointer<AdmSealKeyConfig>) throws -> R) throws -> R {
        guard dbId.count == Int(ADM_SEAL_DB_ID_BYTES),
              dekAtRest.count == Int(ADM_SEAL_KEY_BYTES) else {
            throw AlienDBError.wrongKey
        }
        let maxU60: UInt64 = (UInt64(1) << 60) - 1
        guard groupId <= maxU60, minGeneration <= maxU60 else {
            throw AlienDBError.badArg
        }
        if let sy = dekSync, (sy.count != Int(ADM_SEAL_KEY_BYTES) || groupId < 1) {
            throw AlienDBError.wrongKey
        }
        var didCopy = Array(dbId)
        var arCopy = Array(dekAtRest)
        var syCopy = dekSync.map { Array($0) } ?? []
        defer {
            didCopy.withUnsafeMutableBytes { adm_seal_wipe_bytes($0.baseAddress, $0.count) }
            arCopy.withUnsafeMutableBytes { adm_seal_wipe_bytes($0.baseAddress, $0.count) }
            if !syCopy.isEmpty {
                syCopy.withUnsafeMutableBytes { adm_seal_wipe_bytes($0.baseAddress, $0.count) }
            }
        }
        return try didCopy.withUnsafeBufferPointer { didPtr in
            try arCopy.withUnsafeBufferPointer { arPtr in
                try syCopy.withUnsafeBufferPointer { syPtr in
                    var cfg = AdmSealKeyConfig(
                        db_id: didPtr.baseAddress,
                        db_id_len: didPtr.count,
                        dek_atrest: arPtr.baseAddress,
                        dek_atrest_len: arPtr.count,
                        group_id: groupId,
                        dek_sync: syCopy.isEmpty ? nil : syPtr.baseAddress,
                        dek_sync_len: syCopy.count,
                        min_generation: minGeneration
                    )
                    return try body(&cfg)
                }
            }
        }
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
    /// Maximum items permitted in an ADMQ v1 list.
    public static let maxListItems = 65_536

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
            guard utf8.count <= AlienDB.maxRequestBytes else {
                throw AlienDBError.requestTooLarge(utf8.count)
            }
            out.append(5)
            appendLE32(&out, UInt32(utf8.count))
            out.append(contentsOf: utf8)
        case let .bytes(raw):
            guard raw.count <= AlienDB.maxRequestBytes else {
                throw AlienDBError.requestTooLarge(raw.count)
            }
            out.append(6)
            appendLE32(&out, UInt32(raw.count))
            out.append(raw)
        case let .list(items):
            guard items.count <= maxListItems else {
                throw AlienDBError.badArg
            }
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

    /// Maximum inline vector snapshot export payload returned by `saveVectorIndex` (4,194,274 B;
    /// ADM_ADMR_MAX_BYTES = 4,194,304 minus 30 B ADMR framing + single-bytes list overhead).
    public static let maxInlineVectorExportBytes = maxResponseBytes - 30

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

    private struct TakenHandles: @unchecked Sendable {
        let handle: OpaquePointer?
        let shell: OpaquePointer?
    }

    /// Thread-safe leaf-lock holder owning native shell and DB handle pointers so nonisolated
    /// `requestCheckpointCancel()`, `close()`, `shutdown()`, and Swift 6 `deinit` can safely
    /// inspect or atomically take handles without touching actor-isolated properties.
    private final class HandleBox: @unchecked Sendable {
        private let lock = NSLock()
        private var currentShell: OpaquePointer?
        private var currentHandle: OpaquePointer?

        func getShell() -> OpaquePointer? {
            lock.lock()
            let s = currentShell
            lock.unlock()
            return s
        }

        func setShell(_ s: OpaquePointer?) {
            lock.lock()
            currentShell = s
            lock.unlock()
        }

        func getHandle() -> OpaquePointer? {
            lock.lock()
            let h = currentHandle
            lock.unlock()
            return h
        }

        func setHandle(_ h: OpaquePointer?) {
            lock.lock()
            currentHandle = h
            lock.unlock()
        }

        func takeHandle() -> OpaquePointer? {
            lock.lock()
            let h = currentHandle
            currentHandle = nil
            lock.unlock()
            return h
        }

        func takeAllForCleanup() -> TakenHandles {
            lock.lock()
            let taken = TakenHandles(handle: currentHandle, shell: currentShell)
            currentHandle = nil
            currentShell = nil
            lock.unlock()
            return taken
        }

        func requestCancel() {
            lock.lock()
            if let h = currentHandle {
                adm_db_request_ckpt_cancel(h)
            }
            lock.unlock()
        }
    }

    private let executor: AlienDBSerialExecutor
    private let ownsExecutor: Bool
    private let rootPath: String
    private let containerPath: String
    private let processBudgetBytes: UInt64
    private let maxOpenSlots: UInt32
    private var isShutdown = false
    private let handleBox = HandleBox()
    private var shell: OpaquePointer? {
        get { handleBox.getShell() }
        set { handleBox.setShell(newValue) }
    }
    private var handle: OpaquePointer? {
        get { handleBox.getHandle() }
        set { handleBox.setHandle(newValue) }
    }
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

    deinit {
        let taken = handleBox.takeAllForCleanup()
        let hub = durabilityHub
        let exec = executor
        let shouldShutdown = ownsExecutor

        if taken.handle != nil || taken.shell != nil {
            let scheduled = exec.scheduleCleanup {
                if let h = taken.handle {
                    _ = adm_db_set_durability_lost_cb(h, nil, nil)
                    _ = adm_db_close(h)
                }
                if let s = taken.shell {
                    _ = adm_shell_destroy(s)
                }
                hub.finishAll()
            }
            if !scheduled {
                // Injected executor was already shut down; synchronously clear callback, close handle,
                // and destroy shell before releasing `hub` so no native callback can UAF or leak FDs.
                if let h = taken.handle {
                    _ = adm_db_set_durability_lost_cb(h, nil, nil)
                    _ = adm_db_close(h)
                }
                if let s = taken.shell {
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

    /// Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only).
    public func setMmapEnabled(_ enabled: Bool) async throws {
        let s = try ensureShell()
        let status = adm_shell_set_mmap_enabled(s, enabled)
        try AlienDBError.throwIfError(status)
    }

    /// Return whether POSIX mmap is currently enabled on this shell (false if not yet initialized or shut down).
    public var mmapEnabled: Bool {
        guard !isShutdown, let s = shell else { return false }
        return adm_shell_mmap_enabled(s)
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

        var outGen: UInt64 = 0
        _ = adm_db_manifest_generation(opened, &outGen)

        return AlienDBOpenResult(
            writable: outWritable != 0,
            durabilityDegraded: outDegraded != 0,
            manifestGeneration: outGen
        )
    }

    /// Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
    /// via the versioned `adm_db_open_with_opts2` ABI. A corrupt open after downgrade must never trigger recreation.
    public func open(name: String, options: AlienDBOpenOptions) async throws -> AlienDBOpenResult {
        let s = try ensureShell()
        guard handle == nil else { throw AlienDBError.locked }
        try validateDatabaseName(name)

        let openDefsBytes = try AlienDBSearchDef.encodeOpenDefs(options.searchDefs)
        var newHandle: OpaquePointer?
        var outWritable: Int32 = 0
        var outDegraded: Int32 = 0
        let status: Int32 = name.withCString { cName in
            if openDefsBytes.isEmpty {
                var cOpts = AdmOpenOptsV2(
                    struct_size: UInt32(MemoryLayout<AdmOpenOptsV2>.size),
                    abi_version: UInt32(ADM_OPEN_OPTS_V2_VERSION),
                    require_writable: options.requireWritable ? 1 : 0,
                    mmap_override: options.mmapOverride.rawValue,
                    open_defs_mv: nil,
                    open_defs_mv_len: 0,
                    open_verify: options.openVerify.rawValue,
                    seg_format_override: options.segFormat.rawValue
                )
                return adm_db_open_with_opts2(s, cName, &cOpts, &newHandle, &outWritable, &outDegraded)
            }
            return openDefsBytes.withUnsafeBytes { defsPtr in
                let base = defsPtr.bindMemory(to: UInt8.self).baseAddress
                var cOpts = AdmOpenOptsV2(
                    struct_size: UInt32(MemoryLayout<AdmOpenOptsV2>.size),
                    abi_version: UInt32(ADM_OPEN_OPTS_V2_VERSION),
                    require_writable: options.requireWritable ? 1 : 0,
                    mmap_override: options.mmapOverride.rawValue,
                    open_defs_mv: base,
                    open_defs_mv_len: openDefsBytes.count,
                    open_verify: options.openVerify.rawValue,
                    seg_format_override: options.segFormat.rawValue
                )
                return adm_db_open_with_opts2(s, cName, &cOpts, &newHandle, &outWritable, &outDegraded)
            }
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

        var outGen: UInt64 = 0
        _ = adm_db_manifest_generation(opened, &outGen)

        return AlienDBOpenResult(
            writable: outWritable != 0,
            durabilityDegraded: outDegraded != 0,
            manifestGeneration: outGen
        )
    }

    /// Atomically change the runtime ADMS checkpoint segment format (`.v1` or `.v2`) on the open handle
    /// via `adm_db_set_seg_format`. Rejects `.defaultFormat` with `AlienDBError.badArg`.
    public func setSegFormat(_ segFormat: AlienDBSegFormat) async throws {
        guard segFormat == .v1 || segFormat == .v2 else {
            throw AlienDBError.badArg
        }
        guard let h = handle else {
            throw AlienDBError.notOpen
        }
        let status = adm_db_set_seg_format(h, segFormat.rawValue)
        try AlienDBError.throwIfError(status)
    }

    /// Create a new ADME v1 sealed database under the private container root.
    public func createSealed(
        name: String,
        seal: SealConfig,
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
        let status: Int32 = try seal.withCKeyConfig { cSeal in
            name.withCString { cName in
                createRequest.withUnsafeBytes { reqPtr in
                    responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                        let reqBase = reqPtr.bindMemory(to: UInt8.self).baseAddress
                        return adm_db_create_sealed(
                            s,
                            cName,
                            durabilityMode.rawValue,
                            heapBudgetBytes,
                            cSeal,
                            reqBase,
                            createRequest.count,
                            dstPtr.baseAddress,
                            dstPtr.count,
                            &respLen
                        )
                    }
                }
            }
        }
        try AlienDBError.throwIfError(status)
        guard respLen <= Self.maxResponseBytes else {
            throw AlienDBError.responseTooLarge(respLen)
        }
        return Data(responseBuffer[0..<respLen])
    }

    /// Open an existing ADME v1 sealed database and attach the durability-lost observation callback.
    public func openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Bool = true
    ) async throws -> AlienDBOpenResult {
        let s = try ensureShell()
        guard handle == nil else { throw AlienDBError.locked }
        try validateDatabaseName(name)

        var newHandle: OpaquePointer?
        var outWritable: Int32 = 0
        var outDegraded: Int32 = 0
        let status: Int32 = try seal.withCKeyConfig { cSeal in
            name.withCString { cName in
                adm_db_open_sealed(
                    s,
                    cName,
                    requireWritable ? 1 : 0,
                    cSeal,
                    &newHandle,
                    &outWritable,
                    &outDegraded
                )
            }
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

        var outGen: UInt64 = 0
        _ = adm_db_manifest_generation(opened, &outGen)

        return AlienDBOpenResult(
            writable: outWritable != 0,
            durabilityDegraded: outDegraded != 0,
            manifestGeneration: outGen
        )
    }

    /// Return the authenticated manifest generation of the currently open database handle.
    public func manifestGeneration() async throws -> UInt64 {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        var outGen: UInt64 = 0
        let status = adm_db_manifest_generation(h, &outGen)
        try AlienDBError.throwIfError(status)
        return outGen
    }

    /// Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp).
    public func syncSeal(direction: Int32, rawAdmc: Data) async throws -> Data {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        guard !rawAdmc.isEmpty && rawAdmc.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(rawAdmc.count)
        }
        ensureResponseBuffer()
        var outLen: Int = 0
        let status: Int32 = rawAdmc.withUnsafeBytes { inPtr in
            responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                let inBase = inPtr.bindMemory(to: UInt8.self).baseAddress
                return adm_db_sync_seal(
                    h,
                    direction,
                    inBase,
                    rawAdmc.count,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &outLen
                )
            }
        }
        try AlienDBError.throwIfError(status)
        return Data(responseBuffer[0..<outLen])
    }

    /// Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp).
    public func syncOpen(expectedDirection: Int32, sealedEnvelope: Data) async throws -> Data {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        guard !sealedEnvelope.isEmpty && sealedEnvelope.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(sealedEnvelope.count)
        }
        ensureResponseBuffer()
        var outLen: Int = 0
        let status: Int32 = sealedEnvelope.withUnsafeBytes { inPtr in
            responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                let inBase = inPtr.bindMemory(to: UInt8.self).baseAddress
                return adm_db_sync_open(
                    h,
                    expectedDirection,
                    inBase,
                    sealedEnvelope.count,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &outLen
                )
            }
        }
        try AlienDBError.throwIfError(status)
        return Data(responseBuffer[0..<outLen])
    }

    /// Initiate one ADME v1 sealed sync pass (returns sealed SyncReq envelope, kind, and clock-skew flag).
    public func syncPassSealed(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> (outEnvelope: Data, kind: Int32, clockSkew: Bool) {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        _ = try AlienDBIntegerLimits.validate(passId)
        _ = try AlienDBIntegerLimits.validate(budgetRoundTrips)

        ensureResponseBuffer()
        var outLen: Int = 0
        var outKind: Int32 = 0
        var outSkew: Int32 = 0
        let status: Int32 = peerId.withCString { cPeer in
            responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                return adm_db_sync_pass_sealed(
                    h,
                    cPeer,
                    passId,
                    budgetRoundTrips,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &outLen,
                    &outKind,
                    &outSkew
                )
            }
        }
        try AlienDBError.throwIfError(status)
        return (Data(responseBuffer[0..<outLen]), outKind, outSkew != 0)
    }

    /// Execute one ADME v1 sealed sync step: open incoming ADMC envelope, run durable OP-SYNC-STEP,
    /// and seal the outgoing ADMC envelope with direction separation inferred from `role` (0 = responder, 1 = initiator).
    public func syncStepSealed(
        role: Int32,
        peerId: String,
        inSealedEnvelope: Data,
        physicalTimeMs: Int64 = 0,
        maxRespRows: Int64 = 256
    ) async throws -> (outEnvelope: Data, kindOrChanged: Int32, clockSkew: Bool) {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        guard role == 0 || role == 1 else { throw AlienDBError.badArg }
        _ = try AlienDBIntegerLimits.validate(physicalTimeMs)
        _ = try AlienDBIntegerLimits.validate(maxRespRows)
        guard !inSealedEnvelope.isEmpty && inSealedEnvelope.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(inSealedEnvelope.count)
        }

        ensureResponseBuffer()
        var outLen: Int = 0
        var outKindOrChanged: Int32 = 0
        var outSkew: Int32 = 0
        let status: Int32 = peerId.withCString { cPeer in
            inSealedEnvelope.withUnsafeBytes { inPtr in
                responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
                    let inBase = inPtr.bindMemory(to: UInt8.self).baseAddress
                    return adm_db_sync_step_sealed(
                        h,
                        role,
                        cPeer,
                        inBase,
                        inSealedEnvelope.count,
                        physicalTimeMs,
                        maxRespRows,
                        dstPtr.baseAddress,
                        dstPtr.count,
                        &outLen,
                        &outKindOrChanged,
                        &outSkew
                    )
                }
            }
        }
        try AlienDBError.throwIfError(status)
        return (Data(responseBuffer[0..<outLen]), outKindOrChanged, outSkew != 0)
    }

    /// Execute one framed ADMQ request on the open database handle and return the ADMR response.
    /// Rejects raw storage-pump / storage-report opcodes (16, 48..51, 64..69); use write/sync/maintainCheckpoint.
    public func execRaw(_ request: Data) async throws -> Data {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        guard !request.isEmpty && request.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(request.count)
        }
        if request.count >= 16 {
            let op: UInt32 =
                UInt32(request[12])
                | (UInt32(request[13]) << 8)
                | (UInt32(request[14]) << 16)
                | (UInt32(request[15]) << 24)
            if op == 16 || (op >= 48 && op <= 51) || (op >= 64 && op <= 69) {
                throw AlienDBError.badArg
            }
            if op == 70 && request.count >= 30
                && request[0] == 0x41 && request[1] == 0x44 && request[2] == 0x4D && request[3] == 0x51
                && request[16] == 7
                && (UInt32(request[17]) | (UInt32(request[18]) << 8)
                    | (UInt32(request[19]) << 16) | (UInt32(request[20]) << 24)) >= 1
                && request[21] == 3
            {
                let act: UInt64 =
                    UInt64(request[22])
                    | (UInt64(request[23]) << 8)
                    | (UInt64(request[24]) << 16)
                    | (UInt64(request[25]) << 24)
                    | (UInt64(request[26]) << 32)
                    | (UInt64(request[27]) << 40)
                    | (UInt64(request[28]) << 48)
                    | (UInt64(request[29]) << 56)
                if act == 1 || act == 2 {
                    throw AlienDBError.badArg
                }
            }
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

    private func handleNativeStatus(_ status: Int32, respLen: Int) throws -> Data {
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

    private func sampleFreeBytesInt64() -> Int64 {
        guard let s = shell else { return 0 }
        var bytes: UInt64 = 0
        guard adm_shell_free_space(s, &bytes) == Int32(ADM_OK) else { return 0 }
        let u60Max = UInt64(AlienDBIntegerLimits.maxSigned61)
        return Int64(min(bytes, u60Max))
    }

    private func writeRaw(_ request: Data, explicitFlush: Bool) throws -> Data {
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
                return adm_db_write_raw(
                    h,
                    reqBase,
                    request.count,
                    explicitFlush ? 1 : 0,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &respLen
                )
            }
        }
        return try handleNativeStatus(status, respLen: respLen)
    }

    private func syncStepDurableRaw(_ request: Data) throws -> Data {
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
                return adm_db_sync_step_durable(
                    h,
                    reqBase,
                    request.count,
                    dstPtr.baseAddress,
                    dstPtr.count,
                    &respLen
                )
            }
        }
        return try handleNativeStatus(status, respLen: respLen)
    }

    /// Allocate a non-zero 60-bit random primary key via OP-NEW-ID.
    public func newId() async throws -> Int64 {
        var rnd = [UInt8](repeating: 0, count: 8)
        let rc = rnd.withUnsafeMutableBytes { ptr in
            adm_shell_random_bytes(ptr.baseAddress, 8)
        }
        try AlienDBError.throwIfError(rc)
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.newId.rawValue,
            body: .list([.bytes(Data(rnd))])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 1, let pk = items[0].asInt else {
            throw AlienDBError.badRecord
        }
        return pk
    }

    /// Execute one durable write batch via adm_db_write_raw (append + OP-PERSISTED + optional flush + OP-FLUSHED).
    public func write(
        ops: [AlienDBWriteOp],
        physicalTimeMs: Int64 = 0,
        flush: Bool = false
    ) async throws -> AlienDBWriteResult {
        guard !ops.isEmpty else { throw AlienDBError.badArg }
        let freeBytes = sampleFreeBytesInt64()
        let opsVal = AlienDBValue.list(ops.map { $0.toValue() })
        let reqBody: AlienDBValue = physicalTimeMs > 0
            ? .list([opsVal, .int(freeBytes), .int(physicalTimeMs)])
            : .list([opsVal, .int(freeBytes)])
        let req = try AlienDBCodec.encodeRequest(opCode: AlienDBOpcode.write.rawValue, body: reqBody)
        let raw = try writeRaw(req, explicitFlush: flush)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 3,
              let pubLsn = items[0].asInt,
              let durFrontier = items[1].asInt else {
            throw AlienDBError.badRecord
        }
        let dirtyIds = try AlienDBCodec.decodeIntList(items[2])
        return AlienDBWriteResult(
            publishedLsn: pubLsn,
            durableFrontier: durFrontier,
            dirtySubscriptionIds: dirtyIds
        )
    }

    /// Flush any pending appended frames in the active log (zero syscalls in none mode).
    public func flush() async throws -> UInt64 {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        var flushedLsn: UInt64 = 0
        let status = adm_db_flush(h, &flushedLsn)
        if status == Int32(ADM_ERR_DURABILITY_LOST) {
            let loss = durabilityHub.takeLastLoss()
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
        return flushedLsn
    }

    /// Point-read a single row by (tableId, pk) via OP-GET.
    public func get(tableId: Int64, pk: Int64) async throws -> AlienDBRow? {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.get.rawValue,
            body: .list([.int(tableId), .int(pk)])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 2,
              let found = items[0].asBool else {
            throw AlienDBError.badRecord
        }
        if !found || items[1] == .null {
            return nil
        }
        return try AlienDBCodec.decodeRow(items[1])
    }

    /// Execute an AQL query spec list via OP-QUERY.
    public func query(spec: [AlienDBValue]) async throws -> AlienDBQueryResult {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.query.rawValue,
            body: .list(spec)
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count >= 5,
              let hid = items[0].asInt,
              let lsn = items[1].asInt else {
            throw AlienDBError.badRecord
        }
        if items.count == 7 {
            guard let rowVals = items[2].asList,
                  let hasMore = items[3].asBool,
                  let nextPk = items[4].asInt,
                  let work = items[5].asInt,
                  let heap = items[6].asInt else {
                throw AlienDBError.badRecord
            }
            let rows = try rowVals.map { try AlienDBCodec.decodeRow($0) }
            return AlienDBQueryResult(
                handleId: hid,
                lsn: lsn,
                rows: rows,
                hasMore: hasMore,
                nextPk: nextPk,
                workCharged: work,
                heapCharged: heap,
                rawBody: items
            )
        }
        let work = items[3].asInt ?? 0
        let heap = items[4].asInt ?? 0
        return AlienDBQueryResult(
            handleId: hid,
            lsn: lsn,
            rows: [],
            hasMore: false,
            nextPk: 0,
            workCharged: work,
            heapCharged: heap,
            rawBody: items
        )
    }

    /// Run instant BM25 search via OP-SEARCH (search/full profiles).
    public func search(
        tableId: Int64,
        query: String,
        k: Int64,
        allPrefix: Bool = false,
        unrankedOnly: Bool = false
    ) async throws -> AlienDBSearchResult {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.search.rawValue,
            body: .list([.int(tableId), .string(query), .int(k), .bool(allPrefix), .bool(unrankedOnly)])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 5,
              let hid = items[0].asInt,
              let lsn = items[1].asInt,
              let cacheHit = items[3].asBool,
              let indexGen = items[4].asInt else {
            throw AlienDBError.badRecord
        }
        if unrankedOnly {
            let pks = try AlienDBCodec.decodeIntList(items[2])
            return AlienDBSearchResult(
                handleId: hid,
                lsn: lsn,
                hits: [],
                pks: pks,
                cacheHit: cacheHit,
                indexGen: indexGen
            )
        }
        guard let hitVals = items[2].asList else {
            throw AlienDBError.badRecord
        }
        var hits: [AlienDBSearchHit] = []
        hits.reserveCapacity(hitVals.count)
        for hv in hitVals {
            guard let pair = hv.asList, pair.count == 2,
                  let pk = pair[0].asInt,
                  let score = pair[1].asReal else {
                throw AlienDBError.badRecord
            }
            hits.append(AlienDBSearchHit(pk: pk, score: score))
        }
        return AlienDBSearchResult(
            handleId: hid,
            lsn: lsn,
            hits: hits,
            pks: [],
            cacheHit: cacheHit,
            indexGen: indexGen
        )
    }

    /// Run vector or hybrid RRF search via OP-VECTOR-SEARCH (full profile).
    public func vectorSearch(
        structId: Int64,
        vector: [Double],
        k: Int64,
        efSearch: Int64 = 64,
        exact: Bool = false,
        allowedPks: [Int64]? = nil,
        bm25Pks: [Int64]? = nil,
        rrfK: Double = 60.0
    ) async throws -> [AlienDBVectorHit] {
        let vecVal = AlienDBValue.list(vector.map { .real($0) })
        let allowedVal: AlienDBValue = allowedPks.map { .list($0.map { .int($0) }) } ?? .null
        let bm25Val: AlienDBValue = bm25Pks.map { .list($0.map { .int($0) }) } ?? .null
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.vectorSearch.rawValue,
            body: .list([
                .int(structId),
                vecVal,
                .int(k),
                .int(efSearch),
                .bool(exact),
                allowedVal,
                bm25Val,
                .real(rrfK),
            ])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let outer = body.asList, outer.count == 1,
              let hitVals = outer[0].asList else {
            throw AlienDBError.badRecord
        }
        var hits: [AlienDBVectorHit] = []
        hits.reserveCapacity(hitVals.count)
        for hv in hitVals {
            guard let pair = hv.asList, pair.count == 2,
                  let pk = pair[0].asInt,
                  let score = pair[1].asReal else {
                throw AlienDBError.badRecord
            }
            hits.append(AlienDBVectorHit(pk: pk, score: score))
        }
        return hits
    }

    /// Request cooperative cancellation of an in-flight or upcoming maintainCheckpoint() from any thread.
    public nonisolated func requestCheckpointCancel() {
        handleBox.requestCancel()
    }

    /// Return the number of live POSIX-mmap-backed segments currently attached to this open handle.
    public var mappedSegmentCount: UInt32 {
        get throws {
            guard !isShutdown else { throw AlienDBError.poisoned }
            guard let h = handle else { throw AlienDBError.notOpen }
            return adm_db_mapped_segment_count(h)
        }
    }

    /// Encode a registered HNSW vector sidecar into an ADMH v1 / ADMV snapshot (OP-MAINTAIN action 25).
    /// Inline ADMR export is bounded at `maxInlineVectorExportBytes` (4,194,274 bytes, matching ADM_ADMR_MAX_BYTES = 4,194,304).
    public func saveVectorIndex(structId: Int64) async throws -> Data {
        _ = try AlienDBIntegerLimits.validate(structId)
        guard structId >= 1 else { throw AlienDBError.badArg }
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.maintain.rawValue,
            body: .list([.int(25), .int(structId)])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 1, let snap = items[0].asBytes else {
            throw AlienDBError.badRecord
        }
        return snap
    }

    /// Reopen and register an ADMH v1 / ADMV vector snapshot on a quiescent writable handle (OP-MAINTAIN action 26).
    /// When `tableId` is omitted (`nil`), encodes the 4-element ADMQ form `[26, structId, maxBytes, bytes]` so the engine
    /// derives ownership from the ADMH header; when supplied, encodes `[26, structId, maxBytes, bytes, tableId]`.
    @discardableResult
    public func loadVectorIndex(
        structId: Int64,
        bytes: Data,
        tableId: Int64? = nil,
        maxBytes: Int64 = 16 * 1024 * 1024
    ) async throws -> AlienDBVectorLoadResult {
        _ = try AlienDBIntegerLimits.validate(structId)
        _ = try AlienDBIntegerLimits.validate(maxBytes)
        if let tid = tableId {
            _ = try AlienDBIntegerLimits.validate(tid)
            guard tid >= 1 else { throw AlienDBError.badArg }
        }
        guard structId >= 1, maxBytes >= 1, !bytes.isEmpty else {
            throw AlienDBError.badArg
        }
        guard bytes.count <= Self.maxRequestBytes - 128 else {
            throw AlienDBError.requestTooLarge(bytes.count)
        }
        var args: [AlienDBValue] = [.int(26), .int(structId), .int(maxBytes), .bytes(bytes)]
        if let tid = tableId {
            args.append(.int(tid))
        }
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.maintain.rawValue,
            body: .list(args)
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 2,
              let liveCount = items[0].asInt,
              let shardCount = items[1].asInt else {
            throw AlienDBError.badRecord
        }
        return AlienDBVectorLoadResult(liveCount: liveCount, shardCount: shardCount)
    }

    /// Run a complete durable checkpoint via adm_db_maintain_checkpoint.
    public func maintainCheckpoint() async throws -> AlienDBCheckpointResult {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        ensureResponseBuffer()
        var respLen: Int = 0
        let status: Int32 = responseBuffer.withUnsafeMutableBufferPointer { dstPtr in
            adm_db_maintain_checkpoint(h, dstPtr.baseAddress, dstPtr.count, &respLen)
        }
        let raw = try handleNativeStatus(status, respLen: respLen)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let outer = body.asList, outer.count == 1 else {
            throw AlienDBError.badRecord
        }
        let obs = try AlienDBCodec.decodeStringList(outer[0])
        return AlienDBCheckpointResult(obsoleteFiles: obs)
    }

    /// Query engine and handle counters via OP-STATS.
    public func stats() async throws -> AlienDBStats {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.stats.rawValue,
            body: .null
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList else { throw AlienDBError.badRecord }
        if items.count == 2, let s1 = items[0].asList, let s2 = items[1].asList,
           s1.count == 8, s2.count == 6,
           let phase = s1[0].asInt, let profile = s1[1].asInt,
           let durMode = s1[2].asInt, let durClass = s1[3].asInt,
           let readOnly = s1[4].asBool, let poisoned = s1[5].asBool,
           let pubLsn = s1[6].asInt, let durFrontier = s1[7].asInt,
           let cutLsn = s2[0].asInt, let nextLsn = s2[1].asInt,
           let manifestGen = s2[2].asInt, let activeLogSeq = s2[3].asInt,
           let liveBytes = s2[4].asInt, let dirtySubs = s2[5].asInt {
            return AlienDBStats(
                phase: phase,
                profile: profile,
                durMode: durMode,
                durClass: durClass,
                readOnly: readOnly,
                poisoned: poisoned,
                publishedLsn: pubLsn,
                durableFrontier: durFrontier,
                cutLsn: cutLsn,
                nextLsn: nextLsn,
                manifestGen: manifestGen,
                activeLogSeq: activeLogSeq,
                liveBytes: liveBytes,
                dirtySubscriptions: dirtySubs
            )
        }
        guard items.count >= 6,
              let phase = items[0].asInt, let profile = items[1].asInt,
              let durMode = items[2].asInt, let durClass = items[3].asInt,
              let readOnly = items[4].asBool, let poisoned = items[5].asBool else {
            throw AlienDBError.badRecord
        }
        return AlienDBStats(
            phase: phase,
            profile: profile,
            durMode: durMode,
            durClass: durClass,
            readOnly: readOnly,
            poisoned: poisoned,
            publishedLsn: 0,
            durableFrontier: 0,
            cutLsn: 0,
            nextLsn: 0,
            manifestGen: 0,
            activeLogSeq: 0,
            liveBytes: 0,
            dirtySubscriptions: 0
        )
    }

    /// Poll dirty live subscriptions and handle status flags via OP-POLL.
    public func poll() async throws -> AlienDBPollResult {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.poll.rawValue,
            body: .null
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 4,
              let poisoned = items[1].asBool,
              let readOnly = items[2].asBool,
              let fence = items[3].asBool else {
            throw AlienDBError.badRecord
        }
        let dirtyIds = try AlienDBCodec.decodeIntList(items[0])
        return AlienDBPollResult(
            dirtyIds: dirtyIds,
            poisoned: poisoned,
            readOnly: readOnly,
            rebuildFencePending: fence
        )
    }

    /// Create and durably bind a new CRDT sync group via OP-SYNC-CREATE-GROUP.
    public func syncCreateGroup(groupId: Int64, freeBytes: Int64? = nil) async throws -> AlienDBSyncBindResult {
        let fb = freeBytes ?? sampleFreeBytesInt64()
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.syncCreateGroup.rawValue,
            body: .list([.int(groupId), .int(fb)])
        )
        let raw = try syncStepDurableRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 4,
              let gid = items[0].asInt,
              let lsn = items[1].asInt,
              let fbp = items[3].asBool else {
            throw AlienDBError.badRecord
        }
        return AlienDBSyncBindResult(groupId: gid, lsn: lsn, flushBeforePublish: fbp)
    }

    /// Join and durably bind an existing CRDT sync group via OP-SYNC-JOIN.
    public func syncJoin(groupId: Int64, freeBytes: Int64? = nil) async throws -> AlienDBSyncBindResult {
        let fb = freeBytes ?? sampleFreeBytesInt64()
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.syncJoin.rawValue,
            body: .list([.int(groupId), .int(fb)])
        )
        let raw = try syncStepDurableRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 4,
              let gid = items[0].asInt,
              let lsn = items[1].asInt,
              let fbp = items[3].asBool else {
            throw AlienDBError.badRecord
        }
        return AlienDBSyncBindResult(groupId: gid, lsn: lsn, flushBeforePublish: fbp)
    }

    /// Start or resume a CRDT requester sync pass via OP-SYNC-PASS.
    public func syncPass(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> AlienDBSyncPassStep {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.syncPass.rawValue,
            body: .list([.string(peerId), .int(passId), .int(budgetRoundTrips)])
        )
        let raw = try syncStepDurableRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 6,
              let kind = items[0].asInt,
              let skew = items[2].asBool,
              let stageLsn = items[3].asInt else {
            throw AlienDBError.badRecord
        }
        return AlienDBSyncPassStep(kind: kind, wire: items[1].asBytes, clockSkew: skew, stageLsn: stageLsn)
    }

    /// Execute one durable CRDT sync step via OP-SYNC-STEP (role 0=responder, 1=requester).
    public func syncStep(
        role: Int64,
        peerId: String,
        wire: Data,
        physicalTimeMs: Int64,
        maxRespRows: Int64 = 256,
        freeBytes: Int64? = nil
    ) async throws -> [AlienDBValue] {
        let fb = freeBytes ?? sampleFreeBytesInt64()
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.syncStep.rawValue,
            body: .list([.int(role), .string(peerId), .bytes(wire), .int(physicalTimeMs), .int(maxRespRows), .int(fb)])
        )
        let raw = try syncStepDurableRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 6 else {
            throw AlienDBError.badRecord
        }
        return items
    }

    /// Execute responder-role CRDT sync step (role=0) with durable merge persistence.
    public func syncStepRespond(
        peerId: String,
        wire: Data,
        physicalTimeMs: Int64,
        maxRespRows: Int64 = 256,
        freeBytes: Int64? = nil
    ) async throws -> AlienDBSyncRespondResult {
        let items = try await syncStep(
            role: 0,
            peerId: peerId,
            wire: wire,
            physicalTimeMs: physicalTimeMs,
            maxRespRows: maxRespRows,
            freeBytes: freeBytes
        )
        guard let changed = items[1].asBool,
              let skew = items[2].asBool,
              let stageLsn = items[3].asInt else {
            throw AlienDBError.badRecord
        }
        return AlienDBSyncRespondResult(
            responseWire: items[0].asBytes,
            changed: changed,
            clockSkew: skew,
            stageLsn: stageLsn
        )
    }

    /// Execute requester-role CRDT sync step (role=1) with durable merge persistence.
    public func syncStepRequest(
        peerId: String,
        wire: Data,
        physicalTimeMs: Int64,
        maxRespRows: Int64 = 256,
        freeBytes: Int64? = nil
    ) async throws -> AlienDBSyncPassStep {
        let items = try await syncStep(
            role: 1,
            peerId: peerId,
            wire: wire,
            physicalTimeMs: physicalTimeMs,
            maxRespRows: maxRespRows,
            freeBytes: freeBytes
        )
        guard let kind = items[0].asInt,
              let skew = items[2].asBool,
              let stageLsn = items[3].asInt else {
            throw AlienDBError.badRecord
        }
        return AlienDBSyncPassStep(kind: kind, wire: items[1].asBytes, clockSkew: skew, stageLsn: stageLsn)
    }

    /// Abort an in-progress CRDT sync pass with peerId via OP-SYNC-ABORT; returns remaining active passes.
    public func syncAbort(peerId: String) async throws -> Int64 {
        let req = try AlienDBCodec.encodeRequest(
            opCode: AlienDBOpcode.syncAbort.rawValue,
            body: .list([.string(peerId)])
        )
        let raw = try await execRaw(req)
        let body = try AlienDBCodec.decodeOkBody(raw)
        guard let items = body.asList, items.count == 1, let rem = items[0].asInt else {
            throw AlienDBError.badRecord
        }
        return rem
    }

    /// Synchronous actor-isolated close helper (no suspension points; safe against actor reentrancy).
    private func closeSync() throws {
        guard let h = handleBox.takeHandle() else {
            finishAllStreams()
            return
        }
        let status = adm_db_close(h)
        let loss = durabilityHub.takeLastLoss()
        finishAllStreams()
        if status == Int32(ADM_ERR_DURABILITY_LOST) {
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
    }

    /// Run the clean close fence on the open database handle, cancelling any in-flight checkpoint
    /// before queueing teardown and keeping the durability-lost callback registered across adm_db_close.
    public nonisolated func close() async throws {
        handleBox.requestCancel()
        try await closeIsolated()
    }

    private func closeIsolated() throws {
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

    /// Close any open handle and destroy the native shell on the dedicated executor thread (zero suspension
    /// points inside actor isolation), cancelling any in-flight checkpoint before queueing teardown.
    public nonisolated func shutdown() async throws {
        handleBox.requestCancel()
        try await shutdownIsolated()
    }

    private func shutdownIsolated() throws {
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
