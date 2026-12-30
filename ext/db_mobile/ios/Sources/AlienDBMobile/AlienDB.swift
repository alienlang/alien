import Foundation
import AlienDBMobileCore

/// Result metadata returned when opening a database handle.
public struct AlienDBOpenResult: Sendable, Equatable, Hashable {
    public let writable, durabilityDegraded: Bool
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
    public let dbId, dekAtRest: Data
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
        try AlienDBError.require(dbId.count == Int(ADM_SEAL_DB_ID_BYTES) && dekAtRest.count == Int(ADM_SEAL_KEY_BYTES), .wrongKey)
        try AlienDBError.require(max(groupId, minGeneration) <= (UInt64(1) << 60) - 1, .badArg)
        if let sy = dekSync, (sy.count != Int(ADM_SEAL_KEY_BYTES) || groupId < 1) {
            throw AlienDBError.wrongKey
        }
        return try Self.withWipedCopy(of: dbId) { didPtr in
            try Self.withWipedCopy(of: dekAtRest) { arPtr in
                try Self.withWipedCopy(of: dekSync ?? Data()) { syPtr in
                    var cfg = AdmSealKeyConfig(
                        db_id: didPtr.baseAddress,
                        db_id_len: didPtr.count,
                        dek_atrest: arPtr.baseAddress,
                        dek_atrest_len: arPtr.count,
                        group_id: groupId,
                        dek_sync: syPtr.isEmpty ? nil : syPtr.baseAddress,
                        dek_sync_len: syPtr.count,
                        min_generation: minGeneration
                    )
                    return try body(&cfg)
                }
            }
        }
    }

    /// Lend `body` a copy of key bytes that is zeroed when it returns or throws.
    private static func withWipedCopy<R>(of key: Data, _ body: (UnsafeBufferPointer<UInt8>) throws -> R) throws -> R {
        var copy = Array(key)
        defer { copy.withUnsafeMutableBytes { adm_seal_wipe_bytes($0.baseAddress, $0.count) } }
        return try copy.withUnsafeBufferPointer(body)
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

        /// Send `body` each continuation for `tag`, or every one for nil. Delivery runs without the lock.
        private func each(tag: String? = nil, emptying: Bool = false, _ body: (AsyncStream<Event>.Continuation) -> Void) {
            lock.withLock { () -> [AsyncStream<Event>.Continuation] in
                defer { if emptying { entries.removeAll() } }
                return entries.values.filter { tag == nil || $0.tag == tag }.map { $0.continuation }
            }.forEach(body)
        }

        func yield(_ event: Event, tag: String = "") { each(tag: tag) { $0.yield(event) } }
        func finishAll() { each(emptying: true) { $0.finish() } }
    }

    /// Thread-safe synchronous delivery hub for durability-lost callbacks so events fired during
    /// adm_db_close reach still-open observers before observation streams are finished.
    private final class DurabilityHub: @unchecked Sendable {
        let observers = Observers<AlienDBDurabilityLossEvent>()
        private let lock = NSLock()
        private var lastLoss: AlienDBDurabilityLossEvent?

        func deliver(_ event: AlienDBDurabilityLossEvent) {
            lock.withLock {
                lastLoss = .init(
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
        var handle, shell: OpaquePointer?
    }

    /// Thread-safe leaf-lock holder owning native shell and DB handle pointers so nonisolated
    /// `requestCheckpointCancel()`, `close()`, `shutdown()`, and Swift 6 `deinit` can safely
    /// inspect or atomically take handles without touching actor-isolated properties.
    private final class HandleBox: @unchecked Sendable {
        private let lock = NSLock()
        private var current = NativeHandles()

        subscript(slot: WritableKeyPath<NativeHandles, OpaquePointer?>) -> OpaquePointer? {
            get { lock.withLock { current[keyPath: slot] } }
            set { lock.withLock { current[keyPath: slot] = newValue } }
        }

        /// Clear one pointer and return what it was, so that only one caller can release it.
        func take(_ slot: WritableKeyPath<NativeHandles, OpaquePointer?>) -> OpaquePointer? {
            lock.withLock {
                defer { current[keyPath: slot] = nil }
                return current[keyPath: slot]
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
    private let rootPath, containerPath: String
    private let processBudgetBytes: UInt64
    private let maxOpenSlots: UInt32
    private var isShutdown = false
    private let handleBox = HandleBox()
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
        let containerURL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        return (containerURL.appendingPathComponent(relativeStorageRoot, isDirectory: true), containerURL)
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

        let sharedMarkers = ["/GroupContainers/", "/Group Containers/", "/Shared/AppGroup/"]
        for path in [resolvedRoot, resolvedContainer] {
            try AlienDBError.require(!path.isEmpty && !sharedMarkers.contains { path.contains($0) }, .badArg)
        }
        try AlienDBError.require(maxOpenSlots > 0, .badArg)

        self.rootPath = resolvedRoot
        self.containerPath = resolvedContainer
        self.processBudgetBytes = processBudgetBytes
        self.maxOpenSlots = maxOpenSlots

        self.executor = executor ?? AlienDBSerialExecutor()
        self.ownsExecutor = executor == nil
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

    private func ensureShell() throws -> OpaquePointer {
        guard !isShutdown else { throw AlienDBError.poisoned }
        if let existing = handleBox[\.shell] {
            return existing
        }
        var createdShell: OpaquePointer?
        let status = rootPath.withCString { cRoot in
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
        try check(status)
        guard let validShell = createdShell else { throw AlienDBError.io }
        handleBox[\.shell] = validShell
        return validShell
    }

    /// The native shell for a call that names a database. An open also needs that no database is open.
    private func shell(for name: String, opening: Bool = false) throws -> OpaquePointer {
        let s = try ensureShell()
        try AlienDBError.require(!opening || handleBox[\.handle] == nil, .locked)
        try AlienDBError.require(name.isAccepted(by: adm_raw_name_valid), .badArg)
        return s
    }

    /// The open database handle, else the error of a wrapper that is shut down or has none.
    private func requireHandle() throws -> OpaquePointer {
        guard !isShutdown else { throw AlienDBError.poisoned }
        guard let h = handleBox[\.handle] else { throw AlienDBError.notOpen }
        return h
    }

    /// Throw the error of a native status, with the lost LSN range when the call can lose frames.
    private func check(_ status: Int32, reportLoss: Bool = false) throws {
        if reportLoss, status == Int32(ADM_ERR_DURABILITY_LOST) {
            let loss = durabilityHub.takeLastLoss()
            throw AlienDBError.durabilityLost(fromLsn: loss?.fromLsn ?? 0, toLsn: loss?.toLsn ?? 0)
        }
        try AlienDBError.throwIfError(status)
    }

    /// Run a native call that fills one scalar, throwing the error of its status.
    private func scalar<T: FixedWidthInteger>(
        reportLoss: Bool = false, _ call: (UnsafeMutablePointer<T>) throws -> Int32
    ) throws -> T {
        var value = T.zero
        try check(try call(&value), reportLoss: reportLoss)
        return value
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
        try check(status, reportLoss: reportLoss)
        try AlienDBError.require(length <= Self.maxResponseBytes, .responseTooLarge(length))
        return Data(responseBuffer[0..<length])
    }

    /// Run a native call that also reads `request`, which must not be empty or over the ADMQ limit.
    private func respond(
        to request: Data, reportLoss: Bool = false,
        _ call: (UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>) throws -> Int32
    ) throws -> Data {
        try AlienDBError.require(!request.isEmpty && request.count <= Self.maxRequestBytes, .requestTooLarge(request.count))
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
        let s = try shell(for: name)
        return try respond(to: createRequest) {
            adm_db_create(s, name, durabilityMode.rawValue, heapBudgetBytes, $0, $1, $2, $3, $4)
        }
    }

    /// Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only).
    public func setMmapEnabled(_ enabled: Bool) async throws {
        try check(adm_shell_set_mmap_enabled(ensureShell(), enabled))
    }

    /// Return whether POSIX mmap is currently enabled on this shell (false if not yet initialized or shut down).
    public var mmapEnabled: Bool {
        guard !isShutdown, let s = handleBox[\.shell] else { return false }
        return adm_shell_mmap_enabled(s)
    }

    /// Run a native open of `name`, keep its handle and attach the durability-lost observation callback.
    private func openDatabase(
        _ name: String,
        _ call: (
            OpaquePointer, UnsafeMutablePointer<OpaquePointer?>, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>
        ) throws -> Int32
    ) throws -> AlienDBOpenResult {
        let s = try shell(for: name, opening: true)
        var newHandle: OpaquePointer?
        var outWritable: Int32 = 0
        var outDegraded: Int32 = 0
        try check(call(s, &newHandle, &outWritable, &outDegraded))
        guard let opened = newHandle else { throw AlienDBError.io }
        handleBox[\.handle] = opened
        _ = durabilityHub.takeLastLoss()

        _ = adm_db_set_durability_lost_cb(opened, { ctx, fromLsn, toLsn in
            guard let ctx = ctx else { return }
            Unmanaged<DurabilityHub>.fromOpaque(ctx).takeUnretainedValue()
                .deliver(AlienDBDurabilityLossEvent(fromLsn: fromLsn, toLsn: toLsn))
        }, Unmanaged.passUnretained(durabilityHub).toOpaque())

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
        try openDatabase(name) { adm_db_open($0, name, requireWritable ? 1 : 0, $1, $2, $3) }
    }

    /// Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
    /// via the versioned `adm_db_open_with_opts2` ABI. A corrupt open after downgrade must never trigger recreation.
    public func open(name: String, options: AlienDBOpenOptions) async throws -> AlienDBOpenResult {
        try openDatabase(name) { shell, handle, writable, degraded in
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
        guard let h = handleBox[\.handle] else { throw AlienDBError.notOpen }
        try check(adm_db_set_seg_format(h, segFormat.rawValue))
    }

    /// Create a new ADME v1 sealed database under the private container root.
    public func createSealed(
        name: String,
        seal: SealConfig,
        durabilityMode: AlienDBDurabilityMode = .full,
        heapBudgetBytes: UInt64 = 32 * 1024 * 1024,
        createRequest: Data
    ) async throws -> Data {
        let s = try shell(for: name)
        return try respond(to: createRequest) { request, count, out, capacity, length in
            try seal.withCKeyConfig {
                adm_db_create_sealed(
                    s, name, durabilityMode.rawValue, heapBudgetBytes, $0, request, count, out, capacity, length
                )
            }
        }
    }

    /// Open an existing ADME v1 sealed database and attach the durability-lost observation callback.
    public func openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Bool = true
    ) async throws -> AlienDBOpenResult {
        try openDatabase(name) { shell, handle, writable, degraded in
            try seal.withCKeyConfig {
                adm_db_open_sealed(shell, name, requireWritable ? 1 : 0, $0, handle, writable, degraded)
            }
        }
    }

    /// Return the authenticated manifest generation of the currently open database handle.
    public func manifestGeneration() async throws -> UInt64 {
        try scalar { adm_db_manifest_generation(try requireHandle(), $0) }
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

    /// Run a sealed sync call, checking its peer and integers first and returning its envelope and flags.
    private func sealedSync(
        _ peerId: String, _ values: [Int64], valid: Bool = true,
        _ call: (OpaquePointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) throws -> Data
    ) throws -> (Data, Int32, Bool) {
        let h = try requireHandle()
        // A C string ends at NUL, so the core would take another peer.
        guard valid, !peerId.utf8.contains(0) else { throw AlienDBError.badArg }
        try checkSigned61(values)
        var kind: Int32 = 0, skew: Int32 = 0
        let envelope = try call(h, &kind, &skew)
        return (envelope, kind, skew != 0)
    }

    /// Initiate one ADME v1 sealed sync pass (returns sealed SyncReq envelope, kind, and clock-skew flag).
    public func syncPassSealed(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> (outEnvelope: Data, kind: Int32, clockSkew: Bool) {
        let step = try sealedSync(peerId, [passId, budgetRoundTrips]) { h, kind, skew in
            try respond { adm_db_sync_pass_sealed(h, peerId, passId, budgetRoundTrips, $0, $1, $2, kind, skew) }
        }
        return (step.0, step.1, step.2)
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
        let step = try sealedSync(peerId, [physicalTimeMs, maxRespRows], valid: role == 0 || role == 1) { h, kind, skew in
            try respond(to: inSealedEnvelope) {
                adm_db_sync_step_sealed(h, role, peerId, $0, $1, physicalTimeMs, maxRespRows, $2, $3, $4, kind, skew)
            }
        }
        return (step.0, step.1, step.2)
    }

    /// Execute one framed ADMQ request on the open database handle and return the ADMR response.
    /// Rejects raw storage-pump and storage-report operations with `AlienDBError.badArg`.
    public func execRaw(_ request: Data) async throws -> Data {
        let h = try requireHandle()
        if request.count <= Self.maxRequestBytes && AlienDBCodec.requiresDurableExecution(request) {
            throw AlienDBError.badArg
        }
        return try respond(to: request, reportLoss: true) { adm_db_exec_raw(h, $0, $1, $2, $3, $4) }
    }

    /// Encode a typed request before checking the handle, run it through `call` and return the values of its answer:
    /// `count` of them, or any number for nil. Every typed request is a list of values, or null for nil.
    private func exec(
        _ op: AlienDBOpcode, _ body: [AlienDBValue]?, count: Int? = nil,
        via call: (
            OpaquePointer, UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>
        ) -> Int32 = adm_db_exec_raw
    ) throws -> [AlienDBValue] {
        let request = try AlienDBCodec.encodeRequest(opCode: op.rawValue, body: body.map(AlienDBValue.list) ?? .null)
        let h = try requireHandle()
        return try AlienDBCodec.decodeFields(
            respond(to: request, reportLoss: true) { call(h, $0, $1, $2, $3, $4) }, count: count)
    }

    private func sampleFreeBytesInt64() -> Int64 {
        guard let s = handleBox[\.shell] else { return 0 }
        var bytes: UInt64 = 0
        guard adm_shell_free_space(s, &bytes) == Int32(ADM_OK) else { return 0 }
        return Int64(min(bytes, UInt64(AlienDBIntegerLimits.maxSigned61)))
    }

    /// Allocate a non-zero 60-bit random primary key via OP-NEW-ID.
    public func newId() async throws -> Int64 {
        var rnd = Data(count: 8)
        try check(rnd.withUnsafeMutableBytes { adm_shell_random_bytes($0.baseAddress, $0.count) })
        return try exec(.newId, [.bytes(rnd)], count: 1).int(0)
    }

    /// Execute one durable write batch via adm_db_write_raw (append + OP-PERSISTED + optional flush + OP-FLUSHED).
    public func write(
        ops: [AlienDBWriteOp],
        physicalTimeMs: Int64 = 0,
        flush: Bool = false
    ) async throws -> AlienDBWriteResult {
        guard !ops.isEmpty else { throw AlienDBError.badArg }
        let body: [AlienDBValue] = [.list(ops.map { $0.toValue() }), .int(sampleFreeBytesInt64())]
            + (physicalTimeMs > 0 ? [.int(physicalTimeMs)] : [])
        let items = try exec(.write, body, count: 3) { h, request, count, out, capacity, length in
            adm_db_write_raw(h, request, count, flush ? 1 : 0, out, capacity, length)
        }
        return AlienDBWriteResult(
            publishedLsn: try items.int(0),
            durableFrontier: try items.int(1),
            dirtySubscriptionIds: try items[2].values(\.asInt)
        )
    }

    /// Flush any pending appended frames in the active log (zero syscalls in none mode).
    public func flush() async throws -> UInt64 {
        try scalar(reportLoss: true) { adm_db_flush(try requireHandle(), $0) }
    }

    /// Point-read a single row by (tableId, pk) via OP-GET.
    public func get(tableId: Int64, pk: Int64) async throws -> AlienDBRow? {
        let items = try exec(.get, [.int(tableId), .int(pk)], count: 2)
        guard try items.bool(0), items[1] != .null else {
            return nil
        }
        return try items[1].row()
    }

    /// Execute an AQL query spec list via OP-QUERY.
    public func query(spec: [AlienDBValue]) async throws -> AlienDBQueryResult {
        let items = try exec(.query, spec)
        guard items.count >= 5 else { throw AlienDBError.badRecord }
        // A page of rows has 7 values. Any other answer is left to the caller in rawBody.
        let isPage = items.count == 7
        return AlienDBQueryResult(
            handleId: try items.int(0),
            lsn: try items.int(1),
            rows: try isPage ? items.field(2, \.asList).map { try $0.row() } : [],
            hasMore: try isPage && items.bool(3),
            nextPk: try isPage ? items.int(4) : 0,
            workCharged: try isPage ? items.int(5) : items[3].asInt ?? 0,
            heapCharged: try isPage ? items.int(6) : items[4].asInt ?? 0,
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
            [.int(tableId), .string(query), .int(k), .bool(allPrefix), .bool(unrankedOnly)],
            count: 5
        )
        return AlienDBSearchResult(
            handleId: try items.int(0),
            lsn: try items.int(1),
            hits: try unrankedOnly ? [] : items[2].hits(AlienDBSearchHit.init),
            pks: try unrankedOnly ? items[2].values(\.asInt) : [],
            cacheHit: try items.bool(3),
            indexGen: try items.int(4)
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
        return try exec(
            .vectorSearch,
            [
                .int(structId),
                .list(vector.map { .real($0) }),
                .int(k),
                .int(efSearch),
                .bool(exact),
                ids(allowedPks),
                ids(bm25Pks),
                .real(rrfK),
            ],
            count: 1
        )[0].hits(AlienDBVectorHit.init)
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
        try checkSigned61([structId])
        guard structId >= 1 else { throw AlienDBError.badArg }
        return try exec(.maintain, [.int(25), .int(structId)], count: 1).field(0, \.asBytes)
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
        let limits = [structId, maxBytes] + owner
        try checkSigned61(limits)
        try AlienDBError.require(limits.allSatisfy { $0 >= 1 } && !bytes.isEmpty, .badArg)
        try AlienDBError.require(bytes.count <= Self.maxRequestBytes - 128, .requestTooLarge(bytes.count))
        let items = try exec(
            .maintain, [.int(26), .int(structId), .int(maxBytes), .bytes(bytes)] + owner.map { .int($0) }, count: 2)
        return AlienDBVectorLoadResult(
            liveCount: try items.int(0),
            shardCount: try items.int(1)
        )
    }

    /// Run a complete durable checkpoint via adm_db_maintain_checkpoint.
    public func maintainCheckpoint() async throws -> AlienDBCheckpointResult {
        let h = try requireHandle()
        let items = try AlienDBCodec.decodeFields(
            respond(reportLoss: true) { adm_db_maintain_checkpoint(h, $0, $1, $2) }, count: 1)
        return AlienDBCheckpointResult(obsoleteFiles: try items[0].values(\.asString))
    }

    /// Query engine and handle counters via OP-STATS.
    public func stats() async throws -> AlienDBStats {
        let items = try exec(.stats, nil)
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
        // Two strict counter tables, read in answer order around the flags.
        let head = try Array(state.prefix(4)).fields(\.asInt)
        let flags = [try state.bool(4), try state.bool(5)]
        let tail = try counters.fields(\.asInt)
        return AlienDBStats(
            phase: head[0], profile: head[1], durMode: head[2], durClass: head[3],
            readOnly: flags[0], poisoned: flags[1], publishedLsn: tail[0], durableFrontier: tail[1],
            cutLsn: tail[2], nextLsn: tail[3], manifestGen: tail[4], activeLogSeq: tail[5],
            liveBytes: tail[6], dirtySubscriptions: tail[7]
        )
    }

    /// Poll dirty live subscriptions and handle status flags via OP-POLL.
    public func poll() async throws -> AlienDBPollResult {
        let items = try exec(.poll, nil, count: 4)
        return AlienDBPollResult(
            dirtyIds: try items[0].values(\.asInt),
            poisoned: try items.bool(1),
            readOnly: try items.bool(2),
            rebuildFencePending: try items.bool(3)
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

    /// Run a durable sync request.
    private func sync(_ op: AlienDBOpcode, _ body: [AlienDBValue], count: Int) throws -> [AlienDBValue] {
        try exec(op, body, count: count, via: adm_db_sync_step_durable)
    }

    private func bindSyncGroup(_ op: AlienDBOpcode, _ groupId: Int64, _ freeBytes: Int64?) throws -> AlienDBSyncBindResult {
        let items = try sync(op, [.int(groupId), .int(freeBytes ?? sampleFreeBytesInt64())], count: 4)
        return AlienDBSyncBindResult(
            groupId: try items.int(0),
            lsn: try items.int(1),
            flushBeforePublish: try items.bool(3)
        )
    }

    /// Start or resume a CRDT requester sync pass via OP-SYNC-PASS.
    public func syncPass(
        peerId: String,
        passId: Int64,
        budgetRoundTrips: Int64 = 16
    ) async throws -> AlienDBSyncPassStep {
        try passStep(sync(.syncPass, [.string(peerId), .int(passId), .int(budgetRoundTrips)], count: 6))
    }

    /// The requester's view of a sync answer.
    private func passStep(_ items: [AlienDBValue]) throws -> AlienDBSyncPassStep {
        AlienDBSyncPassStep(
            kind: try items.int(0),
            wire: items[1].asBytes,
            clockSkew: try items.bool(2),
            stageLsn: try items.int(3)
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
        try stepValues(role, peerId, wire, physicalTimeMs, maxRespRows, freeBytes)
    }

    /// Run one durable sync step for either role and return the 6 values of its answer.
    private func stepValues(
        _ role: Int64, _ peerId: String, _ wire: Data, _ physicalTimeMs: Int64, _ maxRespRows: Int64, _ freeBytes: Int64?
    ) throws -> [AlienDBValue] {
        try sync(.syncStep, [
            .int(role), .string(peerId), .bytes(wire), .int(physicalTimeMs), .int(maxRespRows),
            .int(freeBytes ?? sampleFreeBytesInt64()),
        ], count: 6)
    }

    /// Execute responder-role CRDT sync step (role=0) with durable merge persistence.
    public func syncStepRespond(
        peerId: String,
        wire: Data,
        physicalTimeMs: Int64,
        maxRespRows: Int64 = 256,
        freeBytes: Int64? = nil
    ) async throws -> AlienDBSyncRespondResult {
        let items = try stepValues(0, peerId, wire, physicalTimeMs, maxRespRows, freeBytes)
        return AlienDBSyncRespondResult(
            responseWire: items[0].asBytes,
            changed: try items.bool(1),
            clockSkew: try items.bool(2),
            stageLsn: try items.int(3)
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
        try passStep(stepValues(1, peerId, wire, physicalTimeMs, maxRespRows, freeBytes))
    }

    /// Abort an in-progress CRDT sync pass with peerId via OP-SYNC-ABORT; returns remaining active passes.
    public func syncAbort(peerId: String) async throws -> Int64 {
        try exec(.syncAbort, [.string(peerId)], count: 1).int(0)
    }

    /// Synchronous actor-isolated close helper (no suspension points; safe against actor reentrancy).
    private func closeSync() throws {
        defer {
            durabilityHub.observers.finishAll()
            liveObservers.finishAll()
            _ = bridgeEmitter.drainCoalescedHints()
        }
        if let h = handleBox.take(\.handle) {
            try check(adm_db_close(h), reportLoss: true)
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
        try check(adm_db_destroy(shell(for: name), name))
    }

    /// Detect the platform durability class for the configured storage root.
    public func detectDurabilityClass() async throws -> AlienDBDurabilityClass {
        AlienDBDurabilityClass(rawCode: try scalar { adm_shell_detect_class(try ensureShell(), $0) })
    }

    /// Query available free space bytes for the configured storage root.
    public func freeSpaceBytes() async throws -> UInt64 {
        try scalar { adm_shell_free_space(try ensureShell(), $0) }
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
        liveObservers.stream(
            newest: 1, tag: queryTag, ended: isShutdown || (try? AlienDBBridgeEmitter.validateQueryTag(queryTag)) == nil)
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
        // Destroy the shell even after a failed close, whose error comes first. Any error but LOCKED frees the shell.
        let closed = Result { try closeSync() }
        let destroyed = handleBox.take(\.shell).map { adm_shell_destroy($0) }
        responseBuffer.removeAll(keepingCapacity: false)
        try closed.get()
        try check(destroyed ?? 0)
    }
}
