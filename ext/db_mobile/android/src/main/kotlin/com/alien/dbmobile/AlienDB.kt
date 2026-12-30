package com.alien.dbmobile

import android.content.Context
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.channels.BufferOverflow
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.Buffer
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.CharacterCodingException
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.Semaphore
import java.util.concurrent.atomic.AtomicInteger

/** Status codes matching C AdmStatus in ext/db_mobile/core/adm_core.h. */
enum class AlienDBStatus(val code: Int) {
    OK(0),
    BAD_ARG(-1),
    BAD_RECORD(-2),
    NOT_FOUND(-3),
    EXISTS(-4),
    LOCKED(-5),
    CORRUPT(-6),
    PERSIST_FAILED(-7),
    DURABILITY_UNAVAILABLE(-8),
    DURABILITY_DEGRADED(-9),
    QUOTA_FULL(-10),
    CAPACITY_EXCEEDED(-11),
    UNSUPPORTED_PLATFORM(-12),
    POISONED(-13),
    UNKNOWN_OUTCOME(-14),
    DURABILITY_LOST(-15),
    IO(-16),
    NOT_OPEN(-100),
    ALREADY_OPEN(-101),
    INDEX_UNAVAILABLE(-102),
    /** The engine refused the request with a status that has no name here; see [AlienDBException.engineStatus]. */
    UNKNOWN_STATUS(-103),
    UNSUPPORTED_PROFILE(-17),
    AUTH_FAILED(-18),
    WRONG_KEY(-19),
    BUSY(-20),
    UNMAP_FAILED(-21);

    companion object {
        fun fromCode(code: Int): AlienDBStatus =
            entries.firstOrNull { it.code == code } ?: IO
    }
}

/** Typed exception thrown by AlienDB operations on non-OK native status or validation failures. */
class AlienDBException(
    val status: AlienDBStatus,
    message: String = "AlienDB error: ${status.name} (${status.code})"
) : Exception(message) {
    /** The ADMR status of a request that the engine refused, or 0. No default parameter: apps call the constructor. */
    var engineStatus: Int = 0
        private set

    internal constructor(status: AlienDBStatus, message: String, engineStatus: Int) : this(status, message) {
        this.engineStatus = engineStatus
    }
}

private fun fail(status: AlienDBStatus, message: String): Nothing = throw AlienDBException(status, message)
private fun badArg(message: String): Nothing = fail(AlienDBStatus.BAD_ARG, message)
private fun badRecord(message: String): Nothing = fail(AlienDBStatus.BAD_RECORD, message)

/** Check in turn that each value fits in 61 bits. */
private fun checkSigned61(vararg values: Long) = values.forEach { AlienDB.validateSigned61(it) }

/** The error of a native status, with the default message unless `detail` is given. */
private fun statusError(code: Int, detail: String? = null) =
    AlienDBStatus.fromCode(code).let { if (detail == null) AlienDBException(it) else AlienDBException(it, detail) }

/** Throw the [statusError] of a native status that is not OK. */
private inline fun checkStatus(code: Int, detail: () -> String? = { null }) {
    if (code != AlienDBStatus.OK.code) throw statusError(code, detail())
}

/** Database durability mode selected at creation time. */
enum class AlienDBDurabilityMode(val code: Int) {
    NONE(0),
    NORMAL(1),
    FULL(2)
}

/** Platform durability class reported by the native storage adapter. */
enum class AlienDBDurabilityClass(val code: Int) {
    NONE(0),
    TERMINATION_SAFE(1),
    POWER_SAFE(2);

    companion object {
        fun fromCode(code: Int): AlienDBDurabilityClass =
            entries.firstOrNull { it.code == code } ?: NONE
    }
}

/** Per-open POSIX mmap override matching AdmOpenOpts.mmap_override in adm_core.h. */
enum class MmapOverride(val code: Int) {
    SHELL_DEFAULT(0),
    FORCE_ON(1),
    FORCE_OFF(2)
}

/** Weighted text field specification inside a SearchDef. */
data class SearchField(
    val colIndex: Long,
    val weight: Double
)

/** Pre-replay BM25 SearchDef matching OP-OPEN-DEFS ([tid, defVer, [[colIdx, weight], ...], hasRank, rankCol, rankDesc]). */
data class SearchDef(
    val tableId: Long,
    val defVersion: Long = 1L,
    val fields: List<SearchField>,
    val hasRank: Boolean = false,
    val rankCol: Long = 0L,
    val rankDesc: Boolean = false
) {
    /** Validate and convert to canonical OP-OPEN-DEFS ADMP value list. */
    fun toAdmq(): AdmqValue {
        checkSigned61(tableId, defVersion, rankCol)
        if (tableId < 1L || defVersion < 1L || fields.size !in 1..MAX_FIELDS || (hasRank && rankCol < 0L))
            badArg("invalid SearchDef parameters")
        val seenCols = HashSet<Long>(fields.size)
        val fieldVals = fields.map { f ->
            AlienDB.validateSigned61(f.colIndex)
            // A range holds no NaN and no infinity.
            if (f.colIndex < 0L || f.weight !in 0.0..MAX_FIELD_WEIGHT || !seenCols.add(f.colIndex))
                badArg("invalid or duplicate SearchField")
            admqList(f.colIndex, f.weight)
        }
        return admqList(tableId, defVersion, fieldVals, hasRank, rankCol, rankDesc)
    }

    companion object {
        const val MAX_FIELDS: Int = AdmpWire.MAX_SEARCH_FIELDS
        const val MAX_FIELD_WEIGHT: Double = AdmpWire.MAX_FIELD_WEIGHT

        /** Encode SearchDefs into raw ADMP MvList bytes for AdmOpenOpts.open_defs_mv. */
        fun encodeOpenDefs(defs: List<SearchDef>): ByteArray {
            if (defs.isEmpty()) return ByteArray(0)
            if (defs.size > AdmqValue.MAX_LIST_ITEMS) badArg("searchDefs exceeds ${AdmqValue.MAX_LIST_ITEMS} items: ${defs.size}")
            val seenTables = HashSet<Long>(defs.size)
            return AdmqValue.encodeBody(admq(defs.map { sd ->
                if (!seenTables.add(sd.tableId)) badArg("duplicate tableId in searchDefs: ${sd.tableId}")
                sd.toAdmq()
            }))
        }
    }
}

/** Per-open ADMS verification policy matching AdmOpenOptsV2.open_verify in adm_core.h. */
enum class OpenVerify(val code: Int) {
    DEFAULT(0),
    FULL(1),
    LAZY_BLOCK(2),
    RESCUE(3)
}

/** Per-open or runtime ADMS segment format matching AdmOpenOptsV2.seg_format_override / adm_db_set_seg_format. */
enum class SegFormat(val code: Int) {
    DEFAULT(0),
    V1(1),
    V2(2)
}

/**
 * Typed options for opening a database via nativeOpenWithOpts2 / adm_db_open_with_opts2.
 * Note: A corrupt/unsupported-profile open after downgrading from ADMS v2 MUST fail closed and
 * MUST NEVER trigger automatic database recreation.
 */
data class OpenOptions(
    val requireWritable: Boolean = true,
    val mmapOverride: MmapOverride = MmapOverride.SHELL_DEFAULT,
    val searchDefs: List<SearchDef> = emptyList(),
    val openVerify: OpenVerify = OpenVerify.DEFAULT,
    val segFormat: SegFormat = SegFormat.DEFAULT
)

/** Result returned by AlienDB.loadVectorIndex(...) (OP-MAINTAIN action 26). */
data class AlienDBVectorLoadResult(
    val liveCount: Long,
    val shardCount: Long
)

/** Result metadata returned when opening a database handle. */
data class AlienDBOpenResult(
    val writable: Boolean,
    val durabilityDegraded: Boolean,
    val manifestGeneration: Long = 0L
)

/** Result metadata returned from a sealed sync pass or step. */
data class AlienDBSealedSyncResult(
    val outEnvelope: ByteArray,
    val kindOrChanged: Int,
    val clockSkew: Boolean
)

/** Opt-in ADME v1 sealing key configuration for Android/Kotlin callers. Call wipe() when done. */
class SealConfig(
    val dbId: ByteArray,
    val dekAtRest: ByteArray,
    val groupId: Long = 0L,
    val dekSync: ByteArray? = null,
    val minGeneration: Long = 0L
) {
    /** Zeroize all key byte arrays held by this configuration. */
    fun wipe() = listOfNotNull(dbId, dekAtRest, dekSync).forEach { it.fill(0) }
}

/** Event emitted when a flush fails for already-appended frames in normal or full durability mode. */
data class AlienDBDurabilityLossEvent(
    val fromLsn: Long,
    val toLsn: Long
)

/** Coalesced live-query invalidation hint for AlienTouch touch.bridge.db.v1 (zero result payloads). */
data class AlienDBLiveHint(
    val storeId: String,
    val queryTag: String,
    val generation: Long
)

/** ADMQ v1 value tree with signed 61-bit Long range checks and finite Double canonicalization. */
sealed class AdmqValue {
    data object Null : AdmqValue()
    data class BoolVal(val value: Boolean) : AdmqValue()
    data class IntVal(val value: Long) : AdmqValue()
    data class DoubleVal(val value: Double) : AdmqValue()
    data class StringVal(val value: String) : AdmqValue()
    data class BytesVal(val value: ByteArray) : AdmqValue()
    data class ListVal(val items: List<AdmqValue>) : AdmqValue()

    companion object {
        const val MAX_DEPTH: Int = AdmpWire.MAX_DEPTH
        const val MAX_LIST_ITEMS: Int = AdmpWire.MAX_LIST_ITEMS

        /** Encode one raw ADMP v1 value body (without ADMQ framing, e.g. for AdmOpenOpts.open_defs_mv). */
        fun encodeBody(body: AdmqValue): ByteArray = encode(body, null)

        /** Encode one ADMQ v1 request envelope with CRC32C trailer. */
        fun encodeRequest(opCode: Int, body: AdmqValue): ByteArray = encode(body, opCode)

        private fun encode(body: AdmqValue, op: Int?): ByteArray {
            val out = AdmpOutput()
            if (op != null) out.write(ByteArray(AdmpWire.HEADER_BYTES))
            out.encodeValue(body, 1)
            return if (op == null) out.toByteArray() else out.frame(op)
        }

        private fun AdmpOutput.encodeValue(v: AdmqValue, depth: Int) {
            if (depth > MAX_DEPTH) badArg("ADMQ nesting exceeds depth $MAX_DEPTH")
            when (v) {
                Null -> writeTag(AdmpWire.TAG_NULL)
                is BoolVal -> writeTag(if (v.value) AdmpWire.TAG_TRUE else AdmpWire.TAG_FALSE)
                is IntVal -> writeScalar(AdmpWire.TAG_INT, AlienDB.validateSigned61(v.value))
                is DoubleVal -> {
                    if (!v.value.isFinite()) badArg("ADMQ requires finite f64 values")
                    writeScalar(AdmpWire.TAG_REAL, if (v.value == 0.0) 0L else v.value.toRawBits())
                }
                is StringVal -> {
                    checkLength("string", v.value.length)
                    // toByteArray() stores "?" for half a surrogate pair, as in a cut emoji.
                    val utf8 = try {
                        v.value.encodeToByteArray(throwOnInvalidSequence = true)
                    } catch (_: CharacterCodingException) {
                        badArg("ADMQ invalid UTF-16")
                    }
                    writeSized(AdmpWire.TAG_STRING, "string", utf8.size, utf8)
                }
                is BytesVal -> writeSized(AdmpWire.TAG_BYTES, "bytes", v.value.size, v.value)
                is ListVal -> {
                    if (v.items.size > MAX_LIST_ITEMS) badArg("ADMQ list exceeds $MAX_LIST_ITEMS items")
                    writeSized(AdmpWire.TAG_LIST, "list", v.items.size)
                    for (item in v.items) encodeValue(item, depth + 1)
                }
            }
        }

        internal fun crc32c(data: ByteArray, offset: Int, length: Int): Int {
            val table = AdmpWire.crcNibbles
            var crc = -1
            for (i in offset until (offset + length)) {
                crc = crc xor (data[i].toInt() and 0xFF)
                repeat(2) { crc = (crc ushr 4) xor table[crc and 15] }
            }
            return crc.inv()
        }
    }
}

private fun littleEndian(bytes: ByteArray) =
    ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)

/** Reuse one scratch word for all little-endian scalars in a request, whose body has `remaining` bytes left. */
private class AdmpOutput : ByteArrayOutputStream(64) {
    private var remaining = AlienDB.MAX_REQUEST_BYTES - AdmpWire.HEADER_BYTES - Int.SIZE_BYTES
    private val word = littleEndian(ByteArray(Long.SIZE_BYTES))

    /** The body budget already reserves space for the length and CRC in the frame. */
    fun frame(op: Int): ByteArray {
        val bytes = buf.copyOf(count + Int.SIZE_BYTES)
        littleEndian(bytes).putInt(AdmpWire.REQUEST_MAGIC).putInt(AdmpWire.VERSION).putInt(bytes.size).putInt(op)
            .putInt(count, AdmqValue.crc32c(bytes, 0, count))
        return bytes
    }

    fun writeTag(tag: Int, size: Int = 1) {
        if (size > remaining) badArg("ADMQ body exceeds 16 MiB request size budget")
        remaining -= size
        write(tag)
    }

    fun writeScalar(tag: Int, value: Long) {
        writeTag(tag, 1 + Long.SIZE_BYTES)
        write(word.putLong(0, value).array())
    }

    /** Refuse a value whose `count` bytes or items can't fit behind its tag and its length. */
    fun checkLength(kind: String, count: Int) {
        if (count > remaining - 1 - Int.SIZE_BYTES) badArg("ADMQ $kind exceeds remaining request size budget")
    }

    fun writeSized(tag: Int, kind: String, count: Int, bytes: ByteArray? = null) {
        checkLength(kind, count)
        writeTag(tag, 1 + Int.SIZE_BYTES + (bytes?.size ?: 0))
        write(word.putInt(0, count).array(), 0, Int.SIZE_BYTES)
        if (bytes != null) write(bytes)
    }
}

// BEGIN GENERATED ADMP DECLARATIONS
// Generated by tests/db_mobile/host/gen_kotlin_admp.aln.

/** ADMQ v1 operation codes matching lib/db_mobile/proto.aln. */
object AlienDBOp {
    const val STATS: Int = 7
    const val POLL: Int = 8
    const val LOAD_CHUNK: Int = 9
    const val OPEN_DEFS: Int = 10
    const val WRITE: Int = 16
    const val NEW_ID: Int = 17
    const val GET: Int = 18
    const val QUERY: Int = 19
    const val SEARCH: Int = 20
    const val VECTOR_SEARCH: Int = 21
    const val SYNC_CREATE_GROUP: Int = 48
    const val SYNC_JOIN: Int = 49
    const val SYNC_PASS: Int = 50
    const val SYNC_STEP: Int = 51
    const val SYNC_ABORT: Int = 52
    const val MAINTAIN: Int = 70
}

private object AdmpWire {
    const val REQUEST_MAGIC: Int = 1364018241
    const val RESPONSE_MAGIC: Int = 1380795457
    const val VERSION: Int = 1
    const val HEADER_BYTES: Int = 16
    const val MIN_MESSAGE_BYTES: Int = 21
    const val MAX_DEPTH: Int = 8
    const val MAX_LIST_ITEMS: Int = 65536
    const val MAX_REQUEST_BYTES: Int = 16777216
    const val MAX_RESPONSE_BYTES: Int = 4194304
    const val FIRST_REPORT_OP: Int = 64
    const val LAST_REPORT_OP: Int = 69
    const val OK: Int = 0
    const val MAX_SEARCH_FIELDS: Int = 16
    const val TAG_NULL: Int = 0
    const val TAG_FALSE: Int = 1
    const val TAG_TRUE: Int = 2
    const val TAG_INT: Int = 3
    const val TAG_REAL: Int = 4
    const val TAG_STRING: Int = 5
    const val TAG_BYTES: Int = 6
    const val TAG_LIST: Int = 7
    const val MIN_SIGNED_61: Long = -1152921504606846976L
    const val MAX_SIGNED_61: Long = 1152921504606846975L
    const val MAX_FIELD_WEIGHT: Double = 1000.0
    const val NAME_CHARS: String = "-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz"

    val crcNibbles = intArrayOf(
        0, 274646895, 549293790, 820201905,
        1098587580, 1361435347, 1640403810, 1905808397,
        -2097792136, -1834419177, -1572096602, -1307217207,
        -1014159676, -741088853, -483350502, -210866315,
    )

    fun mapStatus(status: Int): AlienDBStatus = when (status) {
        1, 907 -> AlienDBStatus.CAPACITY_EXCEEDED
        110 -> AlienDBStatus.QUOTA_FULL
        115 -> AlienDBStatus.UNSUPPORTED_PROFILE
        901 -> AlienDBStatus.BAD_ARG
        902 -> AlienDBStatus.NOT_OPEN
        903 -> AlienDBStatus.ALREADY_OPEN
        904 -> AlienDBStatus.UNSUPPORTED_PLATFORM
        905 -> AlienDBStatus.DURABILITY_UNAVAILABLE
        906 -> AlienDBStatus.DURABILITY_DEGRADED
        908 -> AlienDBStatus.INDEX_UNAVAILABLE
        909 -> AlienDBStatus.POISONED
        911 -> AlienDBStatus.EXISTS
        912 -> AlienDBStatus.NOT_FOUND
        913 -> AlienDBStatus.BUSY
        914 -> AlienDBStatus.CORRUPT
        else -> AlienDBStatus.UNKNOWN_STATUS
    }
}
// END GENERATED ADMP DECLARATIONS

/** The request value of a Kotlin value: null, a scalar, bytes, a write operation, or a list of such values. */
private fun admq(value: Any?): AdmqValue = when (value) {
    is AdmqValue -> value
    is Long -> AdmqValue.IntVal(value)
    null -> AdmqValue.Null
    is Boolean -> AdmqValue.BoolVal(value)
    is Double -> AdmqValue.DoubleVal(value)
    is String -> AdmqValue.StringVal(value)
    is ByteArray -> AdmqValue.BytesVal(value)
    is AlienDBWriteOp -> value.toAdmq()
    else -> AdmqValue.ListVal((value as List<*>).map(::admq))
}
private fun admqList(vararg values: Any?): AdmqValue = AdmqValue.ListVal(values.map(::admq))

/** Decoded ADMR v1 value tree. */
sealed class AdmrValue {
    data object Null : AdmrValue()
    data class BoolVal(val value: Boolean) : AdmrValue()
    data class IntVal(val value: Long) : AdmrValue()
    data class DoubleVal(val value: Double) : AdmrValue()
    data class StringVal(val value: String) : AdmrValue()
    data class BytesVal(val value: ByteArray) : AdmrValue()
    data class ListVal(val items: List<AdmrValue>) : AdmrValue()

    fun asInt(): Long? = (this as? IntVal)?.value
    fun asBool(): Boolean? = (this as? BoolVal)?.value
    fun asDouble(): Double? = (this as? DoubleVal)?.value
    fun asString(): String? = (this as? StringVal)?.value
    fun asBytes(): ByteArray? = (this as? BytesVal)?.value
    fun asList(): List<AdmrValue>? = (this as? ListVal)?.items
}

/** One value of an answer. A missing or mistyped one reads as 0 or false, unless a `name` says that it is required. */
private fun List<AdmrValue>.long(at: Int) = getOrNull(at)?.asInt() ?: 0L
private fun List<AdmrValue>.flag(at: Int) = getOrNull(at)?.asBool() ?: false
private fun <T : Any> List<AdmrValue>.field(at: Int, name: String, get: (AdmrValue) -> T?): T =
    getOrNull(at)?.let(get) ?: badRecord("invalid $name")
private fun List<AdmrValue>.long(at: Int, name: String) = field(at, name, AdmrValue::asInt)
private fun List<AdmrValue>.list(at: Int, name: String) = field(at, name, AdmrValue::asList)

/** One row stored in an AlienDB Mobile table. */
data class AlienDBRow(
    val pk: Long,
    val values: List<AdmrValue>
)

/** Column patch for an AlienDBWriteOp.Update mutation. */
data class AlienDBColumnPatch(
    val colIndex: Long,
    val value: AdmqValue
)

/** Typed write operation for AlienDB.write(...). */
sealed class AlienDBWriteOp {
    data class Insert(val tableId: Long, val pk: Long, val values: List<AdmqValue>) : AlienDBWriteOp()
    data class Upsert(val tableId: Long, val pk: Long, val values: List<AdmqValue>) : AlienDBWriteOp()
    data class Update(val tableId: Long, val pk: Long, val patches: List<AlienDBColumnPatch>) : AlienDBWriteOp()
    data class Delete(val tableId: Long, val pk: Long) : AlienDBWriteOp()

    fun toAdmq(): AdmqValue = when (this) {
        is Insert -> admqList(1L, tableId, admqList(pk, values))
        is Upsert -> admqList(2L, tableId, admqList(pk, values))
        is Update -> admqList(3L, tableId, pk, patches.map { admqList(it.colIndex, it.value) })
        is Delete -> admqList(4L, tableId, pk)
    }
}

/** Result returned by AlienDB.write(...). */
data class AlienDBWriteResult(
    val publishedLsn: Long,
    val durableFrontier: Long,
    val dirtySubscriptionIds: List<Long>
)

/** Result returned by AlienDB.query(...). */
data class AlienDBQueryResult(
    val handleId: Long,
    val lsn: Long,
    val rows: List<AlienDBRow>,
    val hasMore: Boolean,
    val nextPk: Long,
    val workCharged: Long,
    val heapCharged: Long,
    val rawBody: List<AdmrValue>
)

/** Ranked BM25 search hit. */
data class AlienDBSearchHit(
    val pk: Long,
    val score: Double
)

/** Result returned by AlienDB.search(...). */
data class AlienDBSearchResult(
    val handleId: Long,
    val lsn: Long,
    val hits: List<AlienDBSearchHit>,
    val pks: List<Long>,
    val cacheHit: Boolean,
    val indexGen: Long
)

/** Vector or hybrid RRF search hit. */
data class AlienDBVectorHit(
    val pk: Long,
    val score: Double
)

/** Engine and handle counters returned by AlienDB.stats(). */
data class AlienDBStats(
    val phase: Long,
    val profile: Long,
    val durMode: Long,
    val durClass: Long,
    val readOnly: Boolean,
    val poisoned: Boolean,
    val publishedLsn: Long,
    val durableFrontier: Long,
    val cutLsn: Long,
    val nextLsn: Long,
    val manifestGen: Long,
    val activeLogSeq: Long,
    val liveBytes: Long,
    val dirtySubscriptions: Long
)

/** Result returned by AlienDB.poll(). */
data class AlienDBPollResult(
    val dirtyIds: List<Long>,
    val poisoned: Boolean,
    val readOnly: Boolean,
    val rebuildFencePending: Boolean
)

/** Result returned by AlienDB.maintainCheckpoint(). */
data class AlienDBCheckpointResult(
    val obsoleteFiles: List<String>
)

/** Result returned by AlienDB.syncCreateGroup(...) and AlienDB.syncJoin(...). */
data class AlienDBSyncBindResult(
    val groupId: Long,
    val lsn: Long,
    val flushBeforePublish: Boolean
)

/** Requester step result returned by AlienDB.syncPass(...) or requester syncStep(...). */
data class AlienDBSyncPassStep(
    val kind: Long,
    val wire: ByteArray?,
    val clockSkew: Boolean,
    val stageLsn: Long
)

/** Responder step result returned by responder-role syncStep(...). */
data class AlienDBSyncRespondResult(
    val responseWire: ByteArray?,
    val changed: Boolean,
    val clockSkew: Boolean,
    val stageLsn: Long
)

/** Pure Kotlin ADMR v1 response decoder with magic, version, length, and CRC32C checks. */
object AdmrCodec {
    data class DecodedResponse(val status: Int, val body: AdmrValue)

    fun decodeResponse(data: ByteArray): DecodedResponse {
        if (data.size !in AdmpWire.MIN_MESSAGE_BYTES..AlienDB.MAX_RESPONSE_BYTES)
            badRecord("ADMR length out of range: ${data.size}")
        val wire = littleEndian(data)
        if (wire.int != AdmpWire.RESPONSE_MAGIC) badRecord("ADMR bad magic")
        if (wire.int != AdmpWire.VERSION || wire.int != data.size) badRecord("ADMR bad version or total length")
        val end = data.size - Int.SIZE_BYTES
        if (wire.getInt(end) != AdmqValue.crc32c(data, 0, end)) badRecord("ADMR CRC32C mismatch")
        (wire as Buffer).limit(end)
        val status = wire.int
        val body = wire.decodeValue(1)
        if (wire.hasRemaining()) badRecord("ADMR trailing bytes")
        return DecodedResponse(status, body)
    }

    fun decodeOkBody(data: ByteArray): AdmrValue {
        val (code, body) = decodeResponse(data)
        if (code == AdmpWire.OK) return body
        val status = AdmpWire.mapStatus(code)
        val text = body.asString() ?: "ADMR error status $code"
        throw AlienDBException(status, if (status == AlienDBStatus.UNKNOWN_STATUS) "$text (engine status $code)" else text, code)
    }

    /** This buffer itself, once it is known to hold `size` more bytes. */
    private fun ByteBuffer.readable(size: Int, what: String) =
        also { if (size !in 0..remaining()) badRecord("ADMR truncated$what") }

    private fun ByteBuffer.readLength(what: String) = readable(Int.SIZE_BYTES, " $what len").int

    /** Step over a length-prefixed value and give its checked bounds to the reader. */
    private inline fun <T> ByteBuffer.readBlob(kind: String, read: (ByteArray, Int, Int) -> T): T {
        val count = readLength(kind)
        val start = readable(count, " $kind").position()
        (this as Buffer).position(start + count)
        return read(array(), start, start + count)
    }

    private fun ByteBuffer.decodeValue(depth: Int): AdmrValue {
        if (depth > AdmpWire.MAX_DEPTH) badRecord("ADMR nesting too deep")
        val tag = readable(1, "").get().toInt() and 0xFF
        return when (tag) {
            AdmpWire.TAG_NULL -> AdmrValue.Null
            AdmpWire.TAG_FALSE, AdmpWire.TAG_TRUE -> AdmrValue.BoolVal(tag == AdmpWire.TAG_TRUE)
            AdmpWire.TAG_INT -> AdmrValue.IntVal(AlienDB.validateSigned61(readable(Long.SIZE_BYTES, " int").long))
            AdmpWire.TAG_REAL -> {
                val d = readable(Long.SIZE_BYTES, " f64").double
                if (!d.isFinite()) badRecord("ADMR non-finite f64")
                AdmrValue.DoubleVal(d)
            }
            AdmpWire.TAG_STRING -> try {
                readBlob("str") { bytes, start, end ->
                    AdmrValue.StringVal(bytes.decodeToString(start, end, throwOnInvalidSequence = true))
                }
            } catch (_: CharacterCodingException) {
                badRecord("ADMR invalid UTF-8")
            }
            AdmpWire.TAG_BYTES ->
                readBlob("bytes") { bytes, start, end -> AdmrValue.BytesVal(bytes.copyOfRange(start, end)) }
            AdmpWire.TAG_LIST -> {
                val count = readLength("list")
                if (count !in 0..AdmpWire.MAX_LIST_ITEMS || count > remaining()) badRecord("ADMR invalid list count")
                AdmrValue.ListVal(List(count) { decodeValue(depth + 1) })
            }
            else -> badRecord("ADMR unknown tag $tag")
        }
    }
}

/** The fields of an OK answer, keeping its type and arity diagnostics distinct. */
private fun ByteArray.answer(operation: String, size: Int? = null, arityLabel: String = operation) =
    AdmrCodec.decodeOkBody(this).fields("$operation response", size, arityLabel)

private fun AdmrValue.fields(label: String, size: Int?, arityLabel: String = label) =
    (asList() ?: badRecord("invalid $label")).also {
        if (size != null && it.size != size) badRecord("invalid $arityLabel arity")
    }

private fun AdmrValue.row() = fields("row", 2).let { AlienDBRow(it.long(0, "row pk"), it.list(1, "row vals")) }

/** The [pk, score] pairs of a search. */
private fun <T> List<AdmrValue>.hits(label: String, make: (Long, Double) -> T): List<T> = map { hit ->
    val pair = hit.fields(label, 2)
    make(pair.long(0, "$label pk"), pair.field(1, "$label score", AdmrValue::asDouble))
}

private fun AdmrValue.longList() = typedList("int", AdmrValue::asInt)
private inline fun <T : Any> AdmrValue.typedList(type: String, get: (AdmrValue) -> T?): List<T> =
    (asList() ?: badRecord("expected $type list")).map { get(it) ?: badRecord("expected $type") }

/** Low-level JNI declarations bound to ext/db_mobile/android/adm_jni.aln. */
internal object AlienDBNative {
    init {
        System.loadLibrary("aliendb_mobile")
    }

    @JvmStatic
    external fun nativeShellCreate(
        rootDir: String,
        containerDir: String,
        processBudgetBytes: Long,
        maxOpenSlots: Int,
        outStatus: IntArray
    ): Long

    @JvmStatic
    external fun nativeShellDestroy(shellHandle: Long): Int

    @JvmStatic
    external fun nativeSetMmapEnabled(shellHandle: Long, enabled: Boolean): Int

    @JvmStatic
    external fun nativeMmapEnabled(shellHandle: Long): Boolean

    @JvmStatic
    external fun nativeDbCreate(
        shellHandle: Long,
        dbName: String,
        durMode: Int,
        heapBudgetBytes: Long,
        createReq: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbCreateSealed(
        shellHandle: Long,
        dbName: String,
        durMode: Int,
        heapBudgetBytes: Long,
        dbId: ByteArray,
        dekAtRest: ByteArray,
        groupId: Long,
        dekSync: ByteArray?,
        createReq: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbOpen(
        shellHandle: Long,
        dbName: String,
        requireWritable: Boolean,
        outFlags: IntArray
    ): Long

    @JvmStatic
    external fun nativeOpenWithOpts2(
        shellHandle: Long,
        dbName: String,
        requireWritable: Boolean,
        mmapOverride: Int,
        openVerify: Int,
        segFormat: Int,
        searchDefsAdmq: ByteArray?,
        outFlags: IntArray
    ): Long

    @JvmStatic
    external fun nativeSetSegFormat(dbHandle: Long, segFormat: Int): Int

    @JvmStatic
    external fun nativeRequestCheckpointCancel(dbHandle: Long)

    @JvmStatic
    external fun nativeMappedSegmentCount(dbHandle: Long): Int

    @JvmStatic
    external fun nativeDbOpenSealed(
        shellHandle: Long,
        dbName: String,
        requireWritable: Boolean,
        dbId: ByteArray,
        dekAtRest: ByteArray,
        groupId: Long,
        dekSync: ByteArray?,
        minGeneration: Long,
        outFlags: IntArray
    ): Long

    @JvmStatic
    external fun nativeDbManifestGeneration(
        dbHandle: Long,
        outGen: LongArray
    ): Int

    @JvmStatic
    external fun nativeDbSyncSeal(
        dbHandle: Long,
        direction: Int,
        rawAdmc: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbSyncOpen(
        dbHandle: Long,
        expectedDir: Int,
        sealedEnv: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbSyncPassSealed(
        dbHandle: Long,
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long,
        outMeta: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbSyncStepSealed(
        dbHandle: Long,
        role: Int,
        peerId: String,
        inSealedEnv: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long,
        outMeta: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbExecRaw(
        dbHandle: Long,
        reqBytes: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbWriteRaw(
        dbHandle: Long,
        reqBytes: ByteArray,
        explicitFlush: Boolean,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbFlush(
        dbHandle: Long,
        outFlushedLsn: LongArray
    ): Int

    @JvmStatic
    external fun nativeDbMaintainCheckpoint(
        dbHandle: Long,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbSyncStepDurable(
        dbHandle: Long,
        reqBytes: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeRandomBytes(length: Int): ByteArray?

    @JvmStatic
    external fun nativePollDurabilityLoss(dbHandle: Long, outRange: LongArray): Int

    @JvmStatic
    external fun nativeDbCloseWithLoss(dbHandle: Long, outLossRange: LongArray): Int

    @JvmStatic
    external fun nativeDbDestroy(shellHandle: Long, dbName: String): Int

    @JvmStatic
    external fun nativeProfileLevel(shellHandle: Long): Int

    @JvmStatic
    external fun nativeValidateBridgeStoreId(storeId: String): Int

    @JvmStatic
    external fun nativeEmitLiveHint(storeId: String, queryTag: String, generation: Long): Int

    @JvmStatic
    external fun nativeDetectDurabilityClass(shellHandle: Long, outClass: IntArray): Int

    @JvmStatic
    external fun nativeFreeSpaceBytes(shellHandle: Long, outBytes: LongArray): Int
}

/**
 * Thread-confined Android Kotlin wrapper for AlienDB Mobile.
 *
 * A single-thread CoroutineDispatcher owns the native AdmDbHandle so every JNI call executes
 * on the same OS thread. The storage root is computed directly under <Context.dataDir>/no_backup/
 * without calling Context.getNoBackupFilesDir() so no directory is created before database creation.
 */
class AlienDB private constructor(
    private val rootDir: File,
    private val containerDir: File,
    private val processBudgetBytes: Long,
    private val maxOpenSlots: Int
) : AutoCloseable {

    @Volatile
    private var dbThread: Thread? = null
    private val dbExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "AlienDB-Mobile").apply {
            isDaemon = true
            dbThread = this
        }
    }
    private val dbDispatcher = dbExecutor.asCoroutineDispatcher()

    private val lifecycleState = AtomicInteger(STATE_OPEN)
    /** Completes when the only teardown has ended. [teardownError] is final from then on. */
    private val teardownEnd = Job()
    @Volatile
    private var teardownError: Throwable? = null
    private var shellHandle = 0L
    @Volatile
    private var dbHandle = 0L
    private var hasOpenHandle = false
    private val liveGenerations = HashMap<String, Long>()
    private val subscribersLock = Any()
    /** The channel of each observer and its query tag, which is empty for an observer of losses. */
    private val liveSubscribers = LinkedHashMap<SendChannel<AlienDBLiveHint>, String>()
    private val durabilitySubscribers = LinkedHashMap<SendChannel<AlienDBDurabilityLossEvent>, String>()

    companion object {
        const val BRIDGE_KIND_DB: String = "touch.bridge.db.v1"
        const val STORAGE_NO_BACKUP_DIR: String = "no_backup"
        const val STORAGE_ROOT_DIR: String = "AlienDB-Mobile-v1"
        const val MAX_REQUEST_BYTES: Int = AdmpWire.MAX_REQUEST_BYTES
        const val MAX_RESPONSE_BYTES: Int = AdmpWire.MAX_RESPONSE_BYTES

        /** Maximum inline vector snapshot export payload returned by saveVectorIndex (4,194,274 B; ADM_ADMR_MAX_BYTES = 4,194,304 minus 30 B framing). */
        const val MAX_INLINE_VECTOR_EXPORT_BYTES: Int = MAX_RESPONSE_BYTES - 30
        const val MAX_DATABASE_NAME_BYTES: Int = 120
        const val MAX_BRIDGE_STORE_ID_BYTES: Int = 64
        const val MAX_LIVE_GENERATION_ENTRIES: Int = 256
        private const val STATE_OPEN = 0
        private const val STATE_CLOSING = 1
        private const val STATE_TEARDOWN = 2
        const val DEFAULT_PROCESS_BUDGET_BYTES: Long = 64L * 1024L * 1024L
        const val DEFAULT_HEAP_BUDGET_BYTES: Long = 32L * 1024L * 1024L
        const val DEFAULT_MAX_OPEN_SLOTS: Int = 4

        /** Alien signed 61-bit fixnum lower bound (-2^60). */
        const val MIN_SIGNED_61: Long = AdmpWire.MIN_SIGNED_61

        /** Alien signed 61-bit fixnum upper bound (2^60 - 1). */
        const val MAX_SIGNED_61: Long = AdmpWire.MAX_SIGNED_61

        /**
         * Construct an AlienDB wrapper rooted at <Context.getDataDir()>/no_backup/AlienDB-Mobile-v1/.
         * Uses Context.getDataDir() directly rather than getNoBackupFilesDir() to avoid premature directory creation.
         */
        fun create(
            context: Context,
            processBudgetBytes: Long = DEFAULT_PROCESS_BUDGET_BYTES,
            maxOpenSlots: Int = DEFAULT_MAX_OPEN_SLOTS
        ): AlienDB = fromContainerDir(context.dataDir, processBudgetBytes, maxOpenSlots)

        /** Alias for create(context). */
        fun fromContext(
            context: Context,
            processBudgetBytes: Long = DEFAULT_PROCESS_BUDGET_BYTES,
            maxOpenSlots: Int = DEFAULT_MAX_OPEN_SLOTS
        ): AlienDB = create(context, processBudgetBytes, maxOpenSlots)

        /** Test-only constructor from an explicit container directory. */
        internal fun fromContainerDir(
            containerDir: File,
            processBudgetBytes: Long = DEFAULT_PROCESS_BUDGET_BYTES,
            maxOpenSlots: Int = DEFAULT_MAX_OPEN_SLOTS
        ): AlienDB = AlienDB(computeStorageRoot(containerDir), containerDir, processBudgetBytes, maxOpenSlots)

        /** Compute <dataDir>/no_backup/AlienDB-Mobile-v1 without touching the filesystem. */
        fun computeStorageRoot(dataDir: File): File =
            File(File(dataDir, STORAGE_NO_BACKUP_DIR), STORAGE_ROOT_DIR)

        /** Validate that a Long fits Alien's signed 61-bit fixnum range before ADMQ encoding. */
        fun validateSigned61(value: Long): Long {
            if (value !in MIN_SIGNED_61..MAX_SIGNED_61)
                badArg("Integer $value outside Alien signed 61-bit range [$MIN_SIGNED_61, $MAX_SIGNED_61]")
            return value
        }

        /** Validate an AlienTouch touch.bridge.db.v1 store-id (1..64 ASCII bytes, strict [A-Za-z0-9_-]). */
        fun validateBridgeStoreId(storeId: String) {
            validateBridgeName(storeId, "store-id")
            checkStatus(AlienDBNative.nativeValidateBridgeStoreId(storeId)) {
                "native rejected bridge store-id '$storeId'"
            }
        }

        /** Validate an AlienTouch touch.bridge.db.v1 query-tag (1..64 ASCII [A-Za-z0-9_.:-], no '..'). */
        fun validateBridgeQueryTag(queryTag: String) = validateBridgeName(queryTag, "query-tag", extra = ".:")
        private fun validateBridgeName(name: String, label: String, extra: String = "") =
            validateName(name, MAX_BRIDGE_STORE_ID_BYTES, label,
                "$BRIDGE_KIND_DB $label '$name' violates 1..64 byte limit", extra)

        private fun validateName(
            value: String, maxBytes: Int, label: String, lengthError: String, extra: String = ""
        ) {
            val bytes = value.toByteArray(Charsets.UTF_8)
            if (bytes.size !in 1..maxBytes) badArg(lengthError)
            var prev = '\u0000'
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                val c = b.toChar()
                if (c == '.' && prev == '.') badArg("query-tag cannot contain '..'")
                if (c !in AdmpWire.NAME_CHARS && c !in extra) badArg("$label contains invalid ASCII byte $b")
                prev = c
            }
        }
    }

    private fun requireOpenState(message: String = "AlienDB instance is closing or shut down") {
        if (lifecycleState.get() != STATE_OPEN) fail(AlienDBStatus.POISONED, message)
    }

    /** Run `block` on the database thread, the one thread that may call JNI, so the bridge is its receiver. */
    private suspend fun <T> runOnDbThread(block: AlienDBNative.() -> T): T {
        requireOpenState()
        return try {
            withContext(dbDispatcher) {
                requireOpenState()
                AlienDBNative.block()
            }
        } catch (e: RejectedExecutionException) {
            fail(AlienDBStatus.POISONED, "AlienDB instance has been shut down")
        } catch (e: CancellationException) {
            requireOpenState("AlienDB instance has been shut down")
            throw e
        }
    }

    /** Run `call` with the open handle on the database thread, or fail with the given status without one. */
    private suspend fun <T> withHandle(missing: AlienDBStatus = AlienDBStatus.NOT_OPEN, call: AlienDBNative.(Long) -> T): T =
        runOnDbThread { call(requireOpenHandleLocked(missing)) }

    /** Run `call` with the shell on the database thread, starting it when there is none. */
    private suspend fun <T> withShell(call: AlienDBNative.(Long) -> T): T = runOnDbThread { call(ensureShellLocked()) }

    /** Read a scalar from a native call that returns a separate status. */
    private inline fun nativeLong(call: AlienDBNative.(LongArray) -> Int): Long =
        LongArray(1).also { checkStatus(AlienDBNative.call(it)) }[0]

    /** The handle of a native call that puts its status first in `out`. */
    private inline fun nativeHandle(out: IntArray, call: AlienDBNative.(IntArray) -> Long): Long = AlienDBNative.call(out).also {
        if (it <= 0L || out[0] != AlienDBStatus.OK.code) throw statusError(out[0])
    }

    /** The bytes of a native call that puts its status first in `out`. Observers and the error get a loss of frames. */
    private inline fun nativeBytes(
        out: IntArray = IntArray(1), mayLose: Boolean = false, call: AlienDBNative.(IntArray) -> ByteArray?
    ): ByteArray {
        val bytes = AlienDBNative.call(out)
        val lost = if (mayLose) pollLossLocked() else null
        if (bytes == null || out[0] != AlienDBStatus.OK.code) throw statusError(out[0], lossText(out[0], lost))
        return bytes
    }

    /**
     * Run a native open of `name`, which fills its status, writable and degraded flags, on the database thread, and
     * keep its handle. A caller cancelled while it runs never receives the result, so close the handle again: otherwise
     * the next open fails with LOCKED.
     */
    private suspend fun openOnDbThread(name: String, open: AlienDBNative.(IntArray) -> Long): AlienDBOpenResult {
        var opened = 0L
        try {
            return runOnDbThread {
                validateDatabaseName(name)
                if (dbHandle != 0L) fail(AlienDBStatus.LOCKED, "database handle already open")
                val outFlags = IntArray(3)
                opened = nativeHandle(outFlags, open)
                dbHandle = opened
                synchronized(subscribersLock) { hasOpenHandle = true }
                AlienDBOpenResult(outFlags[1] != 0, outFlags[2] != 0,
                    LongArray(1).also { nativeDbManifestGeneration(opened, it) }[0])
            }
        } catch (e: CancellationException) {
            if (opened != 0L) {
                withContext(NonCancellable) {
                    try {
                        runOnDbThread { if (dbHandle == opened) closeDbHandleLocked() }
                    } catch (closeError: AlienDBException) {
                        e.addSuppressed(closeError)
                    }
                }
            }
            throw e
        }
    }

    private fun ensureShellLocked(): Long {
        requireOpenState()
        if (shellHandle == 0L) shellHandle = nativeHandle(IntArray(1)) {
            nativeShellCreate(rootDir.path, containerDir.path, processBudgetBytes, maxOpenSlots, it)
        }
        return shellHandle
    }

    private fun validateDatabaseName(name: String) =
        validateName(name, MAX_DATABASE_NAME_BYTES, "database name", "database name length out of bounds (1..120)")

    /** Send an event to the observers that `subscribers` has for `queryTag`. Those run without the lock. */
    private fun <T> deliver(subscribers: Map<SendChannel<T>, String>, queryTag: String, event: T) {
        synchronized(subscribersLock) { subscribers.filterValues { it == queryTag }.keys }.forEach { it.trySend(event) }
    }

    private fun deliverLoss(range: LongArray, at: Int) =
        AlienDBDurabilityLossEvent(range[at], range[at + 1]).also { deliver(durabilitySubscribers, "", it) }

    private fun closeAllObservationFlows() = synchronized(subscribersLock) {
        hasOpenHandle = false
        (liveSubscribers.keys + durabilitySubscribers.keys).also {
            liveSubscribers.clear()
            durabilitySubscribers.clear()
        }
    }.forEach { it.close() }

    private fun closeDbHandleLocked() {
        val h = dbHandle
        dbHandle = 0L
        val lossRange = LongArray(3)
        val rc = if (h != 0L) AlienDBNative.nativeDbCloseWithLoss(h, lossRange) else AlienDBStatus.OK.code
        val loss = if (lossRange[0] != 0L) deliverLoss(lossRange, 1) else null
        closeAllObservationFlows()
        liveGenerations.clear()
        checkStatus(rc) { lossText(rc, loss) ?: "AlienDB close failed: ${AlienDBStatus.fromCode(rc).name} ($rc)" }
    }

    private fun lossText(rc: Int, loss: AlienDBDurabilityLossEvent?) =
        if (rc != AlienDBStatus.DURABILITY_LOST.code || loss == null) null
        else "AlienDB durability lost for LSN range ${loss.fromLsn}..${loss.toLsn}"

    /** Run a native create, which gets the shell and its status to fill. A bad name or size never starts the shell. */
    private suspend fun createOnDbThread(
        name: String, request: ByteArray, create: AlienDBNative.(Long, IntArray) -> ByteArray?
    ): ByteArray = runOnDbThread {
        validateDatabaseName(name)
        checkRequestSize(request, "create request")
        nativeBytes { create(ensureShellLocked(), it) }
    }

    /** Create a new database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun create(
        name: String,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = createOnDbThread(name, createRequest) { shell, out ->
        nativeDbCreate(shell, name, durabilityMode.code, heapBudgetBytes, createRequest, out)
    }

    /** Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only). */
    suspend fun setMmapEnabled(enabled: Boolean) = withShell { checkStatus(nativeSetMmapEnabled(it, enabled)) }

    /** Return whether POSIX mmap is currently enabled on this shell. */
    suspend fun mmapEnabled(): Boolean = withShell { nativeMmapEnabled(it) }

    /** Open an existing database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun open(name: String, requireWritable: Boolean = true): AlienDBOpenResult =
        openOnDbThread(name) { nativeDbOpen(ensureShellLocked(), name, requireWritable, it) }

    /**
     * Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
     * via the versioned adm_db_open_with_opts2 ABI. A corrupt open after downgrade must never trigger recreation.
     */
    suspend fun open(name: String, options: OpenOptions): AlienDBOpenResult =
        openOnDbThread(name) { outFlags ->
            val defsBytes = SearchDef.encodeOpenDefs(options.searchDefs)
            nativeOpenWithOpts2(
                ensureShellLocked(),
                name,
                options.requireWritable,
                options.mmapOverride.code,
                options.openVerify.code,
                options.segFormat.code,
                if (defsBytes.isEmpty()) null else defsBytes,
                outFlags
            )
        }

    /**
     * Atomically change the runtime ADMS checkpoint segment format (V1 or V2) on the open handle
     * via adm_db_set_seg_format. Rejects SegFormat.DEFAULT with BAD_ARG.
     */
    suspend fun setSegFormat(segFormat: SegFormat) =
        runOnDbThread {
            if (segFormat == SegFormat.DEFAULT) badArg("segFormat must be V1 or V2")
            checkStatus(nativeSetSegFormat(requireOpenHandleLocked(), segFormat.code))
        }

    /** Create a new ADME v1 sealed database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun createSealed(
        name: String,
        seal: SealConfig,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = createOnDbThread(name, createRequest) { shell, out ->
        nativeDbCreateSealed(
            shell,
            name,
            durabilityMode.code,
            heapBudgetBytes,
            seal.dbId,
            seal.dekAtRest,
            seal.groupId,
            seal.dekSync,
            createRequest,
            out
        )
    }

    /** Open an existing ADME v1 sealed database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Boolean = true
    ): AlienDBOpenResult = openOnDbThread(name) {
        nativeDbOpenSealed(
            ensureShellLocked(),
            name,
            requireWritable,
            seal.dbId,
            seal.dekAtRest,
            seal.groupId,
            seal.dekSync,
            seal.minGeneration,
            it
        )
    }

    /** The open handle on the DB thread, else an error of the given status. */
    private fun requireOpenHandleLocked(status: AlienDBStatus = AlienDBStatus.NOT_OPEN) =
        if (dbHandle != 0L) dbHandle else fail(status, "database handle is not open")

    /** Return the authenticated manifest generation of the currently open database handle. */
    suspend fun manifestGeneration(): Long = withHandle { h ->
        nativeLong { nativeDbManifestGeneration(h, it) }
    }

    /** The bytes of a native call on the open handle. */
    private suspend fun handleBytes(call: AlienDBNative.(Long, IntArray) -> ByteArray?): ByteArray =
        withHandle { h -> nativeBytes { call(h, it) } }

    /** Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncSeal(direction: Int, rawAdmc: ByteArray): ByteArray =
        handleBytes { h, out -> nativeDbSyncSeal(h, direction, rawAdmc, out) }

    /** Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncOpen(expectedDir: Int, sealedEnv: ByteArray): ByteArray =
        handleBytes { h, out -> nativeDbSyncOpen(h, expectedDir, sealedEnv, out) }

    /** Run a sealed sync call, whose meta values are its status, its kind or changed flag and its clock-skew flag. */
    private inline fun sealedSync(call: AlienDBNative.(IntArray) -> ByteArray?): AlienDBSealedSyncResult =
        IntArray(3).let { AlienDBSealedSyncResult(nativeBytes(it, call = call), it[1], it[2] != 0) }

    /** Initiate one ADME v1 sealed sync pass, returning a sealed SyncReq envelope. */
    suspend fun syncPassSealed(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSealedSyncResult = withHandle { h ->
        checkSigned61(passId, budgetRoundTrips)
        sealedSync { nativeDbSyncPassSealed(h, peerId, passId, budgetRoundTrips, it) }
    }

    /** Execute one ADME v1 sealed sync step with direction separation inferred from role (0 = responder, 1 = initiator). */
    suspend fun syncStepSealed(
        role: Int,
        peerId: String,
        inSealedEnv: ByteArray,
        physicalTimeMs: Long = 0L,
        maxRespRows: Long = 256L
    ): AlienDBSealedSyncResult = withHandle { h ->
        if (role !in 0..1) badArg("syncStepSealed role must be 0 or 1")
        checkSigned61(physicalTimeMs, maxRespRows)
        sealedSync {
            nativeDbSyncStepSealed(h, role, peerId, inSealedEnv, physicalTimeMs, maxRespRows, it)
        }
    }

    /**
     * Execute one framed ADMQ request on the open database handle and return the ADMR response.
     * Rejects raw storage-pump / storage-report opcodes (16, 48..51, 64..69).
     */
    suspend fun execRaw(request: ByteArray): ByteArray = withHandle { h ->
        checkRequestSize(request, "request")
        checkRawOpcode(request)
        nativeBytes(mayLose = true) { nativeDbExecRaw(h, request, it) }
    }

    private fun checkRequestSize(request: ByteArray, label: String) {
        if (request.size !in 1..MAX_REQUEST_BYTES) badArg("$label exceeds 16 MiB ADMQ limit")
    }

    private fun checkRawOpcode(request: ByteArray) {
        if (request.size < AdmpWire.HEADER_BYTES) return
        val wire = littleEndian(request)
        val op = wire.getInt(AdmpWire.HEADER_BYTES - Int.SIZE_BYTES)
        if (op == AlienDBOp.WRITE || op in AlienDBOp.SYNC_CREATE_GROUP..AlienDBOp.SYNC_STEP ||
            op in AdmpWire.FIRST_REPORT_OP..AdmpWire.LAST_REPORT_OP)
            badArg("raw storage-pump/storage-report opcode $op disallowed in execRaw")
        val countAt = AdmpWire.HEADER_BYTES + 1
        val actionTagAt = countAt + Int.SIZE_BYTES
        val actionAt = actionTagAt + 1
        if (op == AlienDBOp.MAINTAIN && request.size >= actionAt + Long.SIZE_BYTES &&
            wire.getInt(0) == AdmpWire.REQUEST_MAGIC &&
            request[countAt - 1].toInt() == AdmpWire.TAG_LIST && wire.getInt(countAt) >= 1 &&
            request[actionTagAt].toInt() == AdmpWire.TAG_INT
        ) {
            val act = wire.getLong(actionAt)
            if (act in 1L..2L) badArg("raw OP-MAINTAIN action $act disallowed in execRaw; use maintainCheckpoint()")
        }
    }

    /** Run a typed request and return the values of its answer, of which there must be `size` if that is given. */
    private suspend fun exec(op: Int, operation: String, size: Int? = null, body: Any? = null) =
        execRaw(AdmqValue.encodeRequest(op, admq(body))).answer(operation, size)

    /** Deliver the loss of the last call and return it. */
    private fun pollLossLocked() =
        LongArray(2).takeIf { AlienDBNative.nativePollDurabilityLoss(dbHandle, it) > 0 }?.let { deliverLoss(it, 0) }

    private fun sampleFreeBytesLocked(): Long {
        if (dbHandle == 0L || shellHandle == 0L) return 0
        return LongArray(1).takeIf { AlienDBNative.nativeFreeSpaceBytes(shellHandle, it) == AlienDBStatus.OK.code }
            ?.let { minOf(it[0], MAX_SIGNED_61) } ?: 0
    }

    /** Allocate a non-zero 60-bit random primary key via OP-NEW-ID. */
    suspend fun newId(): Long {
        val rnd = AlienDBNative.nativeRandomBytes(8)
            ?: fail(AlienDBStatus.IO, "failed to generate random bytes")
        return exec(AlienDBOp.NEW_ID, "newId", body = listOf(rnd)).long(0, "newId pk")
    }

    /** Run a durable request. The handle checks first, so a refused call never samples free space or reaches JNI. */
    private suspend fun durable(
        op: Int, operation: String, size: Int, arityLabel: String = operation,
        request: () -> AdmqValue, call: AlienDBNative.(Long, ByteArray, IntArray) -> ByteArray?
    ): List<AdmrValue> = withHandle(AlienDBStatus.BAD_ARG) { h ->
        val req = AdmqValue.encodeRequest(op, request())
        nativeBytes(mayLose = true) { call(h, req, it) }.answer(operation, size, arityLabel)
    }

    /** Execute one durable write batch via nativeDbWriteRaw (append + OP-PERSISTED + optional flush + OP-FLUSHED). */
    suspend fun write(
        ops: List<AlienDBWriteOp>,
        physicalTimeMs: Long = 0L,
        flush: Boolean = false
    ): AlienDBWriteResult {
        val items = durable(AlienDBOp.WRITE, "write", 3, "write response", {
            if (ops.isEmpty()) badArg("write ops cannot be empty")
            admq(listOfNotNull(ops, sampleFreeBytesLocked(), physicalTimeMs.takeIf { it > 0L }))
        }) { h, req, out -> nativeDbWriteRaw(h, req, flush, out) }
        return AlienDBWriteResult(items.long(0, "publishedLsn"), items.long(1, "durableFrontier"),
            items[2].longList())
    }

    /** Flush any pending appended frames in the active log (zero syscalls in none mode). */
    suspend fun flush(): Long = withHandle(AlienDBStatus.BAD_ARG) { h ->
        nativeLong { nativeDbFlush(h, it).also { pollLossLocked() } }
    }

    /** Point-read a single row by (tableId, pk) via OP-GET. */
    suspend fun get(tableId: Long, pk: Long): AlienDBRow? {
        val items = exec(AlienDBOp.GET, "get", 2, listOf(tableId, pk))
        if (!items.field(0, "get found flag", AdmrValue::asBool) || items[1] is AdmrValue.Null) return null
        return items[1].row()
    }

    /** Execute an AQL query spec list via OP-QUERY. */
    suspend fun query(spec: List<AdmqValue>): AlienDBQueryResult {
        val items = exec(AlienDBOp.QUERY, "query", body = spec)
        if (items.size < 5) badRecord("invalid query arity")
        // A page of rows has 7 values. Any other answer is left to the caller in rawBody.
        val isPage = items.size == 7
        val chargesAt = if (isPage) 5 else 3
        return AlienDBQueryResult(items.long(0, "query hid"), items.long(1, "query lsn"),
            if (isPage) items.list(2, "query rows").map { it.row() } else emptyList(),
            isPage && items.flag(3), if (isPage) items.long(4) else 0L,
            items.long(chargesAt), items.long(chargesAt + 1), items)
    }

    /** Run instant BM25 search via OP-SEARCH (search/full profiles). */
    suspend fun search(
        tableId: Long,
        query: String,
        k: Long,
        allPrefix: Boolean = false,
        unrankedOnly: Boolean = false
    ): AlienDBSearchResult {
        val items = exec(AlienDBOp.SEARCH, "search", 5, listOf(tableId, query, k, allPrefix, unrankedOnly))
        return AlienDBSearchResult(items.long(0, "search hid"), items.long(1, "search lsn"),
            if (unrankedOnly) emptyList() else items.list(2, "search hits").hits("hit", ::AlienDBSearchHit),
            if (unrankedOnly) items[2].longList() else emptyList(), items.flag(3), items.long(4))
    }

    /** Run vector or hybrid RRF search via OP-VECTOR-SEARCH (full profile). */
    suspend fun vectorSearch(
        structId: Long,
        vector: List<Double>,
        k: Long,
        efSearch: Long = 64L,
        exact: Boolean = false,
        allowedPks: List<Long>? = null,
        bm25Pks: List<Long>? = null,
        rrfK: Double = 60.0
    ): List<AlienDBVectorHit> {
        val hits = exec(AlienDBOp.VECTOR_SEARCH, "vectorSearch",
            body = listOf(structId, vector, k, efSearch, exact, allowedPks, bm25Pks, rrfK)).list(0, "vectorSearch hits")
        return hits.hits("vec hit", ::AlienDBVectorHit)
    }

    /** Request cooperative cancellation of an in-flight or upcoming maintainCheckpoint() from any thread. */
    fun requestCheckpointCancel() {
        dbHandle.takeIf { it != 0L }?.let { AlienDBNative.nativeRequestCheckpointCancel(it) }
    }

    /** Return the number of live POSIX-mmap-backed segments currently attached to this open handle. */
    suspend fun mappedSegmentCount(): Int = withHandle { h ->
        nativeMappedSegmentCount(h).also { if (it < 0) badArg("failed to read mapped segment count") }
    }

    /**
     * Encode a registered HNSW vector sidecar into an ADMH v1 / ADMV snapshot (OP-MAINTAIN action 25).
     * Inline ADMR export is bounded at [MAX_INLINE_VECTOR_EXPORT_BYTES].
     */
    suspend fun saveVectorIndex(structId: Long): ByteArray {
        validateSigned61(structId)
        if (structId < 1L) badArg("structId must be >= 1")
        return exec(AlienDBOp.MAINTAIN, "saveVectorIndex", 1, listOf(25L, structId))
            .field(0, "saveVectorIndex payload", AdmrValue::asBytes)
    }

    /**
     * Reopen and register an ADMH v1 / ADMV vector snapshot on a quiescent writable handle (OP-MAINTAIN action 26).
     * When [tableId] is null, encodes the 4-element ADMQ form `[26, structId, maxBytes, snapshot]` so the engine
     * derives ownership from the ADMH header; when supplied, encodes `[26, structId, maxBytes, snapshot, tableId]`.
     */
    suspend fun loadVectorIndex(
        structId: Long,
        snapshot: ByteArray,
        tableId: Long? = null,
        maxBytes: Long = 16L * 1024L * 1024L
    ): AlienDBVectorLoadResult {
        checkSigned61(structId, maxBytes, tableId ?: 1L)
        if (tableId != null && tableId < 1L) badArg("tableId must be >= 1")
        if (structId < 1L || maxBytes < 1L || snapshot.isEmpty()) badArg("invalid loadVectorIndex arguments")
        if (snapshot.size > MAX_REQUEST_BYTES - 128) badArg("vector snapshot exceeds 16 MiB ADMQ limit")
        val items = exec(AlienDBOp.MAINTAIN, "loadVectorIndex", 2, listOfNotNull(26L, structId, maxBytes, snapshot, tableId))
        return AlienDBVectorLoadResult(items.long(0, "loadVectorIndex liveCount"), items.long(1, "loadVectorIndex shardCount"))
    }

    /** Run a complete durable checkpoint via nativeDbMaintainCheckpoint. */
    suspend fun maintainCheckpoint(): AlienDBCheckpointResult = withHandle(AlienDBStatus.BAD_ARG) { h ->
        val obs = nativeBytes(mayLose = true) { nativeDbMaintainCheckpoint(h, it) }.answer("checkpoint").firstOrNull()
        AlienDBCheckpointResult(obs?.typedList("string", AdmrValue::asString) ?: emptyList())
    }

    /** Query engine and handle counters via OP-STATS. */
    suspend fun stats(): AlienDBStats {
        val items = exec(AlienDBOp.STATS, "stats")
        // An open database answers with two lists: 8 values with its first counters, and 6 more counters.
        val lists = items.mapNotNull { it.asList() }
        val values = if (items.size == 2 && lists.map { it.size } == listOf(8, 6)) lists.flatten() else items.take(6)
        // Every counter is lenient, past the end of a short answer too.
        val n = List(14) { values.long(it) }
        return AlienDBStats(n[0], n[1], n[2], n[3], values.flag(4), values.flag(5),
            n[6], n[7], n[8], n[9], n[10], n[11], n[12], n[13])
    }

    /** Poll dirty live subscriptions and handle status flags via OP-POLL. */
    suspend fun poll(): AlienDBPollResult {
        val items = exec(AlienDBOp.POLL, "poll", 4)
        return AlienDBPollResult(items[0].longList(), items.flag(1), items.flag(2), items.flag(3))
    }

    /** Create and durably bind a new CRDT sync group via OP-SYNC-CREATE-GROUP. */
    suspend fun syncCreateGroup(groupId: Long, freeBytes: Long? = null): AlienDBSyncBindResult =
        bindSyncGroup(AlienDBOp.SYNC_CREATE_GROUP, "syncCreateGroup", groupId, freeBytes)

    /** Join and durably bind an existing CRDT sync group via OP-SYNC-JOIN. */
    suspend fun syncJoin(groupId: Long, freeBytes: Long? = null): AlienDBSyncBindResult =
        bindSyncGroup(AlienDBOp.SYNC_JOIN, "syncJoin", groupId, freeBytes)

    private suspend fun bindSyncGroup(
        op: Int, operation: String, groupId: Long, freeBytes: Long?
    ): AlienDBSyncBindResult {
        val items = sync(op, operation, 4) { admqList(groupId, freeBytes ?: sampleFreeBytesLocked()) }
        return AlienDBSyncBindResult(items.long(0), items.long(1), items.flag(3))
    }

    /** [durable] for a sync request, which runs through the durable sync entry point. */
    private suspend fun sync(op: Int, operation: String, size: Int, request: () -> AdmqValue) =
        durable(op, operation, size, request = request) { h, req, out -> nativeDbSyncStepDurable(h, req, out) }

    /** The requester's view of a sync answer. */
    private fun passStep(items: List<AdmrValue>) =
        AlienDBSyncPassStep(items.long(0), items[1].asBytes(), items.flag(2), items.long(3))

    /** Start or resume a CRDT requester sync pass via OP-SYNC-PASS. */
    suspend fun syncPass(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSyncPassStep = passStep(
        sync(AlienDBOp.SYNC_PASS, "syncPass", 6) { admqList(peerId, passId, budgetRoundTrips) }
    )

    /** Execute one durable CRDT sync step via OP-SYNC-STEP (role 0=responder, 1=requester). */
    suspend fun syncStep(
        role: Long,
        peerId: String,
        wire: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long = 256L,
        freeBytes: Long? = null
    ): List<AdmrValue> = sync(AlienDBOp.SYNC_STEP, "syncStep", 6) {
        admqList(role, peerId, wire, physicalTimeMs, maxRespRows, freeBytes ?: sampleFreeBytesLocked())
    }

    /** Execute responder-role CRDT sync step (role=0) with durable merge persistence. */
    suspend fun syncStepRespond(
        peerId: String,
        wire: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long = 256L,
        freeBytes: Long? = null
    ): AlienDBSyncRespondResult {
        val items = syncStep(0L, peerId, wire, physicalTimeMs, maxRespRows, freeBytes)
        return AlienDBSyncRespondResult(items[0].asBytes(), items.flag(1), items.flag(2), items.long(3))
    }

    /** Execute requester-role CRDT sync step (role=1) with durable merge persistence. */
    suspend fun syncStepRequest(
        peerId: String,
        wire: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long = 256L,
        freeBytes: Long? = null
    ): AlienDBSyncPassStep = passStep(syncStep(1L, peerId, wire, physicalTimeMs, maxRespRows, freeBytes))

    /** Abort an in-progress CRDT sync pass with peerId via OP-SYNC-ABORT; returns remaining active passes. */
    suspend fun syncAbort(peerId: String): Long =
        exec(AlienDBOp.SYNC_ABORT, "syncAbort", body = listOf(peerId)).long(0)

    /**
     * Run the clean close fence on the open database handle, cancelling any in-flight checkpoint first.
     * A cancelled caller waits for it like any other and gets no CancellationException, as in [shutdown].
     */
    suspend fun closeDatabase() {
        requestCheckpointCancel()
        withContext(NonCancellable) { runOnDbThread { closeDbHandleLocked() } }
    }

    /** Destroy a database by name under lifecycle exclusion (S9). */
    suspend fun destroy(name: String) = runOnDbThread {
        validateDatabaseName(name)
        checkStatus(nativeDbDestroy(ensureShellLocked(), name))
    }

    /** Detect the platform durability class for the storage root. */
    suspend fun detectDurabilityClass(): AlienDBDurabilityClass = withShell { shell ->
        AlienDBDurabilityClass.fromCode(IntArray(1).also { checkStatus(nativeDetectDurabilityClass(shell, it)) }[0])
    }

    /** Query available storage bytes for the storage root. */
    suspend fun freeSpaceBytes(): Long = withShell { shell -> nativeLong { nativeFreeSpaceBytes(shell, it) } }

    /** Return the compiled engine profile level (0=local, 1=core, 2=search, 3=full; -1 on invalid shell). */
    suspend fun profileLevel(): Int = withShell { nativeProfileLevel(it) }

    /** Observe durability-lost flush failures until the database handle closes or shuts down. */
    fun observeDurabilityLoss(): Flow<AlienDBDurabilityLossEvent> =
        observe(durabilitySubscribers, "", 16)

    /** Observe coalesced live-query invalidation hints for a validated queryTag; terminates on close/shutdown. */
    fun observeLiveHints(queryTag: String): Flow<AlienDBLiveHint> {
        validateBridgeQueryTag(queryTag)
        return observe(liveSubscribers, queryTag, 1)
    }

    /**
     * A flow whose own channel is in `subscribers`, under subscribersLock, while it is collected from an open database.
     * It keeps the newest `capacity` events. Never relay them through a second channel, which loses the newest once full.
     */
    private fun <T> observe(
        subscribers: MutableMap<SendChannel<T>, String>, queryTag: String, capacity: Int
    ): Flow<T> = callbackFlow {
        val live = synchronized(subscribersLock) {
            (lifecycleState.get() == STATE_OPEN && hasOpenHandle).also { if (it) subscribers[channel] = queryTag }
        }
        if (!live) close()
        awaitClose { synchronized(subscribersLock) { subscribers.remove(channel) } }
    }.buffer(capacity, BufferOverflow.DROP_OLDEST)

    /** Validate a touch.bridge.db.v1 hint in JNI, then deliver it in Kotlin, coalescing non-decreasing generations. */
    suspend fun emitLiveHint(storeId: String, queryTag: String, generation: Long) =
        runOnDbThread {
            if (generation < 0L) badArg("live hint generation cannot be negative")
            validateBridgeStoreId(storeId)
            validateBridgeQueryTag(queryTag)
            checkStatus(nativeEmitLiveHint(storeId, queryTag, generation)) {
                "native rejected bridge live hint"
            }
            val key = "$storeId\u0000$queryTag"
            val prev = liveGenerations[key]
            if (prev == null || generation >= prev) {
                if (prev == null && liveGenerations.size >= MAX_LIVE_GENERATION_ENTRIES) {
                    liveGenerations.minByOrNull { it.value }?.let { liveGenerations.remove(it.key) }
                }
                liveGenerations[key] = generation
                deliver(liveSubscribers, queryTag, AlienDBLiveHint(storeId, queryTag, generation))
            }
        }

    /** The first caller requests cancellation and schedules the single teardown. */
    private fun beginTeardown(): Boolean {
        if (!lifecycleState.compareAndSet(STATE_OPEN, STATE_CLOSING)) return false
        try {
            requestCheckpointCancel()
            dbExecutor.execute { runTeardown() }
        } catch (e: Throwable) {
            // A scheduling failure must still end the wait, without releasing handles off the DB thread.
            runTeardown(e)
        }
        return true
    }

    /** Both exit paths claim teardown once, then complete the same fence. */
    private fun runTeardown(startError: Throwable? = null) {
        if (!lifecycleState.compareAndSet(STATE_CLOSING, STATE_TEARDOWN)) return
        teardownError = startError ?: releaseHandlesLocked()
        try {
            closeAllObservationFlows()
            dbDispatcher.close()
        } finally {
            teardownEnd.complete()
        }
    }

    /** Attempt both releases, even after a close error. A thrown destroy error takes precedence. */
    private fun releaseHandlesLocked(): Throwable? {
        val error = runCatching { closeDbHandleLocked() }.exceptionOrNull()
        val shell = shellHandle
        shellHandle = 0L
        if (shell == 0L) return error
        return try {
            val rc = AlienDBNative.nativeShellDestroy(shell)
            error ?: if (rc == AlienDBStatus.OK.code) null else statusError(rc)
        } catch (e: Throwable) {
            e
        }
    }

    /**
     * Close any open database, destroy the native shell, terminate all Flows, and shut down the dispatcher.
     * Callers return after that has ended, so a new [AlienDB] can open the database, and the first one gets its error.
     * A cancelled caller waits too and gets no CancellationException, so this is safe in a `finally` block.
     */
    suspend fun shutdown() {
        finishTeardown { withContext(NonCancellable) { teardownEnd.join() } }
    }

    /**
     * Synchronous [shutdown] for try-with-resources / Kotlin use { ... } blocks. An interrupted caller also waits, and
     * stays interrupted. A callback on the database thread, as in an unconfined collector, runs the teardown itself,
     * or returns at once while the teardown is running.
     */
    override fun close() = finishTeardown {
        if (Thread.currentThread() === dbThread) {
            runTeardown()
        } else {
            val ended = Semaphore(0)
            teardownEnd.invokeOnCompletion { ended.release() }
            ended.acquireUninterruptibly()
        }
    }

    /** Both entry points join the same teardown, but only its first caller gets the error. */
    private inline fun finishTeardown(join: () -> Unit) {
        val first = beginTeardown()
        join()
        if (first) teardownError?.let { throw it }
    }
}
