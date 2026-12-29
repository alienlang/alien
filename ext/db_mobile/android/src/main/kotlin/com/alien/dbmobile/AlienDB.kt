package com.alien.dbmobile

import android.content.Context
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExecutorCoroutineDispatcher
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
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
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

private fun badArg(message: String): Nothing = throw AlienDBException(AlienDBStatus.BAD_ARG, message)
private fun badRecord(message: String): Nothing = throw AlienDBException(AlienDBStatus.BAD_RECORD, message)

/** The error of a native status, with the default message unless `detail` is given. */
private fun statusError(code: Int, detail: String? = null): AlienDBException =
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
        AlienDB.validateSigned61(tableId)
        AlienDB.validateSigned61(defVersion)
        AlienDB.validateSigned61(rankCol)
        if (tableId < 1L || defVersion < 1L || fields.isEmpty() || fields.size > MAX_FIELDS ||
            (hasRank && rankCol < 0L)
        ) {
            badArg("invalid SearchDef parameters")
        }
        val seenCols = HashSet<Long>(fields.size)
        val fieldVals = fields.map { f ->
            AlienDB.validateSigned61(f.colIndex)
            if (f.colIndex < 0L || !f.weight.isFinite() || f.weight < 0.0 || f.weight > MAX_FIELD_WEIGHT ||
                !seenCols.add(f.colIndex)
            ) {
                badArg("invalid or duplicate SearchField")
            }
            admqList(admq(f.colIndex), AdmqValue.DoubleVal(f.weight))
        }
        return admqList(admq(tableId), admq(defVersion), admq(fieldVals), admq(hasRank), admq(rankCol), admq(rankDesc))
    }

    companion object {
        const val MAX_FIELDS: Int = AdmpWire.MAX_SEARCH_FIELDS
        const val MAX_FIELD_WEIGHT: Double = AdmpWire.MAX_FIELD_WEIGHT

        /** Encode SearchDefs into raw ADMP MvList bytes for AdmOpenOpts.open_defs_mv. */
        fun encodeOpenDefs(defs: List<SearchDef>): ByteArray {
            if (defs.isEmpty()) return ByteArray(0)
            if (defs.size > AdmqValue.MAX_LIST_ITEMS)
                badArg("searchDefs exceeds ${AdmqValue.MAX_LIST_ITEMS} items: ${defs.size}")
            val seenTables = HashSet<Long>(defs.size)
            val encoded = defs.map { sd ->
                if (!seenTables.add(sd.tableId)) badArg("duplicate tableId in searchDefs: ${sd.tableId}")
                sd.toAdmq()
            }
            return AdmqValue.encodeBody(admq(encoded))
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
    fun wipe() {
        dbId.fill(0)
        dekAtRest.fill(0)
        dekSync?.fill(0)
    }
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
        private const val OVERHEAD_BYTES = AdmpWire.HEADER_BYTES + Int.SIZE_BYTES
        private const val MAX_BODY_BYTES = AlienDB.MAX_REQUEST_BYTES - OVERHEAD_BYTES

        /** Encode one raw ADMP v1 value body (without ADMQ framing, e.g. for AdmOpenOpts.open_defs_mv). */
        fun encodeBody(body: AdmqValue): ByteArray =
            AdmpOutput(MAX_BODY_BYTES).also { encodeValue(body, 1, it) }.toByteArray()

        /** Encode one ADMQ v1 request envelope with CRC32C trailer. */
        fun encodeRequest(opCode: Int, body: AdmqValue): ByteArray {
            val out = AdmpOutput(MAX_BODY_BYTES)
            out.writeInt(AdmpWire.REQUEST_MAGIC)
            out.writeInt(AdmpWire.VERSION)
            out.writeInt(0) // total length patched below
            out.writeInt(opCode)
            encodeValue(body, 1, out)
            val totalLen = out.size() + Int.SIZE_BYTES
            if (totalLen > AlienDB.MAX_REQUEST_BYTES) badArg("ADMQ request exceeds 16 MiB limit: $totalLen")
            val result = out.toByteArray(totalLen)
            val wire = littleEndian(result)
            val crcAt = result.size - Int.SIZE_BYTES
            wire.putInt(2 * Int.SIZE_BYTES, result.size)
            wire.putInt(crcAt, crc32c(result, 0, crcAt))
            return result
        }

        private fun encodeValue(v: AdmqValue, depth: Int, out: AdmpOutput) {
            if (depth > MAX_DEPTH) badArg("ADMQ nesting exceeds depth $MAX_DEPTH")
            when (v) {
                Null -> out.writeTag(AdmpWire.TAG_NULL)
                is BoolVal -> out.writeTag(if (v.value) AdmpWire.TAG_TRUE else AdmpWire.TAG_FALSE)
                is IntVal -> out.writeScalar(AdmpWire.TAG_INT, AlienDB.validateSigned61(v.value))
                is DoubleVal -> {
                    if (!v.value.isFinite()) badArg("ADMQ requires finite f64 values")
                    val canonical = if (v.value == 0.0) 0.0 else v.value
                    out.writeScalar(AdmpWire.TAG_REAL, canonical.toRawBits())
                }
                is StringVal -> {
                    out.checkLength("string", v.value.length)
                    // toByteArray() stores "?" for half a surrogate pair, as in a cut emoji.
                    val utf8 = try {
                        v.value.encodeToByteArray(throwOnInvalidSequence = true)
                    } catch (_: CharacterCodingException) {
                        badArg("ADMQ invalid UTF-16")
                    }
                    out.writeBlob(AdmpWire.TAG_STRING, "string", utf8)
                }
                is BytesVal -> out.writeBlob(AdmpWire.TAG_BYTES, "bytes", v.value)
                is ListVal -> {
                    if (v.items.size > MAX_LIST_ITEMS) badArg("ADMQ list exceeds $MAX_LIST_ITEMS items")
                    out.writeLength(AdmpWire.TAG_LIST, "list", v.items.size)
                    for (item in v.items) encodeValue(item, depth + 1, out)
                }
            }
        }

        internal fun crc32c(data: ByteArray, offset: Int, length: Int): Int {
            val table = AdmpWire.crcNibbles
            var crc = -1
            for (i in offset until (offset + length)) {
                crc = crc xor (data[i].toInt() and 0xFF)
                crc = (crc ushr 4) xor table[crc and 15]
                crc = (crc ushr 4) xor table[crc and 15]
            }
            return crc.inv()
        }
    }
}

private fun littleEndian(bytes: ByteArray): ByteBuffer =
    ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)

/** Reuse one scratch word for all little-endian scalars in a request, whose body has `remaining` bytes left. */
private class AdmpOutput(private var remaining: Int) : ByteArrayOutputStream(64) {
    private val word = littleEndian(ByteArray(Long.SIZE_BYTES))

    fun toByteArray(size: Int): ByteArray = buf.copyOf(size)

    fun writeInt(value: Int) = write(word.putInt(0, value).array(), 0, Int.SIZE_BYTES)
    fun writeLong(value: Long) = write(word.putLong(0, value).array(), 0, Long.SIZE_BYTES)

    fun writeTag(tag: Int, size: Int = 1) {
        if (size > remaining) badArg("ADMQ body exceeds 16 MiB request size budget")
        remaining -= size
        write(tag)
    }

    fun writeScalar(tag: Int, word: Long) {
        writeTag(tag, 1 + Long.SIZE_BYTES)
        writeLong(word)
    }

    /** Refuse a value whose `count` bytes or items can't fit behind its tag and its length. */
    fun checkLength(kind: String, count: Int) {
        if (count > remaining - 1 - Int.SIZE_BYTES) badArg("ADMQ $kind exceeds remaining request size budget")
    }

    fun writeLength(tag: Int, kind: String, count: Int) {
        checkLength(kind, count)
        writeTag(tag, 1 + Int.SIZE_BYTES)
        writeInt(count)
    }

    fun writeBlob(tag: Int, kind: String, bytes: ByteArray) {
        writeLength(tag, kind, bytes.size)
        remaining -= bytes.size
        write(bytes)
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

private fun admq(value: Long): AdmqValue = AdmqValue.IntVal(value)
private fun admq(value: Boolean): AdmqValue = AdmqValue.BoolVal(value)
private fun admq(value: String): AdmqValue = AdmqValue.StringVal(value)
private fun admq(value: ByteArray): AdmqValue = AdmqValue.BytesVal(value)
private fun admq(values: List<AdmqValue>): AdmqValue = AdmqValue.ListVal(values)
private fun admqList(vararg values: AdmqValue): AdmqValue = admq(values.asList())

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
private fun List<AdmrValue>.long(at: Int): Long = getOrNull(at)?.asInt() ?: 0L
private fun List<AdmrValue>.flag(at: Int): Boolean = getOrNull(at)?.asBool() ?: false
private fun List<AdmrValue>.long(at: Int, name: String): Long = getOrNull(at)?.asInt() ?: badRecord("invalid $name")
private fun List<AdmrValue>.list(at: Int, name: String): List<AdmrValue> =
    getOrNull(at)?.asList() ?: badRecord("invalid $name")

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
        is Insert -> admqList(admq(1L), admq(tableId), admqList(admq(pk), admq(values)))
        is Upsert -> admqList(admq(2L), admq(tableId), admqList(admq(pk), admq(values)))
        is Update ->
            admqList(admq(3L), admq(tableId), admq(pk), admq(patches.map { admqList(admq(it.colIndex), it.value) }))
        is Delete -> admqList(admq(4L), admq(tableId), admq(pk))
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
        if (data.size < AdmpWire.MIN_MESSAGE_BYTES || data.size > AlienDB.MAX_RESPONSE_BYTES) {
            badRecord("ADMR length out of range: ${data.size}")
        }
        val wire = littleEndian(data)
        if (wire.int != AdmpWire.RESPONSE_MAGIC) badRecord("ADMR bad magic")
        if (wire.int != AdmpWire.VERSION || wire.int != data.size) badRecord("ADMR bad version or total length")
        val end = data.size - Int.SIZE_BYTES
        if (wire.getInt(end) != AdmqValue.crc32c(data, 0, end)) badRecord("ADMR CRC32C mismatch")
        val status = wire.int
        val body = decodeValue(wire, end, 1)
        if (wire.position() != end) badRecord("ADMR trailing bytes")
        return DecodedResponse(status, body)
    }

    fun decodeOkBody(data: ByteArray): AdmrValue {
        val dec = decodeResponse(data)
        if (dec.status != AdmpWire.OK) {
            val mapped = AdmpWire.mapStatus(dec.status)
            val msg = dec.body.asString() ?: "ADMR error status ${dec.status}"
            val shown = if (mapped == AlienDBStatus.UNKNOWN_STATUS) "$msg (engine status ${dec.status})" else msg
            throw AlienDBException(mapped, shown, dec.status)
        }
        return dec.body
    }

    internal fun decodeRow(v: AdmrValue): AlienDBRow =
        fields(v, "row", 2).let { AlienDBRow(it.long(0, "row pk"), it.list(1, "row vals")) }

    /** The [fields] of an OK answer. */
    internal fun answer(data: ByteArray, operation: String, size: Int? = null): List<AdmrValue> =
        fields(decodeOkBody(data), operation, size, " response")

    /** The values of a list, of which there must be `size` if that is given. */
    internal fun fields(v: AdmrValue, label: String, size: Int?, suffix: String = ""): List<AdmrValue> {
        val items = v.asList() ?: badRecord("invalid $label$suffix")
        if (size != null && items.size != size) badRecord("invalid $label arity")
        return items
    }

    /** Decode the [pk, score] pairs of a search. */
    internal fun <T> decodeHits(hits: List<AdmrValue>, label: String, make: (Long, Double) -> T): List<T> = hits.map { hit ->
        val pair = fields(hit, label, 2)
        make(
            pair[0].asInt() ?: badRecord("invalid $label pk"),
            pair[1].asDouble() ?: badRecord("invalid $label score")
        )
    }

    internal fun decodeLongList(v: AdmrValue): List<Long> = decodeList(v, "int", AdmrValue::asInt)

    internal fun decodeStringList(v: AdmrValue): List<String> = decodeList(v, "string", AdmrValue::asString)

    private inline fun <T : Any> decodeList(v: AdmrValue, type: String, get: (AdmrValue) -> T?): List<T> =
        (v.asList() ?: badRecord("expected $type list")).map { get(it) ?: badRecord("expected $type") }

    private fun checkReadable(wire: ByteBuffer, end: Int, size: Int, what: String) {
        if (size < 0 || size > end - wire.position()) badRecord("ADMR truncated$what")
    }

    private fun readLength(wire: ByteBuffer, end: Int, what: String): Int {
        checkReadable(wire, end, Int.SIZE_BYTES, " $what len")
        return wire.int
    }

    private inline fun readBlob(
        wire: ByteBuffer, end: Int, kind: String, decode: (Int, Int) -> AdmrValue
    ): AdmrValue {
        val count = readLength(wire, end, kind)
        checkReadable(wire, end, count, " $kind")
        val cursor: Buffer = wire
        val pos = cursor.position()
        return decode(pos, count).also { cursor.position(pos + count) }
    }

    private fun decodeValue(wire: ByteBuffer, end: Int, depth: Int): AdmrValue {
        if (depth > AdmpWire.MAX_DEPTH) badRecord("ADMR nesting too deep")
        checkReadable(wire, end, 1, "")
        val tag = wire.get().toInt() and 0xFF
        return when (tag) {
            AdmpWire.TAG_NULL -> AdmrValue.Null
            AdmpWire.TAG_FALSE -> AdmrValue.BoolVal(false)
            AdmpWire.TAG_TRUE -> AdmrValue.BoolVal(true)
            AdmpWire.TAG_INT -> {
                checkReadable(wire, end, Long.SIZE_BYTES, " int")
                AdmrValue.IntVal(AlienDB.validateSigned61(wire.long))
            }
            AdmpWire.TAG_REAL -> {
                checkReadable(wire, end, Long.SIZE_BYTES, " f64")
                val d = wire.double
                if (!d.isFinite()) badRecord("ADMR non-finite f64")
                AdmrValue.DoubleVal(d)
            }
            AdmpWire.TAG_STRING -> readBlob(wire, end, "str") { pos, count ->
                try {
                    // A fresh decoder reports malformed UTF-8 by default.
                    val bytes = ByteBuffer.wrap(wire.array(), pos, count)
                    AdmrValue.StringVal(Charsets.UTF_8.newDecoder().decode(bytes).toString())
                } catch (_: CharacterCodingException) {
                    badRecord("ADMR invalid UTF-8")
                }
            }
            AdmpWire.TAG_BYTES -> readBlob(wire, end, "bytes") { pos, count ->
                AdmrValue.BytesVal(wire.array().copyOfRange(pos, pos + count))
            }
            AdmpWire.TAG_LIST -> {
                val count = readLength(wire, end, "list")
                if (count < 0 || count > AdmpWire.MAX_LIST_ITEMS || count > end - wire.position()) {
                    badRecord("ADMR invalid list count")
                }
                AdmrValue.ListVal(List(count) { decodeValue(wire, end, depth + 1) })
            }
            else -> badRecord("ADMR unknown tag $tag")
        }
    }
}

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
    private val dbExecutor: ExecutorService = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "AlienDB-Mobile").apply {
            isDaemon = true
            dbThread = this
        }
    }
    private val dbDispatcher: ExecutorCoroutineDispatcher = dbExecutor.asCoroutineDispatcher()

    private val lifecycleState = AtomicInteger(STATE_OPEN)
    /** Completes when the only teardown has ended. [teardownError] is final from then on. */
    private val teardownEnd = Job()
    @Volatile
    private var teardownError: Throwable? = null
    private var shellHandle: Long = 0L
    @Volatile
    private var dbHandle: Long = 0L
    private var hasOpenHandle: Boolean = false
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
        private const val STATE_OPEN: Int = 0
        private const val STATE_CLOSING: Int = 1
        private const val STATE_TEARDOWN: Int = 2
        private const val STATE_CLOSED: Int = 3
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

        /** Alias for create(context) computing <Context.dataDir>/no_backup/AlienDB-Mobile-v1/. */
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
            if (value < MIN_SIGNED_61 || value > MAX_SIGNED_61) {
                badArg("Integer $value outside Alien signed 61-bit range [$MIN_SIGNED_61, $MAX_SIGNED_61]")
            }
            return value
        }

        /** Validate an AlienTouch touch.bridge.db.v1 store-id (1..64 ASCII bytes, strict [A-Za-z0-9_-]). */
        fun validateBridgeStoreId(storeId: String) {
            validateName(storeId, MAX_BRIDGE_STORE_ID_BYTES, "store-id",
                "touch.bridge.db.v1 store-id '$storeId' violates 1..64 byte limit")
            checkStatus(AlienDBNative.nativeValidateBridgeStoreId(storeId)) {
                "native rejected bridge store-id '$storeId'"
            }
        }

        /** Validate an AlienTouch touch.bridge.db.v1 query-tag (1..64 ASCII [A-Za-z0-9_.:-], no '..'). */
        fun validateBridgeQueryTag(queryTag: String) {
            validateName(queryTag, MAX_BRIDGE_STORE_ID_BYTES, "query-tag",
                "touch.bridge.db.v1 query-tag '$queryTag' violates 1..64 byte limit", queryTag = true)
        }

        private fun validateName(
            value: String, maxBytes: Int, label: String, lengthError: String, queryTag: Boolean = false
        ) {
            val bytes = value.toByteArray(Charsets.UTF_8)
            if (bytes.isEmpty() || bytes.size > maxBytes) badArg(lengthError)
            var prev = '\u0000'
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                val c = b.toChar()
                if (queryTag && c == '.' && prev == '.') badArg("query-tag cannot contain '..'")
                if (c !in AdmpWire.NAME_CHARS && !(queryTag && (c == '.' || c == ':'))) {
                    badArg("$label contains invalid ASCII byte $b")
                }
                prev = c
            }
        }
    }

    private fun requireOpenState(message: String = "AlienDB instance is closing or shut down") {
        if (lifecycleState.get() != STATE_OPEN) throw AlienDBException(AlienDBStatus.POISONED, message)
    }

    private suspend fun <T> runOnDbThread(block: () -> T): T {
        requireOpenState()
        return try {
            withContext(dbDispatcher) {
                requireOpenState()
                block()
            }
        } catch (e: RejectedExecutionException) {
            throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance has been shut down")
        } catch (e: CancellationException) {
            requireOpenState("AlienDB instance has been shut down")
            throw e
        }
    }

    /** Run `call` with the open handle on the database thread, or fail with the given status without one. */
    private suspend fun <T> withHandle(missing: AlienDBStatus = AlienDBStatus.NOT_OPEN, call: (Long) -> T): T =
        runOnDbThread { call(requireOpenHandleLocked(missing)) }

    /** Read a scalar from a native call that returns a separate status. */
    private inline fun nativeLong(call: (LongArray) -> Int): Long {
        val out = LongArray(1)
        checkStatus(call(out))
        return out[0]
    }

    /** The bytes of a native call that puts its status first in `out`. `loss` tells after the call what it lost. */
    private fun nativeBytes(
        out: IntArray = IntArray(1), loss: () -> AlienDBDurabilityLossEvent? = { null }, call: (IntArray) -> ByteArray?
    ): ByteArray {
        val bytes = call(out)
        val lost = loss()
        if (bytes == null || out[0] != AlienDBStatus.OK.code) throw statusError(out[0], lossText(out[0], lost))
        return bytes
    }

    /**
     * Run a native open of `name`, which fills its status, writable and degraded flags, on the database thread, and
     * keep its handle. A caller cancelled while it runs never receives the result, so close the handle again: otherwise
     * the next open fails with LOCKED.
     */
    private suspend fun openOnDbThread(name: String, open: (IntArray) -> Long): AlienDBOpenResult {
        var opened = 0L
        try {
            return runOnDbThread {
                validateDatabaseName(name)
                if (dbHandle != 0L) {
                    throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
                }
                val outFlags = IntArray(3)
                val handle = open(outFlags)
                if (handle <= 0L || outFlags[0] != AlienDBStatus.OK.code) throw statusError(outFlags[0])
                dbHandle = handle
                opened = handle
                synchronized(subscribersLock) { hasOpenHandle = true }
                val outGen = LongArray(1)
                AlienDBNative.nativeDbManifestGeneration(handle, outGen)
                AlienDBOpenResult(
                    writable = outFlags[1] != 0,
                    durabilityDegraded = outFlags[2] != 0,
                    manifestGeneration = outGen[0]
                )
            }
        } catch (e: CancellationException) {
            if (opened != 0L) {
                withContext(NonCancellable) {
                    try {
                        runOnDbThread { if (dbHandle == opened) closeDbHandleLocked()?.let { e.addSuppressed(it) } }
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
        if (shellHandle != 0L) return shellHandle
        val outStatus = IntArray(1)
        val created = AlienDBNative.nativeShellCreate(
            rootDir.path,
            containerDir.path,
            processBudgetBytes,
            maxOpenSlots,
            outStatus
        )
        if (created <= 0L || outStatus[0] != AlienDBStatus.OK.code) throw statusError(outStatus[0])
        shellHandle = created
        return created
    }

    private fun validateDatabaseName(name: String) =
        validateName(name, MAX_DATABASE_NAME_BYTES, "database name", "database name length out of bounds (1..120)")

    private fun deliverDurabilityLoss(event: AlienDBDurabilityLossEvent) {
        val snapshot = synchronized(subscribersLock) { durabilitySubscribers.keys.toList() }
        snapshot.forEach { it.trySend(event) }
    }

    private fun closeAllObservationFlows() {
        val ended = synchronized(subscribersLock) {
            hasOpenHandle = false
            (liveSubscribers.keys + durabilitySubscribers.keys).also {
                liveSubscribers.clear()
                durabilitySubscribers.clear()
            }
        }
        ended.forEach { it.close() }
    }

    private fun closeDbHandleLocked(): Throwable? {
        val h = dbHandle
        dbHandle = 0L
        val lossRange = LongArray(3)
        val rc = if (h != 0L) AlienDBNative.nativeDbCloseWithLoss(h, lossRange) else AlienDBStatus.OK.code
        val loss = if (lossRange[0] != 0L) AlienDBDurabilityLossEvent(lossRange[1], lossRange[2]) else null
        loss?.let { deliverDurabilityLoss(it) }
        closeAllObservationFlows()
        liveGenerations.clear()
        if (rc == AlienDBStatus.OK.code) return null
        return statusError(rc, lossText(rc, loss) ?: "AlienDB close failed: ${AlienDBStatus.fromCode(rc).name} ($rc)")
    }

    private fun lossText(rc: Int, loss: AlienDBDurabilityLossEvent?): String? =
        if (rc != AlienDBStatus.DURABILITY_LOST.code || loss == null) null
        else "AlienDB durability lost for LSN range ${loss.fromLsn}..${loss.toLsn}"

    /** Run a native create, which gets the shell and its status to fill. A bad name or size never starts the shell. */
    private suspend fun createOnDbThread(
        name: String, createRequest: ByteArray, create: (Long, IntArray) -> ByteArray?
    ): ByteArray = runOnDbThread {
        validateDatabaseName(name)
        checkRequestSize(createRequest, "create request")
        val shell = ensureShellLocked()
        nativeBytes { create(shell, it) }
    }

    /** Create a new database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun create(
        name: String,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = createOnDbThread(name, createRequest) { shell, outStatus ->
        AlienDBNative.nativeDbCreate(shell, name, durabilityMode.code, heapBudgetBytes, createRequest, outStatus)
    }

    /** Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only). */
    suspend fun setMmapEnabled(enabled: Boolean) = runOnDbThread {
        checkStatus(AlienDBNative.nativeSetMmapEnabled(ensureShellLocked(), enabled))
    }

    /** Return whether POSIX mmap is currently enabled on this shell. */
    suspend fun mmapEnabled(): Boolean = runOnDbThread { AlienDBNative.nativeMmapEnabled(ensureShellLocked()) }

    /** Open an existing database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun open(name: String, requireWritable: Boolean = true): AlienDBOpenResult =
        openOnDbThread(name) { AlienDBNative.nativeDbOpen(ensureShellLocked(), name, requireWritable, it) }

    /**
     * Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
     * via the versioned adm_db_open_with_opts2 ABI. A corrupt open after downgrade must never trigger recreation.
     */
    suspend fun open(name: String, options: OpenOptions): AlienDBOpenResult =
        openOnDbThread(name) { outFlags ->
            val defsBytes = SearchDef.encodeOpenDefs(options.searchDefs)
            AlienDBNative.nativeOpenWithOpts2(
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
            if (segFormat != SegFormat.V1 && segFormat != SegFormat.V2) badArg("segFormat must be V1 or V2")
            checkStatus(AlienDBNative.nativeSetSegFormat(requireOpenHandleLocked(), segFormat.code))
        }

    /** Create a new ADME v1 sealed database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun createSealed(
        name: String,
        seal: SealConfig,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = createOnDbThread(name, createRequest) { shell, outStatus ->
        AlienDBNative.nativeDbCreateSealed(
            shell,
            name,
            durabilityMode.code,
            heapBudgetBytes,
            seal.dbId,
            seal.dekAtRest,
            seal.groupId,
            seal.dekSync,
            createRequest,
            outStatus
        )
    }

    /** Open an existing ADME v1 sealed database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Boolean = true
    ): AlienDBOpenResult = openOnDbThread(name) {
        AlienDBNative.nativeDbOpenSealed(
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
    private fun requireOpenHandleLocked(status: AlienDBStatus = AlienDBStatus.NOT_OPEN): Long =
        if (dbHandle != 0L) dbHandle else throw AlienDBException(status, "database handle is not open")

    /** Return the authenticated manifest generation of the currently open database handle. */
    suspend fun manifestGeneration(): Long = withHandle { h ->
        nativeLong { AlienDBNative.nativeDbManifestGeneration(h, it) }
    }

    /** Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncSeal(direction: Int, rawAdmc: ByteArray): ByteArray = withHandle { h ->
        nativeBytes { AlienDBNative.nativeDbSyncSeal(h, direction, rawAdmc, it) }
    }

    /** Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncOpen(expectedDir: Int, sealedEnv: ByteArray): ByteArray = withHandle { h ->
        nativeBytes { AlienDBNative.nativeDbSyncOpen(h, expectedDir, sealedEnv, it) }
    }

    /** Run a sealed sync call, whose meta values are its status, its kind or changed flag and its clock-skew flag. */
    private fun sealedSync(call: (IntArray) -> ByteArray?): AlienDBSealedSyncResult {
        val outMeta = IntArray(3)
        val outEnv = nativeBytes(outMeta, call = call)
        return AlienDBSealedSyncResult(outEnvelope = outEnv, kindOrChanged = outMeta[1], clockSkew = outMeta[2] != 0)
    }

    /** Initiate one ADME v1 sealed sync pass, returning a sealed SyncReq envelope. */
    suspend fun syncPassSealed(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSealedSyncResult = withHandle { h ->
        validateSigned61(passId)
        validateSigned61(budgetRoundTrips)
        sealedSync { AlienDBNative.nativeDbSyncPassSealed(h, peerId, passId, budgetRoundTrips, it) }
    }

    /** Execute one ADME v1 sealed sync step with direction separation inferred from role (0 = responder, 1 = initiator). */
    suspend fun syncStepSealed(
        role: Int,
        peerId: String,
        inSealedEnv: ByteArray,
        physicalTimeMs: Long = 0L,
        maxRespRows: Long = 256L
    ): AlienDBSealedSyncResult = withHandle { h ->
        if (role != 0 && role != 1) badArg("syncStepSealed role must be 0 or 1")
        validateSigned61(physicalTimeMs)
        validateSigned61(maxRespRows)
        sealedSync {
            AlienDBNative.nativeDbSyncStepSealed(h, role, peerId, inSealedEnv, physicalTimeMs, maxRespRows, it)
        }
    }

    /**
     * Execute one framed ADMQ request on the open database handle and return the ADMR response.
     * Rejects raw storage-pump / storage-report opcodes (16, 48..51, 64..69).
     */
    suspend fun execRaw(request: ByteArray): ByteArray = withHandle { h ->
        checkRequestSize(request, "request")
        checkRawOpcode(request)
        pumpLocked { AlienDBNative.nativeDbExecRaw(h, request, it) }
    }

    private fun checkRequestSize(request: ByteArray, label: String) {
        if (request.isEmpty() || request.size > MAX_REQUEST_BYTES) badArg("$label exceeds 16 MiB ADMQ limit")
    }

    private fun checkRawOpcode(request: ByteArray) {
        if (request.size < AdmpWire.HEADER_BYTES) return
        val wire = littleEndian(request)
        val op = wire.getInt(AdmpWire.HEADER_BYTES - Int.SIZE_BYTES)
        if (op == AlienDBOp.WRITE || op in AlienDBOp.SYNC_CREATE_GROUP..AlienDBOp.SYNC_STEP ||
            op in AdmpWire.FIRST_REPORT_OP..AdmpWire.LAST_REPORT_OP
        ) {
            badArg("raw storage-pump/storage-report opcode $op disallowed in execRaw")
        }
        val bodyAt = AdmpWire.HEADER_BYTES
        val countAt = bodyAt + 1
        val actionTagAt = countAt + Int.SIZE_BYTES
        val actionAt = actionTagAt + 1
        if (op == AlienDBOp.MAINTAIN && request.size >= actionAt + Long.SIZE_BYTES &&
            wire.getInt(0) == AdmpWire.REQUEST_MAGIC &&
            request[bodyAt].toInt() == AdmpWire.TAG_LIST && wire.getInt(countAt) >= 1 &&
            request[actionTagAt].toInt() == AdmpWire.TAG_INT
        ) {
            val act = wire.getLong(actionAt)
            if (act == 1L || act == 2L) badArg("raw OP-MAINTAIN action $act disallowed in execRaw; use maintainCheckpoint()")
        }
    }

    /** Run a typed request and return the values of its answer, of which there must be `size` if that is given. */
    private suspend fun exec(op: Int, operation: String, request: AdmqValue, size: Int? = null): List<AdmrValue> =
        AdmrCodec.answer(execRaw(AdmqValue.encodeRequest(op, request)), operation, size)

    /** Deliver the loss of the last call and return it. */
    private fun pollLossLocked(): AlienDBDurabilityLossEvent? {
        val range = LongArray(2)
        if (AlienDBNative.nativePollDurabilityLoss(dbHandle, range) <= 0) return null
        return AlienDBDurabilityLossEvent(range[0], range[1]).also { deliverDurabilityLoss(it) }
    }

    /** The answer of a native call that may lose frames. Observers and the error get the range of a loss. */
    private fun pumpLocked(call: (IntArray) -> ByteArray?): ByteArray =
        nativeBytes(loss = { pollLossLocked() }, call = call)

    private fun sampleFreeBytesLocked(): Long {
        if (dbHandle == 0L || shellHandle == 0L) return 0
        val out = LongArray(1)
        if (AlienDBNative.nativeFreeSpaceBytes(shellHandle, out) != AlienDBStatus.OK.code) return 0
        return minOf(out[0], MAX_SIGNED_61)
    }

    /** Allocate a non-zero 60-bit random primary key via OP-NEW-ID. */
    suspend fun newId(): Long {
        val rnd = AlienDBNative.nativeRandomBytes(8)
            ?: throw AlienDBException(AlienDBStatus.IO, "failed to generate random bytes")
        return exec(AlienDBOp.NEW_ID, "newId", admqList(admq(rnd))).long(0, "newId pk")
    }

    /** Execute one durable write batch via nativeDbWriteRaw (append + OP-PERSISTED + optional flush + OP-FLUSHED). */
    suspend fun write(
        ops: List<AlienDBWriteOp>,
        physicalTimeMs: Long = 0L,
        flush: Boolean = false
    ): AlienDBWriteResult = withHandle(AlienDBStatus.BAD_ARG) { h ->
        if (ops.isEmpty()) badArg("write ops cannot be empty")
        val freeBytes = sampleFreeBytesLocked()
        val time = if (physicalTimeMs > 0L) listOf(admq(physicalTimeMs)) else emptyList()
        val reqBody = listOf(admq(ops.map { it.toAdmq() }), admq(freeBytes)) + time
        val req = AdmqValue.encodeRequest(AlienDBOp.WRITE, admq(reqBody))
        val resp = pumpLocked { AlienDBNative.nativeDbWriteRaw(h, req, flush, it) }
        val items = AdmrCodec.fields(AdmrCodec.decodeOkBody(resp), "write response", 3)
        AlienDBWriteResult(
            publishedLsn = items.long(0, "publishedLsn"),
            durableFrontier = items.long(1, "durableFrontier"),
            dirtySubscriptionIds = AdmrCodec.decodeLongList(items[2])
        )
    }

    /** Flush any pending appended frames in the active log (zero syscalls in none mode). */
    suspend fun flush(): Long = withHandle(AlienDBStatus.BAD_ARG) { h ->
        nativeLong { out -> AlienDBNative.nativeDbFlush(h, out).also { pollLossLocked() } }
    }

    /** Point-read a single row by (tableId, pk) via OP-GET. */
    suspend fun get(tableId: Long, pk: Long): AlienDBRow? {
        val items = exec(AlienDBOp.GET, "get", admqList(admq(tableId), admq(pk)), 2)
        val found = items[0].asBool() ?: badRecord("invalid get found flag")
        if (!found || items[1] is AdmrValue.Null) return null
        return AdmrCodec.decodeRow(items[1])
    }

    /** Execute an AQL query spec list via OP-QUERY. */
    suspend fun query(spec: List<AdmqValue>): AlienDBQueryResult {
        val items = exec(AlienDBOp.QUERY, "query", admq(spec))
        if (items.size < 5) badRecord("invalid query arity")
        // A page of rows has 7 values. Any other answer is left to the caller in rawBody.
        val isPage = items.size == 7
        return AlienDBQueryResult(
            handleId = items.long(0, "query hid"),
            lsn = items.long(1, "query lsn"),
            rows = if (isPage) items.list(2, "query rows").map { AdmrCodec.decodeRow(it) } else emptyList(),
            hasMore = isPage && items.flag(3),
            nextPk = if (isPage) items.long(4) else 0L,
            workCharged = items.long(if (isPage) 5 else 3),
            heapCharged = items.long(if (isPage) 6 else 4),
            rawBody = items
        )
    }

    /** Run instant BM25 search via OP-SEARCH (search/full profiles). */
    suspend fun search(
        tableId: Long,
        query: String,
        k: Long,
        allPrefix: Boolean = false,
        unrankedOnly: Boolean = false
    ): AlienDBSearchResult {
        val request = admqList(admq(tableId), admq(query), admq(k), admq(allPrefix), admq(unrankedOnly))
        val items = exec(AlienDBOp.SEARCH, "search", request, 5)
        return AlienDBSearchResult(
            handleId = items.long(0, "search hid"),
            lsn = items.long(1, "search lsn"),
            hits = if (unrankedOnly) emptyList()
            else AdmrCodec.decodeHits(items.list(2, "search hits"), "hit", ::AlienDBSearchHit),
            pks = if (unrankedOnly) AdmrCodec.decodeLongList(items[2]) else emptyList(),
            cacheHit = items.flag(3),
            indexGen = items.long(4)
        )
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
        fun ids(pks: List<Long>?): AdmqValue = pks?.let { admq(it.map(AdmqValue::IntVal)) } ?: AdmqValue.Null
        val request = admqList(
            admq(structId),
            admq(vector.map(AdmqValue::DoubleVal)),
            admq(k),
            admq(efSearch),
            admq(exact),
            ids(allowedPks),
            ids(bm25Pks),
            AdmqValue.DoubleVal(rrfK)
        )
        val hits = exec(AlienDBOp.VECTOR_SEARCH, "vectorSearch", request).list(0, "vectorSearch hits")
        return AdmrCodec.decodeHits(hits, "vec hit", ::AlienDBVectorHit)
    }

    /** Request cooperative cancellation of an in-flight or upcoming maintainCheckpoint() from any thread. */
    fun requestCheckpointCancel() {
        dbHandle.let { if (it != 0L) AlienDBNative.nativeRequestCheckpointCancel(it) }
    }

    /** Return the number of live POSIX-mmap-backed segments currently attached to this open handle. */
    suspend fun mappedSegmentCount(): Int = withHandle { h ->
        AlienDBNative.nativeMappedSegmentCount(h).also { if (it < 0) badArg("failed to read mapped segment count") }
    }

    /**
     * Encode a registered HNSW vector sidecar into an ADMH v1 / ADMV snapshot (OP-MAINTAIN action 25).
     * Inline ADMR export is bounded at [MAX_INLINE_VECTOR_EXPORT_BYTES] (4,194,274 bytes, matching ADM_ADMR_MAX_BYTES = 4,194,304).
     */
    suspend fun saveVectorIndex(structId: Long): ByteArray {
        validateSigned61(structId)
        if (structId < 1L) badArg("structId must be >= 1")
        val request = admqList(admq(25L), admq(structId))
        return exec(AlienDBOp.MAINTAIN, "saveVectorIndex", request, 1)[0].asBytes()
            ?: badRecord("invalid saveVectorIndex payload")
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
        validateSigned61(structId)
        validateSigned61(maxBytes)
        if (tableId != null) {
            validateSigned61(tableId)
            if (tableId < 1L) badArg("tableId must be >= 1")
        }
        if (structId < 1L || maxBytes < 1L || snapshot.isEmpty()) badArg("invalid loadVectorIndex arguments")
        if (snapshot.size > MAX_REQUEST_BYTES - 128) badArg("vector snapshot exceeds 16 MiB ADMQ limit")
        val args = listOfNotNull(admq(26L), admq(structId), admq(maxBytes), admq(snapshot), tableId?.let { admq(it) })
        val items = exec(AlienDBOp.MAINTAIN, "loadVectorIndex", admq(args), 2)
        return AlienDBVectorLoadResult(
            liveCount = items.long(0, "loadVectorIndex liveCount"),
            shardCount = items.long(1, "loadVectorIndex shardCount")
        )
    }

    /** Run a complete durable checkpoint via nativeDbMaintainCheckpoint. */
    suspend fun maintainCheckpoint(): AlienDBCheckpointResult = withHandle(AlienDBStatus.BAD_ARG) { h ->
        val outer = AdmrCodec.answer(pumpLocked { AlienDBNative.nativeDbMaintainCheckpoint(h, it) }, "checkpoint")
        val obs = outer.firstOrNull()?.let { AdmrCodec.decodeStringList(it) } ?: emptyList()
        AlienDBCheckpointResult(obs)
    }

    /** Query engine and handle counters via OP-STATS. */
    suspend fun stats(): AlienDBStats {
        val items = exec(AlienDBOp.STATS, "stats", AdmqValue.Null)
        // An open database answers with two lists: 8 values with its first counters, and 6 more counters.
        val lists = items.mapNotNull { it.asList() }
        val isOpen = items.size == 2 && lists.map { it.size } == listOf(8, 6)
        val values = if (isOpen) lists.flatten() else items.take(6)
        return AlienDBStats(
            phase = values.long(0),
            profile = values.long(1),
            durMode = values.long(2),
            durClass = values.long(3),
            readOnly = values.flag(4),
            poisoned = values.flag(5),
            publishedLsn = values.long(6),
            durableFrontier = values.long(7),
            cutLsn = values.long(8),
            nextLsn = values.long(9),
            manifestGen = values.long(10),
            activeLogSeq = values.long(11),
            liveBytes = values.long(12),
            dirtySubscriptions = values.long(13)
        )
    }

    /** Poll dirty live subscriptions and handle status flags via OP-POLL. */
    suspend fun poll(): AlienDBPollResult {
        val items = exec(AlienDBOp.POLL, "poll", AdmqValue.Null, 4)
        return AlienDBPollResult(
            dirtyIds = AdmrCodec.decodeLongList(items[0]),
            poisoned = items.flag(1),
            readOnly = items.flag(2),
            rebuildFencePending = items.flag(3)
        )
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
        val items = sync(op, operation, 4) { admqList(admq(groupId), admq(freeBytes ?: sampleFreeBytesLocked())) }
        return AlienDBSyncBindResult(groupId = items.long(0), lsn = items.long(1), flushBeforePublish = items.flag(3))
    }

    /** [exec] for a sync request whose effects have to be durable. The DB thread makes the request. */
    private suspend fun sync(op: Int, operation: String, size: Int, request: () -> AdmqValue): List<AdmrValue> =
        withHandle(AlienDBStatus.BAD_ARG) { h ->
            val req = AdmqValue.encodeRequest(op, request())
            AdmrCodec.answer(pumpLocked { AlienDBNative.nativeDbSyncStepDurable(h, req, it) }, operation, size)
        }

    /** The requester's view of a sync answer. */
    private fun passStep(items: List<AdmrValue>) = AlienDBSyncPassStep(
        kind = items.long(0),
        wire = items[1].asBytes(),
        clockSkew = items.flag(2),
        stageLsn = items.long(3)
    )

    /** Start or resume a CRDT requester sync pass via OP-SYNC-PASS. */
    suspend fun syncPass(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSyncPassStep = passStep(
        sync(AlienDBOp.SYNC_PASS, "syncPass", 6) { admqList(admq(peerId), admq(passId), admq(budgetRoundTrips)) }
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
        admqList(
            admq(role),
            admq(peerId),
            admq(wire),
            admq(physicalTimeMs),
            admq(maxRespRows),
            admq(freeBytes ?: sampleFreeBytesLocked())
        )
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
        return AlienDBSyncRespondResult(
            responseWire = items[0].asBytes(),
            changed = items.flag(1),
            clockSkew = items.flag(2),
            stageLsn = items.long(3)
        )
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
        exec(AlienDBOp.SYNC_ABORT, "syncAbort", admqList(admq(peerId))).long(0)

    /**
     * Run the clean close fence on the open database handle, cancelling any in-flight checkpoint first.
     * A cancelled caller waits for it like any other and gets no CancellationException, as in [shutdown].
     */
    suspend fun closeDatabase() {
        requestCheckpointCancel()
        withContext(NonCancellable) {
            runOnDbThread {
                closeDbHandleLocked()?.let { throw it }
            }
        }
    }

    /** Destroy a database by name under lifecycle exclusion (S9). */
    suspend fun destroy(name: String) = runOnDbThread {
        validateDatabaseName(name)
        checkStatus(AlienDBNative.nativeDbDestroy(ensureShellLocked(), name))
    }

    /** Detect the platform durability class for the storage root. */
    suspend fun detectDurabilityClass(): AlienDBDurabilityClass = runOnDbThread {
        val outClass = IntArray(1)
        checkStatus(AlienDBNative.nativeDetectDurabilityClass(ensureShellLocked(), outClass))
        AlienDBDurabilityClass.fromCode(outClass[0])
    }

    /** Query available storage bytes for the storage root. */
    suspend fun freeSpaceBytes(): Long = runOnDbThread {
        nativeLong { AlienDBNative.nativeFreeSpaceBytes(ensureShellLocked(), it) }
    }

    /** Return the compiled engine profile level (0=local, 1=core, 2=search, 3=full; -1 on invalid shell). */
    suspend fun profileLevel(): Int = runOnDbThread { AlienDBNative.nativeProfileLevel(ensureShellLocked()) }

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
            checkStatus(AlienDBNative.nativeEmitLiveHint(storeId, queryTag, generation)) {
                "native rejected bridge live hint"
            }
            val key = "$storeId\u0000$queryTag"
            val prev = liveGenerations[key] ?: -1L
            if (generation >= prev) {
                if (!liveGenerations.containsKey(key) && liveGenerations.size >= MAX_LIVE_GENERATION_ENTRIES) {
                    liveGenerations.minByOrNull { it.value }?.let { liveGenerations.remove(it.key) }
                }
                liveGenerations[key] = generation
                val hint = AlienDBLiveHint(storeId, queryTag, generation)
                val targets = synchronized(subscribersLock) { liveSubscribers.filterValues { it == queryTag }.keys }
                targets.forEach { it.trySend(hint) }
            }
        }

    /** Start the teardown, unless a caller already did. True for the caller that did, who also gets its error. */
    private fun beginTeardown(): Boolean {
        if (!lifecycleState.compareAndSet(STATE_OPEN, STATE_CLOSING)) {
            return false
        }
        try {
            requestCheckpointCancel()
            dbExecutor.execute { runTeardown() }
        } catch (e: Throwable) {
            // Unless a callback on the database thread has just run the teardown, nothing can: end the wait for it.
            if (lifecycleState.compareAndSet(STATE_CLOSING, STATE_TEARDOWN)) {
                teardownError = e
                endTeardown()
            }
        }
        return true
    }

    /** Close the database and destroy the shell on the database thread. Only the first call does anything. */
    private fun runTeardown() {
        if (!lifecycleState.compareAndSet(STATE_CLOSING, STATE_TEARDOWN)) {
            return
        }
        teardownError = try { closeDbHandleLocked() } catch (e: Throwable) { e }
        try {
            // Any error but LOCKED frees the shell.
            val shell = shellHandle
            shellHandle = 0L
            val rc = if (shell != 0L) AlienDBNative.nativeShellDestroy(shell) else AlienDBStatus.OK.code
            if (rc != AlienDBStatus.OK.code && teardownError == null) teardownError = statusError(rc)
        } catch (e: Throwable) {
            teardownError = e
        } finally {
            endTeardown()
        }
    }

    private fun endTeardown() {
        lifecycleState.set(STATE_CLOSED)
        try {
            closeAllObservationFlows()
            dbDispatcher.close()
        } finally {
            teardownEnd.complete()
        }
    }

    /**
     * Close any open database, destroy the native shell, terminate all Flows, and shut down the dispatcher.
     * Callers return after that has ended, so a new [AlienDB] can open the database, and the first one gets its error.
     * A cancelled caller waits too and gets no CancellationException, so this is safe in a `finally` block.
     */
    suspend fun shutdown() {
        val first = beginTeardown()
        withContext(NonCancellable) { teardownEnd.join() }
        if (first) teardownError?.let { throw it }
    }

    /**
     * Synchronous [shutdown] for try-with-resources / Kotlin use { ... } blocks. An interrupted caller also waits, and
     * stays interrupted. A callback on the database thread, as in an unconfined collector, runs the teardown itself,
     * or returns at once while the teardown is running.
     */
    override fun close() {
        val first = beginTeardown()
        if (Thread.currentThread() === dbThread) {
            runTeardown()
        } else {
            val ended = CountDownLatch(1)
            teardownEnd.invokeOnCompletion { ended.countDown() }
            var interrupted = false
            while (ended.count != 0L) {
                try {
                    ended.await()
                } catch (_: InterruptedException) {
                    interrupted = true
                }
            }
            if (interrupted) Thread.currentThread().interrupt()
        }
        if (first) teardownError?.let { throw it }
    }
}
