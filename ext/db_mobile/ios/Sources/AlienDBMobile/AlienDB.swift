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
    public static let maxDepth = AlienDBCodec.maxDepth
    /// Maximum items permitted in an ADMQ v1 list.
    public static let maxListItems = AlienDBCodec.maxListItems

    /// Encode an ADMQ v1 request envelope (magic, version, length, opcode, body, CRC32C).
    public static func encodeRequest(opCode: UInt32, body: ADMQValue) throws -> Data {
        try AlienDBCodec.encodeLegacyRequest(opCode: opCode, body: body)
    }
}

/// Thread-confined Swift actor owning an AlienDB Mobile native shell and database handle.
/// All native operations execute on a dedicated single-pthread SerialExecutor so OS-thread handles never hop.
public actor AlienDB {
    /// Maximum inline vector snapshot export payload returned by `saveVectorIndex` (4,194,274 B;
    /// ADM_ADMR_MAX_BYTES = 4,194,304 minus 30 B ADMR framing + single-bytes list overhead).
    public static let maxInlineVectorExportBytes = maxResponseBytes - 30

    /// Maximum database name length (120 ASCII bytes, storage design section 6.6).
    public static let maxDatabaseNameBytes = 120

    /// Maximum coalesced live-generation entries tracked per handle.
    public static let maxLiveGenerationEntries = AlienDBBridgeEmitter.maxCoalescedEntries

    /// Default per-process memory budget (64 MiB).
    public static let defaultProcessBudgetBytes: UInt64 = 64 * 1024 * 1024

    /// Default open-slot cap per shell.
    public static let defaultMaxOpenSlots: UInt32 = 4

    /// Relative storage root inside the app's own private container (no shared App Group containers).
    public static let relativeStorageRoot = "Library/Application Support/AlienDB-Mobile-v1"

    /// Lock-protected stream observers. A terminated stream removes itself at once from any thread, without a job
    /// on an executor that may already be shut down, and deinit can finish the streams that are still open.
    private final class Observers<Event: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var entries: [UUID: (tag: String, continuation: AsyncStream<Event>.Continuation)] = [:]

        /// A stream of the newest `capacity` events for `tag`, or one that has already ended.
        func stream(newest capacity: Int, tag: String = "", ended: Bool) -> AsyncStream<Event> {
            AsyncStream(bufferingPolicy: .bufferingNewest(capacity)) { continuation in
                guard !ended else {
                    continuation.finish()
                    return
                }
                let id = UUID()
                lock.withLock { entries[id] = (tag: tag, continuation: continuation) }
                continuation.onTermination = { _ in
                    self.lock.withLock { _ = self.entries.removeValue(forKey: id) }
                }
            }
        }

        func yield(_ event: Event, tag: String = "") {
            let targets = lock.withLock { entries.values.filter { $0.tag == tag } }
            for entry in targets {
                entry.continuation.yield(event)
            }
        }

        func finishAll() {
            let targets = lock.withLock {
                defer { entries.removeAll() }
                return Array(entries.values)
            }
            for entry in targets {
                entry.continuation.finish()
            }
        }
    }

    /// Thread-safe synchronous delivery hub for durability-lost callbacks so events fired during
    /// adm_db_close reach still-open observers before observation streams are finished.
    private final class DurabilityHub: @unchecked Sendable {
        let observers = Observers<AlienDBDurabilityLossEvent>()
        private let lock = NSLock()
        private var lastLoss: AlienDBDurabilityLossEvent?

        func deliver(_ event: AlienDBDurabilityLossEvent) {
            lock.withLock {
                lastLoss = AlienDBDurabilityLossEvent(
                    fromLsn: min(lastLoss?.fromLsn ?? event.fromLsn, event.fromLsn),
                    toLsn: max(lastLoss?.toLsn ?? event.toLsn, event.toLsn)
                )
            }
            observers.yield(event)
        }

        func takeLastLoss() -> AlienDBDurabilityLossEvent? {
            lock.withLock {
                defer { lastLoss = nil }
                return lastLoss
            }
        }
    }

    private struct NativeHandles: @unchecked Sendable {
        var handle: OpaquePointer?
        var shell: OpaquePointer?
    }

    /// Thread-safe leaf-lock holder owning native shell and DB handle pointers so nonisolated
    /// `requestCheckpointCancel()`, `close()`, `shutdown()`, and Swift 6 `deinit` can safely
    /// inspect or atomically take handles without touching actor-isolated properties.
    private final class HandleBox: @unchecked Sendable {
        private let lock = NSLock()
        private var current = NativeHandles()

        var shell: OpaquePointer? {
            get { lock.withLock { current.shell } }
            set { lock.withLock { current.shell = newValue } }
        }

        var handle: OpaquePointer? {
            get { lock.withLock { current.handle } }
            set { lock.withLock { current.handle = newValue } }
        }

        func takeHandle() -> OpaquePointer? {
            lock.withLock {
                defer { current.handle = nil }
                return current.handle
            }
        }

        func takeAllForCleanup() -> NativeHandles {
            lock.withLock {
                defer { current = NativeHandles() }
                return current
            }
        }

        func requestCancel() {
            lock.withLock {
                if let h = current.handle {
                    adm_db_request_ckpt_cancel(h)
                }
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
    private let handleBox = HandleBox()
    private var shell: OpaquePointer? {
        get { handleBox.shell }
        set { handleBox.shell = newValue }
    }
    private var handle: OpaquePointer? {
        get { handleBox.handle }
        set { handleBox.handle = newValue }
    }
    private var responseBuffer: [UInt8] = []
    private let durabilityHub = DurabilityHub()
    private let liveObservers = Observers<AlienDBLiveHint>()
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
        liveObservers.finishAll()

        let cleanup: @Sendable () -> Void = {
            if let h = taken.handle {
                _ = adm_db_set_durability_lost_cb(h, nil, nil)
                _ = adm_db_close(h)
            }
            if let s = taken.shell {
                _ = adm_shell_destroy(s)
            }
            hub.observers.finishAll()
        }
        // Without handles there is nothing to queue. If an injected executor was already shut down, clean up here:
        // clear the callback, close the handle and destroy the shell before releasing `hub`, so no native callback
        // can UAF or leak FDs.
        if (taken.handle == nil && taken.shell == nil) || !executor.scheduleCleanup(cleanup) {
            cleanup()
        }
        if ownsExecutor {
            executor.shutdown()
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
        guard let validShell = createdShell else { throw AlienDBError.io }
        self.shell = validShell
        return validShell
    }

    /// The open database handle, else the error of a wrapper that is shut down or has none.
    private func requireHandle() throws -> OpaquePointer {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handle else { throw AlienDBError.notOpen }
        return h
    }

    /// Throw the error of a native status. A lost flush also reports the LSN range that the hub recorded.
    private func check(_ status: Int32) throws {
        if status == Int32(ADM_ERR_DURABILITY_LOST) {
            let loss = durabilityHub.takeLastLoss()
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
    }

    /// Run a native call that fills a buffer of a given capacity and sets a length, and return those bytes.
    private func respond(
        reportLoss: Bool = false,
        _ call: (UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>) throws -> Int32
    ) throws -> Data {
        if responseBuffer.count != Self.maxResponseBytes {
            responseBuffer = [UInt8](repeating: 0, count: Self.maxResponseBytes)
        }
        var length = 0
        let status = try responseBuffer.withUnsafeMutableBufferPointer { try call($0.baseAddress, $0.count, &length) }
        if reportLoss { try check(status) } else { try AlienDBError.throwIfError(status) }
        guard length <= Self.maxResponseBytes else {
            throw AlienDBError.responseTooLarge(length)
        }
        return Data(responseBuffer[0..<length])
    }

    /// Run a native call that also reads `request`, which must not be empty or over the ADMQ limit.
    private func respond(
        to request: Data, reportLoss: Bool = false,
        _ call: (UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>) throws -> Int32
    ) throws -> Data {
        guard !request.isEmpty && request.count <= Self.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(request.count)
        }
        return try request.withUnsafeBytes { raw in
            let bytes = raw.bindMemory(to: UInt8.self)
            return try respond(reportLoss: reportLoss) { try call(bytes.baseAddress, bytes.count, $0, $1, $2) }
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
        return try respond(to: createRequest) {
            adm_db_create(s, name, durabilityMode.rawValue, heapBudgetBytes, $0, $1, $2, $3, $4)
        }
    }

    /// Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only).
    public func setMmapEnabled(_ enabled: Bool) async throws {
        try AlienDBError.throwIfError(adm_shell_set_mmap_enabled(ensureShell(), enabled))
    }

    /// Return whether POSIX mmap is currently enabled on this shell (false if not yet initialized or shut down).
    public var mmapEnabled: Bool {
        guard !isShutdown, let s = shell else { return false }
        return adm_shell_mmap_enabled(s)
    }

    /// Run a native open of `name`, keep its handle and attach the durability-lost observation callback.
    private func openDatabase(
        _ name: String,
        _ call: (
            OpaquePointer, UnsafePointer<CChar>, UnsafeMutablePointer<OpaquePointer?>,
            UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>
        ) throws -> Int32
    ) throws -> AlienDBOpenResult {
        let s = try ensureShell()
        guard handle == nil else { throw AlienDBError.locked }
        try validateDatabaseName(name)

        var newHandle: OpaquePointer?
        var outWritable: Int32 = 0
        var outDegraded: Int32 = 0
        let status = try name.withCString { try call(s, $0, &newHandle, &outWritable, &outDegraded) }
        try AlienDBError.throwIfError(status)
        guard let opened = newHandle else { throw AlienDBError.io }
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

    /// Open an existing database and attach the durability-lost observation callback.
    public func open(name: String, requireWritable: Bool = true) async throws -> AlienDBOpenResult {
        try openDatabase(name) { adm_db_open($0, $1, requireWritable ? 1 : 0, $2, $3, $4) }
    }

    /// Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
    /// via the versioned `adm_db_open_with_opts2` ABI. A corrupt open after downgrade must never trigger recreation.
    public func open(name: String, options: AlienDBOpenOptions) async throws -> AlienDBOpenResult {
        try openDatabase(name) { shell, name, handle, writable, degraded in
            try AlienDBSearchDef.encodeOpenDefs(options.searchDefs).withUnsafeBytes { defs in
                var cOpts = AdmOpenOptsV2(
                    struct_size: UInt32(MemoryLayout<AdmOpenOptsV2>.size),
                    abi_version: UInt32(ADM_OPEN_OPTS_V2_VERSION),
                    require_writable: options.requireWritable ? 1 : 0,
                    mmap_override: options.mmapOverride.rawValue,
                    open_defs_mv: defs.isEmpty ? nil : defs.bindMemory(to: UInt8.self).baseAddress,
                    open_defs_mv_len: defs.count,
                    open_verify: options.openVerify.rawValue,
                    seg_format_override: options.segFormat.rawValue
                )
                return adm_db_open_with_opts2(shell, name, &cOpts, handle, writable, degraded)
            }
        }
    }

    /// Atomically change the runtime ADMS checkpoint segment format (`.v1` or `.v2`) on the open handle
    /// via `adm_db_set_seg_format`. Rejects `.defaultFormat` with `AlienDBError.badArg`.
    public func setSegFormat(_ segFormat: AlienDBSegFormat) async throws {
        guard segFormat != .defaultFormat else { throw AlienDBError.badArg }
        guard let h = handle else { throw AlienDBError.notOpen }
        try AlienDBError.throwIfError(adm_db_set_seg_format(h, segFormat.rawValue))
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
        return try respond(to: createRequest) { request, count, out, capacity, length in
            try seal.withCKeyConfig { cSeal in
                name.withCString {
                    adm_db_create_sealed(
                        s, $0, durabilityMode.rawValue, heapBudgetBytes, cSeal, request, count, out, capacity, length
                    )
                }
            }
        }
    }

    /// Open an existing ADME v1 sealed database and attach the durability-lost observation callback.
    public func openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Bool = true
    ) async throws -> AlienDBOpenResult {
        try openDatabase(name) { shell, name, handle, writable, degraded in
            try seal.withCKeyConfig {
                adm_db_open_sealed(shell, name, requireWritable ? 1 : 0, $0, handle, writable, degraded)
            }
        }
    }

    /// Return the authenticated manifest generation of the currently open database handle.
    public func manifestGeneration() async throws -> UInt64 {
        var outGen: UInt64 = 0
        try AlienDBError.throwIfError(adm_db_manifest_generation(requireHandle(), &outGen))
        return outGen
    }

    /// Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp).
    public func syncSeal(direction: Int32, rawAdmc: Data) async throws -> Data {
        let h = try requireHandle()
        return try respond(to: rawAdmc) { adm_db_sync_seal(h, direction, $0, $1, $2, $3, $4) }
    }

    /// Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp).
    public func syncOpen(expectedDirection: Int32, sealedEnvelope: Data) async throws -> Data {
        let h = try requireHandle()
        return try respond(to: sealedEnvelope) { adm_db_sync_open(h, expectedDirection, $0, $1, $2, $3, $4) }
    }

    /// Initiate one ADME v1 sealed sync pass (returns sealed SyncReq envelope, kind, and clock-skew flag).
    public func syncPassSealed(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> (outEnvelope: Data, kind: Int32, clockSkew: Bool) {
        let h = try requireHandle()
        // A C string ends at NUL, so the core would take another peer.
        guard !peerId.utf8.contains(0) else { throw AlienDBError.badArg }
        _ = try AlienDBIntegerLimits.validate(passId)
        _ = try AlienDBIntegerLimits.validate(budgetRoundTrips)

        var outKind: Int32 = 0
        var outSkew: Int32 = 0
        let envelope = try respond { out, capacity, length in
            peerId.withCString {
                adm_db_sync_pass_sealed(h, $0, passId, budgetRoundTrips, out, capacity, length, &outKind, &outSkew)
            }
        }
        return (envelope, outKind, outSkew != 0)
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
        let h = try requireHandle()
        guard role == 0 || role == 1, !peerId.utf8.contains(0) else { throw AlienDBError.badArg }
        _ = try AlienDBIntegerLimits.validate(physicalTimeMs)
        _ = try AlienDBIntegerLimits.validate(maxRespRows)

        var outKindOrChanged: Int32 = 0
        var outSkew: Int32 = 0
        let envelope = try respond(to: inSealedEnvelope) { bytes, count, out, capacity, length in
            peerId.withCString {
                adm_db_sync_step_sealed(
                    h, role, $0, bytes, count, physicalTimeMs, maxRespRows,
                    out, capacity, length, &outKindOrChanged, &outSkew
                )
            }
        }
        return (envelope, outKindOrChanged, outSkew != 0)
    }

    /// Execute one framed ADMQ request on the open database handle and return the ADMR response.
    /// Rejects raw storage-pump and storage-report operations with `AlienDBError.badArg`.
    public func execRaw(_ request: Data) async throws -> Data {
        try exec(request)
    }

    private func exec(_ request: Data) throws -> Data {
        let h = try requireHandle()
        if request.count <= Self.maxRequestBytes && AlienDBCodec.requiresDurableExecution(request) {
            throw AlienDBError.badArg
        }
        return try respond(to: request, reportLoss: true) { adm_db_exec_raw(h, $0, $1, $2, $3, $4) }
    }

    /// Run one typed request and return the values of its answer: `count` of them, or any number for nil.
    private func exec(_ op: AlienDBOpcode, _ body: AlienDBValue, count: Int? = nil) throws -> [AlienDBValue] {
        try AlienDBCodec.decodeFields(exec(AlienDBCodec.encodeRequest(opCode: op.rawValue, body: body)), count: count)
    }

    /// Encode a durable request before checking the handle, then decode its typed answer.
    private func execDurable(
        _ op: AlienDBOpcode, _ body: [AlienDBValue], count: Int,
        _ call: (OpaquePointer, UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>) -> Int32
    ) throws -> [AlienDBValue] {
        let request = try AlienDBCodec.encodeRequest(opCode: op.rawValue, body: .list(body))
        let h = try requireHandle()
        let raw = try respond(to: request, reportLoss: true) { call(h, $0, $1, $2, $3, $4) }
        return try AlienDBCodec.decodeFields(raw, count: count)
    }

    private func syncDurable(_ op: AlienDBOpcode, _ body: [AlienDBValue], count: Int) throws -> [AlienDBValue] {
        try execDurable(op, body, count: count) { adm_db_sync_step_durable($0, $1, $2, $3, $4, $5) }
    }

    private func sampleFreeBytesInt64() -> Int64 {
        guard let s = shell else { return 0 }
        var bytes: UInt64 = 0
        guard adm_shell_free_space(s, &bytes) == Int32(ADM_OK) else { return 0 }
        let u60Max = UInt64(AlienDBIntegerLimits.maxSigned61)
        return Int64(min(bytes, u60Max))
    }

    /// Allocate a non-zero 60-bit random primary key via OP-NEW-ID.
    public func newId() async throws -> Int64 {
        var rnd = Data(count: 8)
        let rc = rnd.withUnsafeMutableBytes { adm_shell_random_bytes($0.baseAddress, $0.count) }
        try AlienDBError.throwIfError(rc)
        return try exec(.newId, .list([.bytes(rnd)]), count: 1).field(0, \.asInt)
    }

    /// Execute one durable write batch via adm_db_write_raw (append + OP-PERSISTED + optional flush + OP-FLUSHED).
    public func write(
        ops: [AlienDBWriteOp],
        physicalTimeMs: Int64 = 0,
        flush: Bool = false
    ) async throws -> AlienDBWriteResult {
        guard !ops.isEmpty else { throw AlienDBError.badArg }
        var body: [AlienDBValue] = [.list(ops.map { $0.toValue() }), .int(sampleFreeBytesInt64())]
        if physicalTimeMs > 0 { body.append(.int(physicalTimeMs)) }
        let items = try execDurable(.write, body, count: 3) { h, request, count, out, capacity, length in
            adm_db_write_raw(h, request, count, flush ? 1 : 0, out, capacity, length)
        }
        return AlienDBWriteResult(
            publishedLsn: try items.field(0, \.asInt),
            durableFrontier: try items.field(1, \.asInt),
            dirtySubscriptionIds: try AlienDBCodec.decodeIntList(items[2])
        )
    }

    /// Flush any pending appended frames in the active log (zero syscalls in none mode).
    public func flush() async throws -> UInt64 {
        var flushedLsn: UInt64 = 0
        try check(adm_db_flush(requireHandle(), &flushedLsn))
        return flushedLsn
    }

    /// Point-read a single row by (tableId, pk) via OP-GET.
    public func get(tableId: Int64, pk: Int64) async throws -> AlienDBRow? {
        let items = try exec(.get, .list([.int(tableId), .int(pk)]), count: 2)
        guard try items.field(0, \.asBool), items[1] != .null else {
            return nil
        }
        return try AlienDBCodec.decodeRow(items[1])
    }

    /// Execute an AQL query spec list via OP-QUERY.
    public func query(spec: [AlienDBValue]) async throws -> AlienDBQueryResult {
        let items = try exec(.query, .list(spec))
        guard items.count >= 5 else { throw AlienDBError.badRecord }
        // A page of rows has 7 values. Any other answer is left to the caller in rawBody.
        let isPage = items.count == 7
        return AlienDBQueryResult(
            handleId: try items.field(0, \.asInt),
            lsn: try items.field(1, \.asInt),
            rows: try isPage ? items.field(2, \.asList).map(AlienDBCodec.decodeRow) : [],
            hasMore: try isPage && items.field(3, \.asBool),
            nextPk: try isPage ? items.field(4, \.asInt) : 0,
            workCharged: try isPage ? items.field(5, \.asInt) : items[3].asInt ?? 0,
            heapCharged: try isPage ? items.field(6, \.asInt) : items[4].asInt ?? 0,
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
        let items = try exec(
            .search,
            .list([.int(tableId), .string(query), .int(k), .bool(allPrefix), .bool(unrankedOnly)]),
            count: 5
        )
        return AlienDBSearchResult(
            handleId: try items.field(0, \.asInt),
            lsn: try items.field(1, \.asInt),
            hits: try unrankedOnly ? [] : AlienDBCodec.decodeHits(items[2], AlienDBSearchHit.init),
            pks: try unrankedOnly ? AlienDBCodec.decodeIntList(items[2]) : [],
            cacheHit: try items.field(3, \.asBool),
            indexGen: try items.field(4, \.asInt)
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
        func ids(_ pks: [Int64]?) -> AlienDBValue {
            pks.map { .list($0.map { .int($0) }) } ?? .null
        }
        let items = try exec(
            .vectorSearch,
            .list([
                .int(structId),
                .list(vector.map { .real($0) }),
                .int(k),
                .int(efSearch),
                .bool(exact),
                ids(allowedPks),
                ids(bm25Pks),
                .real(rrfK),
            ]),
            count: 1
        )
        return try AlienDBCodec.decodeHits(items[0], AlienDBVectorHit.init)
    }

    /// Request cooperative cancellation of an in-flight or upcoming maintainCheckpoint() from any thread.
    public nonisolated func requestCheckpointCancel() {
        handleBox.requestCancel()
    }

    /// Return the number of live POSIX-mmap-backed segments currently attached to this open handle.
    public var mappedSegmentCount: UInt32 {
        get throws {
            adm_db_mapped_segment_count(try requireHandle())
        }
    }

    /// Encode a registered HNSW vector sidecar into an ADMH v1 / ADMV snapshot (OP-MAINTAIN action 25).
    /// Inline ADMR export is bounded at `maxInlineVectorExportBytes` (4,194,274 bytes, matching ADM_ADMR_MAX_BYTES = 4,194,304).
    public func saveVectorIndex(structId: Int64) async throws -> Data {
        _ = try AlienDBIntegerLimits.validate(structId)
        guard structId >= 1 else { throw AlienDBError.badArg }
        return try exec(.maintain, .list([.int(25), .int(structId)]), count: 1).field(0, \.asBytes)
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
        let owner = tableId.map { [$0] } ?? []
        for id in [structId, maxBytes] + owner {
            _ = try AlienDBIntegerLimits.validate(id)
        }
        guard ([structId, maxBytes] + owner).allSatisfy({ $0 >= 1 }), !bytes.isEmpty else {
            throw AlienDBError.badArg
        }
        guard bytes.count <= Self.maxRequestBytes - 128 else {
            throw AlienDBError.requestTooLarge(bytes.count)
        }
        let args: [AlienDBValue] = [.int(26), .int(structId), .int(maxBytes), .bytes(bytes)] + owner.map { .int($0) }
        let items = try exec(.maintain, .list(args), count: 2)
        return AlienDBVectorLoadResult(
            liveCount: try items.field(0, \.asInt),
            shardCount: try items.field(1, \.asInt)
        )
    }

    /// Run a complete durable checkpoint via adm_db_maintain_checkpoint.
    public func maintainCheckpoint() async throws -> AlienDBCheckpointResult {
        let h = try requireHandle()
        let raw = try respond(reportLoss: true) { adm_db_maintain_checkpoint(h, $0, $1, $2) }
        let items = try AlienDBCodec.decodeFields(raw, count: 1)
        return AlienDBCheckpointResult(obsoleteFiles: try AlienDBCodec.decodeStringList(items[0]))
    }

    /// Query engine and handle counters via OP-STATS.
    public func stats() async throws -> AlienDBStats {
        let items = try exec(.stats, .null)
        // An open database answers with two lists: 8 values with its first counters, and 6 more counters.
        var state = items
        var counters = [AlienDBValue](repeating: .int(0), count: 8)
        if items.count == 2 {
            state = try items.field(0, \.asList)
            counters = try state.suffix(2) + items.field(1, \.asList)
        }
        guard state.count >= 6, items.count != 2 || (state.count == 8 && counters.count == 8) else {
            throw AlienDBError.badRecord
        }
        return AlienDBStats(
            phase: try state.field(0, \.asInt),
            profile: try state.field(1, \.asInt),
            durMode: try state.field(2, \.asInt),
            durClass: try state.field(3, \.asInt),
            readOnly: try state.field(4, \.asBool),
            poisoned: try state.field(5, \.asBool),
            publishedLsn: try counters.field(0, \.asInt),
            durableFrontier: try counters.field(1, \.asInt),
            cutLsn: try counters.field(2, \.asInt),
            nextLsn: try counters.field(3, \.asInt),
            manifestGen: try counters.field(4, \.asInt),
            activeLogSeq: try counters.field(5, \.asInt),
            liveBytes: try counters.field(6, \.asInt),
            dirtySubscriptions: try counters.field(7, \.asInt)
        )
    }

    /// Poll dirty live subscriptions and handle status flags via OP-POLL.
    public func poll() async throws -> AlienDBPollResult {
        let items = try exec(.poll, .null, count: 4)
        return AlienDBPollResult(
            dirtyIds: try AlienDBCodec.decodeIntList(items[0]),
            poisoned: try items.field(1, \.asBool),
            readOnly: try items.field(2, \.asBool),
            rebuildFencePending: try items.field(3, \.asBool)
        )
    }

    /// Create and durably bind a new CRDT sync group via OP-SYNC-CREATE-GROUP.
    public func syncCreateGroup(groupId: Int64, freeBytes: Int64? = nil) async throws -> AlienDBSyncBindResult {
        try bindSyncGroup(.syncCreateGroup, groupId, freeBytes)
    }

    /// Join and durably bind an existing CRDT sync group via OP-SYNC-JOIN.
    public func syncJoin(groupId: Int64, freeBytes: Int64? = nil) async throws -> AlienDBSyncBindResult {
        try bindSyncGroup(.syncJoin, groupId, freeBytes)
    }

    private func bindSyncGroup(_ op: AlienDBOpcode, _ groupId: Int64, _ freeBytes: Int64?) throws -> AlienDBSyncBindResult {
        let items = try syncDurable(op, [.int(groupId), .int(freeBytes ?? sampleFreeBytesInt64())], count: 4)
        return AlienDBSyncBindResult(
            groupId: try items.field(0, \.asInt),
            lsn: try items.field(1, \.asInt),
            flushBeforePublish: try items.field(3, \.asBool)
        )
    }

    /// Start or resume a CRDT requester sync pass via OP-SYNC-PASS.
    public func syncPass(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> AlienDBSyncPassStep {
        try passStep(syncDurable(.syncPass, [.string(peerId), .int(passId), .int(budgetRoundTrips)], count: 6))
    }

    /// The requester's view of a sync answer.
    private func passStep(_ items: [AlienDBValue]) throws -> AlienDBSyncPassStep {
        AlienDBSyncPassStep(
            kind: try items.field(0, \.asInt),
            wire: items[1].asBytes,
            clockSkew: try items.field(2, \.asBool),
            stageLsn: try items.field(3, \.asInt)
        )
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
        return try syncDurable(
            .syncStep,
            [.int(role), .string(peerId), .bytes(wire), .int(physicalTimeMs), .int(maxRespRows), .int(fb)],
            count: 6
        )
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
        return AlienDBSyncRespondResult(
            responseWire: items[0].asBytes,
            changed: try items.field(1, \.asBool),
            clockSkew: try items.field(2, \.asBool),
            stageLsn: try items.field(3, \.asInt)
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
        try passStep(await syncStep(
            role: 1,
            peerId: peerId,
            wire: wire,
            physicalTimeMs: physicalTimeMs,
            maxRespRows: maxRespRows,
            freeBytes: freeBytes
        ))
    }

    /// Abort an in-progress CRDT sync pass with peerId via OP-SYNC-ABORT; returns remaining active passes.
    public func syncAbort(peerId: String) async throws -> Int64 {
        try exec(.syncAbort, .list([.string(peerId)]), count: 1).field(0, \.asInt)
    }

    /// Synchronous actor-isolated close helper (no suspension points; safe against actor reentrancy).
    private func closeSync() throws {
        defer { finishAllStreams() }
        if let h = handleBox.takeHandle() {
            try check(adm_db_close(h))
        }
    }

    /// Run the clean close fence on the open database handle, cancelling any in-flight checkpoint
    /// before queueing teardown and keeping the durability-lost callback registered across adm_db_close.
    public nonisolated func close() async throws {
        handleBox.requestCancel()
        try await closeSync()
    }

    /// Destroy a database by name under lifecycle exclusion (S9).
    public func destroy(name: String) async throws {
        let s = try ensureShell()
        try validateDatabaseName(name)
        try AlienDBError.throwIfError(adm_db_destroy(s, name))
    }

    /// Detect the platform durability class for the configured storage root.
    public func detectDurabilityClass() async throws -> AlienDBDurabilityClass {
        var cls: Int32 = 0
        try AlienDBError.throwIfError(adm_shell_detect_class(ensureShell(), &cls))
        return AlienDBDurabilityClass(rawCode: cls)
    }

    /// Query available free space bytes for the configured storage root.
    public func freeSpaceBytes() async throws -> UInt64 {
        var bytes: UInt64 = 0
        try AlienDBError.throwIfError(adm_shell_free_space(ensureShell(), &bytes))
        return bytes
    }

    /// Return the compiled engine profile level (0=local, 1=core, 2=search, 3=full; -1 on error).
    public func profileLevel() async -> Int32 {
        guard let s = try? ensureShell() else { return -1 }
        return adm_db_profile_level(s)
    }

    /// Observe durability-lost flush failures until the database handle closes.
    public func durabilityLossEvents() -> AsyncStream<AlienDBDurabilityLossEvent> {
        durabilityHub.observers.stream(newest: 16, ended: isShutdown)
    }

    /// Observe coalesced live-query invalidation hints for a validated queryTag (zero result payloads).
    public func observeLiveHints(queryTag: String) -> AsyncStream<AlienDBLiveHint> {
        let refused = isShutdown || (try? AlienDBBridgeEmitter.validateQueryTag(queryTag)) == nil
        return liveObservers.stream(newest: 1, tag: queryTag, ended: refused)
    }

    /// Emit a validated touch.bridge.db.v1 hint to matching live-query observers and the bridge emitter.
    public func notifyLiveHint(storeId: String, queryTag: String, generation: UInt64) throws {
        guard !isShutdown else { throw AlienDBError.poisoned }
        if let hint = try bridgeEmitter.deliver(storeId: storeId, queryTag: queryTag, generation: generation) {
            liveObservers.yield(hint, tag: queryTag)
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
            shell = nil // Any error but LOCKED frees it.
            let rc = adm_shell_destroy(s)
            if rc != 0 && closeErr == nil {
                closeErr = AlienDBError.fromStatus(rc)
            }
        }
        responseBuffer.removeAll(keepingCapacity: false)
        if let err = closeErr {
            throw err
        }
    }

    private func finishAllStreams() {
        durabilityHub.observers.finishAll()
        liveObservers.finishAll()
        _ = bridgeEmitter.drainCoalescedHints()
    }

    private func validateDatabaseName(_ name: String) throws {
        guard name.isAccepted(by: adm_raw_name_valid) else {
            throw AlienDBError.badArg
        }
    }
}
