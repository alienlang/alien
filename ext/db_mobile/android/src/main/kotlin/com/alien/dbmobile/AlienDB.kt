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
import java.util.concurrent.atomic.AtomicLong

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
        fun fromCode(code: Int): AlienDBDurabilityClass = when (code) {
            2 -> POWER_SAFE
            1 -> TERMINATION_SAFE
            else -> NONE
        }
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
            throw AlienDBException(AlienDBStatus.BAD_ARG, "invalid SearchDef parameters")
        }
        val seenCols = HashSet<Long>(fields.size)
        val fieldVals = ArrayList<AdmqValue>(fields.size)
        for (f in fields) {
            AlienDB.validateSigned61(f.colIndex)
            if (f.colIndex < 0L || !f.weight.isFinite() || f.weight < 0.0 || f.weight > MAX_FIELD_WEIGHT ||
                !seenCols.add(f.colIndex)
            ) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "invalid or duplicate SearchField")
            }
            fieldVals.add(AdmqValue.ListVal(listOf(AdmqValue.IntVal(f.colIndex), AdmqValue.DoubleVal(f.weight))))
        }
        return AdmqValue.ListVal(
            listOf(
                AdmqValue.IntVal(tableId),
                AdmqValue.IntVal(defVersion),
                AdmqValue.ListVal(fieldVals),
                AdmqValue.BoolVal(hasRank),
                AdmqValue.IntVal(rankCol),
                AdmqValue.BoolVal(rankDesc)
            )
        )
    }

    companion object {
        const val MAX_FIELDS: Int = AdmpWire.MAX_SEARCH_FIELDS
        const val MAX_FIELD_WEIGHT: Double = AdmpWire.MAX_FIELD_WEIGHT

        /** Encode SearchDefs into raw ADMP MvList bytes for AdmOpenOpts.open_defs_mv. */
        fun encodeOpenDefs(defs: List<SearchDef>): ByteArray {
            if (defs.isEmpty()) {
                return ByteArray(0)
            }
            if (defs.size > AdmqValue.MAX_LIST_ITEMS) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "searchDefs exceeds ${AdmqValue.MAX_LIST_ITEMS} items: ${defs.size}"
                )
            }
            val seenTables = HashSet<Long>(defs.size)
            val encoded = ArrayList<AdmqValue>(defs.size)
            for (sd in defs) {
                if (!seenTables.add(sd.tableId)) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "duplicate tableId in searchDefs: ${sd.tableId}")
                }
                encoded.add(sd.toAdmq())
            }
            return AdmqValue.encodeBody(AdmqValue.ListVal(encoded))
        }
    }
}

/** Per-open ADMS verification policy matching AdmOpenOptsV2.open_verify in adm_core.h. */
enum class OpenVerify(val code: Int) {
    DEFAULT(0),
    FULL(1),
    LAZY_BLOCK(2)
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
            AdmpOutput().apply { writeBody(body, this) }.toByteArray()

        /** Encode one ADMQ v1 request envelope with CRC32C trailer. */
        fun encodeRequest(opCode: Int, body: AdmqValue): ByteArray {
            val out = AdmpOutput()
            out.writeInt(AdmpWire.REQUEST_MAGIC)
            out.writeInt(AdmpWire.VERSION)
            out.writeInt(0) // total length patched below
            out.writeInt(opCode)
            writeBody(body, out)
            val totalLen = out.size() + Int.SIZE_BYTES
            if (totalLen > AlienDB.MAX_REQUEST_BYTES) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ request exceeds 16 MiB limit: $totalLen")
            }
            val result = out.toByteArray(totalLen)
            val wire = littleEndian(result)
            val crcAt = result.size - Int.SIZE_BYTES
            wire.putInt(2 * Int.SIZE_BYTES, result.size)
            wire.putInt(crcAt, crc32c(result, 0, crcAt))
            return result
        }

        private fun writeBody(value: AdmqValue, out: AdmpOutput) =
            encodeValue(value, 1, intArrayOf(MAX_BODY_BYTES), out)

        private fun checkLength(kind: String, size: Int, available: Int) {
            if (size > available) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ $kind exceeds remaining request size budget")
            }
        }

        private fun writeSized(tag: Int, bytes: ByteArray, out: AdmpOutput, remaining: IntArray) {
            remaining[0] -= 1 + Int.SIZE_BYTES + bytes.size
            out.write(tag)
            out.writeInt(bytes.size)
            out.write(bytes)
        }

        private fun consumeBudget(needed: Int, remaining: IntArray) {
            if (needed < 0 || needed > remaining[0]) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ body exceeds 16 MiB request size budget")
            }
            remaining[0] -= needed
        }

        private fun encodeValue(v: AdmqValue, depth: Int, remaining: IntArray, out: AdmpOutput) {
            if (depth > MAX_DEPTH) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ nesting exceeds depth $MAX_DEPTH")
            }
            when (v) {
                Null -> {
                    consumeBudget(1, remaining)
                    out.write(AdmpWire.TAG_NULL)
                }
                is BoolVal -> {
                    consumeBudget(1, remaining)
                    out.write(if (v.value) AdmpWire.TAG_TRUE else AdmpWire.TAG_FALSE)
                }
                is IntVal -> {
                    val checked = AlienDB.validateSigned61(v.value)
                    consumeBudget(9, remaining)
                    out.write(AdmpWire.TAG_INT)
                    out.writeLong(checked)
                }
                is DoubleVal -> {
                    if (!v.value.isFinite()) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ requires finite f64 values")
                    }
                    consumeBudget(9, remaining)
                    val canonical = if (v.value == 0.0) 0.0 else v.value
                    out.write(AdmpWire.TAG_REAL)
                    out.writeLong(canonical.toRawBits())
                }
                is StringVal -> {
                    val available = remaining[0] - 1 - Int.SIZE_BYTES
                    checkLength("string", v.value.length, available)
                    val utf8 = v.value.toByteArray(Charsets.UTF_8)
                    checkLength("string", utf8.size, available)
                    writeSized(AdmpWire.TAG_STRING, utf8, out, remaining)
                }
                is BytesVal -> {
                    checkLength("bytes", v.value.size, remaining[0] - 1 - Int.SIZE_BYTES)
                    writeSized(AdmpWire.TAG_BYTES, v.value, out, remaining)
                }
                is ListVal -> {
                    if (v.items.size > MAX_LIST_ITEMS) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ list exceeds $MAX_LIST_ITEMS items")
                    }
                    checkLength("list", v.items.size, remaining[0] - 1 - Int.SIZE_BYTES)
                    remaining[0] -= 1 + Int.SIZE_BYTES
                    out.write(AdmpWire.TAG_LIST)
                    out.writeInt(v.items.size)
                    for (item in v.items) {
                        encodeValue(item, depth + 1, remaining, out)
                    }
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

/** Reuse one scratch word for all little-endian scalars in a request. */
private class AdmpOutput : ByteArrayOutputStream(64) {
    private val word = littleEndian(ByteArray(Long.SIZE_BYTES))

    fun toByteArray(size: Int): ByteArray = buf.copyOf(size)

    fun writeInt(value: Int) = write(word.putInt(0, value).array(), 0, Int.SIZE_BYTES)
    fun writeLong(value: Long) = write(word.putLong(0, value).array(), 0, Long.SIZE_BYTES)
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
        is Insert -> encodeRow(1L, tableId, pk, values)
        is Upsert -> encodeRow(2L, tableId, pk, values)
        is Update -> AdmqValue.ListVal(
            listOf(
                AdmqValue.IntVal(3L),
                AdmqValue.IntVal(tableId),
                AdmqValue.IntVal(pk),
                AdmqValue.ListVal(
                    patches.map { p ->
                        AdmqValue.ListVal(listOf(AdmqValue.IntVal(p.colIndex), p.value))
                    }
                )
            )
        )
        is Delete -> AdmqValue.ListVal(
            listOf(AdmqValue.IntVal(4L), AdmqValue.IntVal(tableId), AdmqValue.IntVal(pk))
        )
    }

    private fun encodeRow(kind: Long, tableId: Long, pk: Long, values: List<AdmqValue>): AdmqValue =
        AdmqValue.ListVal(listOf(AdmqValue.IntVal(kind), AdmqValue.IntVal(tableId),
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(pk), AdmqValue.ListVal(values)))))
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
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR length out of range: ${data.size}")
        }
        val wire = littleEndian(data)
        if (wire.int != AdmpWire.RESPONSE_MAGIC) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR bad magic")
        }
        if (wire.int != AdmpWire.VERSION || wire.int != data.size) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR bad version or total length")
        }
        val end = data.size - Int.SIZE_BYTES
        if (wire.getInt(end) != AdmqValue.crc32c(data, 0, end)) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR CRC32C mismatch")
        }
        val status = wire.int
        val body = decodeValue(wire, end, 1)
        if (wire.position() != end) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR trailing bytes")
        }
        return DecodedResponse(status, body)
    }

    fun decodeOkBody(data: ByteArray): AdmrValue {
        val dec = decodeResponse(data)
        if (dec.status != AdmpWire.OK) {
            val mapped = mapAdmrStatus(dec.status)
            val msg = dec.body.asString() ?: "ADMR error status ${dec.status}"
            val shown = if (mapped == AlienDBStatus.UNKNOWN_STATUS) "$msg (engine status ${dec.status})" else msg
            throw AlienDBException(mapped, shown, dec.status)
        }
        return dec.body
    }

    internal fun mapAdmrStatus(status: Int): AlienDBStatus = AdmpWire.mapStatus(status)

    internal fun decodeRow(v: AdmrValue): AlienDBRow {
        val pair = v.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid row")
        if (pair.size != 2) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid row arity")
        val pk = pair[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid row pk")
        val vals = pair[1].asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid row vals")
        return AlienDBRow(pk, vals)
    }

    internal fun decodeLongList(v: AdmrValue): List<Long> {
        val items = v.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "expected int list")
        return items.map { it.asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "expected int") }
    }

    internal fun decodeStringList(v: AdmrValue): List<String> {
        val items = v.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "expected string list")
        return items.map { it.asString() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "expected string") }
    }

    private fun checkReadable(wire: ByteBuffer, end: Int, size: Int, what: String) {
        if (size < 0 || size > end - wire.position()) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated$what")
        }
    }

    private fun readLength(wire: ByteBuffer, end: Int, what: String): Int {
        checkReadable(wire, end, Int.SIZE_BYTES, " $what len")
        return wire.int
    }

    private fun decodeValue(wire: ByteBuffer, end: Int, depth: Int): AdmrValue {
        if (depth > AdmpWire.MAX_DEPTH) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR nesting too deep")
        }
        checkReadable(wire, end, 1, "")
        val cursor: Buffer = wire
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
                if (!d.isFinite()) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR non-finite f64")
                AdmrValue.DoubleVal(d)
            }
            AdmpWire.TAG_STRING -> {
                val n = readLength(wire, end, "str")
                checkReadable(wire, end, n, " str")
                val pos = wire.position()
                val s = try {
                    // A fresh decoder reports malformed UTF-8 by default.
                    Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(wire.array(), pos, n)).toString()
                } catch (_: CharacterCodingException) {
                    throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR invalid UTF-8")
                }
                cursor.position(pos + n)
                AdmrValue.StringVal(s)
            }
            AdmpWire.TAG_BYTES -> {
                val n = readLength(wire, end, "bytes")
                checkReadable(wire, end, n, " bytes")
                val pos = wire.position()
                val bytes = wire.array().copyOfRange(pos, pos + n)
                cursor.position(pos + n)
                AdmrValue.BytesVal(bytes)
            }
            AdmpWire.TAG_LIST -> {
                val count = readLength(wire, end, "list")
                if (count < 0 || count > AdmpWire.MAX_LIST_ITEMS || count > end - wire.position()) {
                    throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR invalid list count")
                }
                AdmrValue.ListVal(List(count) { decodeValue(wire, end, depth + 1) })
            }
            else -> throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR unknown tag $tag")
        }
    }
}

/** Low-level JNI declarations bound to ext/db_mobile/android/adm_jni.c. */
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
    external fun nativeOpenWithOpts(
        shellHandle: Long,
        dbName: String,
        requireWritable: Boolean,
        mmapOverride: Int,
        searchDefsAdmq: ByteArray?,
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
    external fun nativeSetDurabilityLostCallback(dbHandle: Long, enabled: Boolean): Int

    @JvmStatic
    external fun nativePollDurabilityLoss(dbHandle: Long, outRange: LongArray): Int

    @JvmStatic
    external fun nativeDbClose(dbHandle: Long): Int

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

    private data class LiveSubscriber(
        val queryTag: String,
        val channel: SendChannel<AlienDBLiveHint>
    )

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
    private val nextSubscriberId = AtomicLong(1L)
    private val liveSubscribers = LinkedHashMap<Long, LiveSubscriber>()
    private val durabilitySubscribers = LinkedHashMap<Long, SendChannel<AlienDBDurabilityLossEvent>>()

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
        ): AlienDB {
            val dataDir = context.dataDir
            val rootDir = computeStorageRoot(dataDir)
            return AlienDB(rootDir, dataDir, processBudgetBytes, maxOpenSlots)
        }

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
        ): AlienDB {
            val rootDir = computeStorageRoot(containerDir)
            return AlienDB(rootDir, containerDir, processBudgetBytes, maxOpenSlots)
        }

        /** Compute <dataDir>/no_backup/AlienDB-Mobile-v1 without touching the filesystem. */
        fun computeStorageRoot(dataDir: File): File =
            File(File(dataDir, STORAGE_NO_BACKUP_DIR), STORAGE_ROOT_DIR)

        /** Validate that a Long fits Alien's signed 61-bit fixnum range before ADMQ encoding. */
        fun validateSigned61(value: Long): Long {
            if (value < MIN_SIGNED_61 || value > MAX_SIGNED_61) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "Integer $value outside Alien signed 61-bit range [$MIN_SIGNED_61, $MAX_SIGNED_61]"
                )
            }
            return value
        }

        /** Validate an AlienTouch touch.bridge.db.v1 store-id (1..64 ASCII bytes, strict [A-Za-z0-9_-]). */
        fun validateBridgeStoreId(storeId: String) {
            validateName(storeId, MAX_BRIDGE_STORE_ID_BYTES, "store-id",
                "touch.bridge.db.v1 store-id '$storeId' violates 1..64 byte limit")
            val nativeRc = AlienDBNative.nativeValidateBridgeStoreId(storeId)
            if (nativeRc != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(nativeRc), "native rejected bridge store-id '$storeId'")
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
            if (bytes.isEmpty() || bytes.size > maxBytes) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, lengthError)
            }
            var prev = '\u0000'
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                val c = b.toChar()
                if (queryTag && c == '.' && prev == '.') {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "query-tag cannot contain '..'")
                }
                if (c !in AdmpWire.NAME_CHARS && !(queryTag && (c == '.' || c == ':'))) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "$label contains invalid ASCII byte $b")
                }
                prev = c
            }
        }
    }

    private suspend fun <T> runOnDbThread(block: () -> T): T {
        if (lifecycleState.get() != STATE_OPEN) {
            throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance is closing or shut down")
        }
        return try {
            withContext(dbDispatcher) {
                if (lifecycleState.get() != STATE_OPEN) {
                    throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance is closing or shut down")
                }
                block()
            }
        } catch (e: RejectedExecutionException) {
            throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance has been shut down")
        } catch (e: CancellationException) {
            if (lifecycleState.get() != STATE_OPEN) {
                throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance has been shut down")
            }
            throw e
        }
    }

    /** Check the outcome of a native open, whose flags are status, writable and degraded, and keep its handle. */
    private fun adoptOpenedLocked(opened: Long, outFlags: IntArray): AlienDBOpenResult {
        if (opened <= 0L || outFlags[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outFlags[0]))
        }
        dbHandle = opened
        synchronized(subscribersLock) {
            hasOpenHandle = true
        }
        val outGen = LongArray(1)
        AlienDBNative.nativeDbManifestGeneration(opened, outGen)
        return AlienDBOpenResult(
            writable = outFlags[1] != 0,
            durabilityDegraded = outFlags[2] != 0,
            manifestGeneration = outGen[0]
        )
    }

    /**
     * Run an open on the database thread. A caller cancelled while it runs never receives the result, so close the
     * handle again: otherwise the next open fails with LOCKED.
     */
    private suspend fun openOnDbThread(block: () -> AlienDBOpenResult): AlienDBOpenResult {
        var opened = 0L
        try {
            return runOnDbThread { block().also { opened = dbHandle } }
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
        if (lifecycleState.get() != STATE_OPEN) {
            throw AlienDBException(AlienDBStatus.POISONED, "AlienDB instance is closing or shut down")
        }
        if (shellHandle != 0L) {
            return shellHandle
        }
        val outStatus = IntArray(1)
        val created = AlienDBNative.nativeShellCreate(
            rootDir.path,
            containerDir.path,
            processBudgetBytes,
            maxOpenSlots,
            outStatus
        )
        if (created <= 0L || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        shellHandle = created
        return created
    }

    private fun validateDatabaseName(name: String) =
        validateName(name, MAX_DATABASE_NAME_BYTES, "database name", "database name length out of bounds (1..120)")

    private fun deliverDurabilityLoss(event: AlienDBDurabilityLossEvent) {
        val snapshot = synchronized(subscribersLock) {
            durabilitySubscribers.values.toList()
        }
        for (ch in snapshot) {
            ch.trySend(event)
        }
    }

    private fun closeAllObservationFlows() {
        val liveList: List<SendChannel<AlienDBLiveHint>>
        val durList: List<SendChannel<AlienDBDurabilityLossEvent>>
        synchronized(subscribersLock) {
            hasOpenHandle = false
            liveList = liveSubscribers.values.map { it.channel }
            liveSubscribers.clear()
            durList = durabilitySubscribers.values.toList()
            durabilitySubscribers.clear()
        }
        for (ch in liveList) {
            ch.close()
        }
        for (ch in durList) {
            ch.close()
        }
    }

    private fun closeDbHandleLocked(): Throwable? {
        val h = dbHandle
        if (h == 0L) {
            closeAllObservationFlows()
            liveGenerations.clear()
            return null
        }
        dbHandle = 0L
        val lossRange = LongArray(3)
        val rc = AlienDBNative.nativeDbCloseWithLoss(h, lossRange)
        if (lossRange[0] != 0L) {
            deliverDurabilityLoss(AlienDBDurabilityLossEvent(lossRange[1], lossRange[2]))
        }
        closeAllObservationFlows()
        liveGenerations.clear()
        return if (rc != AlienDBStatus.OK.code) {
            val msg = if (rc == AlienDBStatus.DURABILITY_LOST.code && lossRange[0] != 0L) {
                "AlienDB durability lost for LSN range ${lossRange[1]}..${lossRange[2]}"
            } else {
                "AlienDB close failed: ${AlienDBStatus.fromCode(rc).name} ($rc)"
            }
            AlienDBException(AlienDBStatus.fromCode(rc), msg)
        } else {
            null
        }
    }

    /** Create a new database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun create(
        name: String,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = runOnDbThread {
        validateDatabaseName(name)
        if (createRequest.isEmpty() || createRequest.size > MAX_REQUEST_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "create request exceeds 16 MiB ADMQ limit")
        }
        val shell = ensureShellLocked()
        val outStatus = IntArray(1)
        val resp = AlienDBNative.nativeDbCreate(
            shell,
            name,
            durabilityMode.code,
            heapBudgetBytes,
            createRequest,
            outStatus
        )
        if (resp == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        resp
    }

    /** Enable or disable POSIX mmap for subsequent opens on this shell (R1 direct mode only). */
    suspend fun setMmapEnabled(enabled: Boolean) = runOnDbThread {
        val shell = ensureShellLocked()
        val rc = AlienDBNative.nativeSetMmapEnabled(shell, enabled)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
    }

    /** Return whether POSIX mmap is currently enabled on this shell. */
    suspend fun mmapEnabled(): Boolean = runOnDbThread {
        val shell = ensureShellLocked()
        AlienDBNative.nativeMmapEnabled(shell)
    }

    /** Open an existing database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun open(name: String, requireWritable: Boolean = true): AlienDBOpenResult =
        openOnDbThread {
            validateDatabaseName(name)
            if (dbHandle != 0L) {
                throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
            }
            val shell = ensureShellLocked()
            val outFlags = IntArray(3)
            val opened = AlienDBNative.nativeDbOpen(shell, name, requireWritable, outFlags)
            adoptOpenedLocked(opened, outFlags)
        }

    /**
     * Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
     * via the versioned adm_db_open_with_opts2 ABI. A corrupt open after downgrade must never trigger recreation.
     */
    suspend fun open(name: String, options: OpenOptions): AlienDBOpenResult =
        openOnDbThread {
            validateDatabaseName(name)
            if (dbHandle != 0L) {
                throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
            }
            val defsBytes = SearchDef.encodeOpenDefs(options.searchDefs)
            val shell = ensureShellLocked()
            val outFlags = IntArray(3)
            val opened = AlienDBNative.nativeOpenWithOpts2(
                shell,
                name,
                options.requireWritable,
                options.mmapOverride.code,
                options.openVerify.code,
                options.segFormat.code,
                if (defsBytes.isEmpty()) null else defsBytes,
                outFlags
            )
            adoptOpenedLocked(opened, outFlags)
        }

    /**
     * Atomically change the runtime ADMS checkpoint segment format (V1 or V2) on the open handle
     * via adm_db_set_seg_format. Rejects SegFormat.DEFAULT with BAD_ARG.
     */
    suspend fun setSegFormat(segFormat: SegFormat) =
        runOnDbThread {
            if (segFormat != SegFormat.V1 && segFormat != SegFormat.V2) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "segFormat must be V1 or V2")
            }
            val h = requireOpenHandleLocked()
            val rc = AlienDBNative.nativeSetSegFormat(h, segFormat.code)
            if (rc != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(rc))
            }
        }

    /** Create a new ADME v1 sealed database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun createSealed(
        name: String,
        seal: SealConfig,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = runOnDbThread {
        validateDatabaseName(name)
        if (createRequest.isEmpty() || createRequest.size > MAX_REQUEST_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "create request exceeds 16 MiB ADMQ limit")
        }
        val shell = ensureShellLocked()
        val outStatus = IntArray(1)
        val resp = AlienDBNative.nativeDbCreateSealed(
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
        if (resp == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        resp
    }

    /** Open an existing ADME v1 sealed database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun openSealed(
        name: String,
        seal: SealConfig,
        requireWritable: Boolean = true
    ): AlienDBOpenResult = openOnDbThread {
        validateDatabaseName(name)
        if (dbHandle != 0L) {
            throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
        }
        val shell = ensureShellLocked()
        val outFlags = IntArray(3)
        val opened = AlienDBNative.nativeDbOpenSealed(
            shell,
            name,
            requireWritable,
            seal.dbId,
            seal.dekAtRest,
            seal.groupId,
            seal.dekSync,
            seal.minGeneration,
            outFlags
        )
        adoptOpenedLocked(opened, outFlags)
    }

    /** The open handle on the DB thread, else NOT_OPEN. */
    private fun requireOpenHandleLocked(): Long =
        if (dbHandle != 0L) dbHandle else throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")

    /** Return the authenticated manifest generation of the currently open database handle. */
    suspend fun manifestGeneration(): Long = runOnDbThread {
        val h = requireOpenHandleLocked()
        val outGen = LongArray(1)
        val rc = AlienDBNative.nativeDbManifestGeneration(h, outGen)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outGen[0]
    }

    /** Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncSeal(direction: Int, rawAdmc: ByteArray): ByteArray = runOnDbThread {
        val h = requireOpenHandleLocked()
        val outStatus = IntArray(1)
        val outEnv = AlienDBNative.nativeDbSyncSeal(h, direction, rawAdmc, outStatus)
        if (outEnv == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        outEnv
    }

    /** Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncOpen(expectedDir: Int, sealedEnv: ByteArray): ByteArray = runOnDbThread {
        val h = requireOpenHandleLocked()
        val outStatus = IntArray(1)
        val outAdmc = AlienDBNative.nativeDbSyncOpen(h, expectedDir, sealedEnv, outStatus)
        if (outAdmc == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        outAdmc
    }

    /** Initiate one ADME v1 sealed sync pass, returning a sealed SyncReq envelope. */
    suspend fun syncPassSealed(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSealedSyncResult = runOnDbThread {
        requireOpenHandleLocked()
        validateSigned61(passId)
        validateSigned61(budgetRoundTrips)
        val outMeta = IntArray(3)
        val outEnv = AlienDBNative.nativeDbSyncPassSealed(
            dbHandle,
            peerId,
            passId,
            budgetRoundTrips,
            outMeta
        )
        if (outEnv == null || outMeta[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outMeta[0]))
        }
        AlienDBSealedSyncResult(
            outEnvelope = outEnv,
            kindOrChanged = outMeta[1],
            clockSkew = outMeta[2] != 0
        )
    }

    /** Execute one ADME v1 sealed sync step with direction separation inferred from role (0 = responder, 1 = initiator). */
    suspend fun syncStepSealed(
        role: Int,
        peerId: String,
        inSealedEnv: ByteArray,
        physicalTimeMs: Long = 0L,
        maxRespRows: Long = 256L
    ): AlienDBSealedSyncResult = runOnDbThread {
        requireOpenHandleLocked()
        if (role != 0 && role != 1) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "syncStepSealed role must be 0 or 1")
        }
        validateSigned61(physicalTimeMs)
        validateSigned61(maxRespRows)
        val outMeta = IntArray(3)
        val outEnv = AlienDBNative.nativeDbSyncStepSealed(
            dbHandle,
            role,
            peerId,
            inSealedEnv,
            physicalTimeMs,
            maxRespRows,
            outMeta
        )
        if (outEnv == null || outMeta[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outMeta[0]))
        }
        AlienDBSealedSyncResult(
            outEnvelope = outEnv,
            kindOrChanged = outMeta[1],
            clockSkew = outMeta[2] != 0
        )
    }

    /**
     * Execute one framed ADMQ request on the open database handle and return the ADMR response.
     * Rejects raw storage-pump / storage-report opcodes (16, 48..51, 64..69).
     */
    suspend fun execRaw(request: ByteArray): ByteArray = runOnDbThread {
        requireOpenHandleLocked()
        if (request.isEmpty() || request.size > MAX_REQUEST_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "request exceeds 16 MiB ADMQ limit")
        }
        checkRawOpcode(request)
        val outStatus = IntArray(1)
        val resp = AlienDBNative.nativeDbExecRaw(dbHandle, request, outStatus)
        checkPumpRespLocked(resp, outStatus[0])
    }

    private fun checkRawOpcode(request: ByteArray) {
        if (request.size < AdmpWire.HEADER_BYTES) return
        val wire = littleEndian(request)
        val op = wire.getInt(AdmpWire.HEADER_BYTES - Int.SIZE_BYTES)
        if (op == AlienDBOp.WRITE || op in AlienDBOp.SYNC_CREATE_GROUP..AlienDBOp.SYNC_STEP ||
            op in AdmpWire.FIRST_REPORT_OP..AdmpWire.LAST_REPORT_OP
        ) {
            throw AlienDBException(
                AlienDBStatus.BAD_ARG,
                "raw storage-pump/storage-report opcode $op disallowed in execRaw"
            )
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
            if (act == 1L || act == 2L) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "raw OP-MAINTAIN action $act disallowed in execRaw; use maintainCheckpoint()"
                )
            }
        }
    }

    private suspend fun execDecoded(op: Int, request: AdmqValue): AdmrValue =
        AdmrCodec.decodeOkBody(execRaw(AdmqValue.encodeRequest(op, request)))

    /** Deliver the loss of the last call and return its LSN range. */
    private fun pollLossLocked(): LongArray? {
        val range = LongArray(2)
        if (AlienDBNative.nativePollDurabilityLoss(dbHandle, range) <= 0) return null
        deliverDurabilityLoss(AlienDBDurabilityLossEvent(range[0], range[1]))
        return range
    }

    private fun checkPumpRespLocked(resp: ByteArray?, status: Int): ByteArray {
        val loss = pollLossLocked()
        if (resp == null || status != AlienDBStatus.OK.code) {
            val st = AlienDBStatus.fromCode(status)
            val msg = if (st == AlienDBStatus.DURABILITY_LOST && loss != null) {
                "AlienDB durability lost for LSN range ${loss[0]}..${loss[1]}"
            } else {
                "AlienDB error: ${st.name} (${st.code})"
            }
            throw AlienDBException(st, msg)
        }
        return resp
    }

    private fun sampleFreeBytesLocked(): Long {
        if (shellHandle == 0L) return 0L
        val out = LongArray(1)
        val rc = AlienDBNative.nativeFreeSpaceBytes(shellHandle, out)
        if (rc != AlienDBStatus.OK.code) return 0L
        return minOf(out[0], MAX_SIGNED_61)
    }

    /** Allocate a non-zero 60-bit random primary key via OP-NEW-ID. */
    suspend fun newId(): Long {
        val rnd = AlienDBNative.nativeRandomBytes(8)
            ?: throw AlienDBException(AlienDBStatus.IO, "failed to generate random bytes")
        val body = execDecoded(AlienDBOp.NEW_ID, AdmqValue.ListVal(listOf(AdmqValue.BytesVal(rnd))))
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid newId response")
        return items.firstOrNull()?.asInt()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid newId pk")
    }

    /** Execute one durable write batch via nativeDbWriteRaw (append + OP-PERSISTED + optional flush + OP-FLUSHED). */
    suspend fun write(
        ops: List<AlienDBWriteOp>,
        physicalTimeMs: Long = 0L,
        flush: Boolean = false
    ): AlienDBWriteResult = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        if (ops.isEmpty()) throw AlienDBException(AlienDBStatus.BAD_ARG, "write ops cannot be empty")
        val freeBytes = sampleFreeBytesLocked()
        val opsVal = AdmqValue.ListVal(ops.map { it.toAdmq() })
        val reqBody = if (physicalTimeMs > 0L) {
            AdmqValue.ListVal(listOf(opsVal, AdmqValue.IntVal(freeBytes), AdmqValue.IntVal(physicalTimeMs)))
        } else {
            AdmqValue.ListVal(listOf(opsVal, AdmqValue.IntVal(freeBytes)))
        }
        val req = AdmqValue.encodeRequest(AlienDBOp.WRITE, reqBody)
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbWriteRaw(dbHandle, req, flush, outStatus), outStatus[0])
        val body = AdmrCodec.decodeOkBody(resp)
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid write response")
        if (items.size != 3) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid write response arity")
        AlienDBWriteResult(
            publishedLsn = items[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid publishedLsn"),
            durableFrontier = items[1].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid durableFrontier"),
            dirtySubscriptionIds = AdmrCodec.decodeLongList(items[2])
        )
    }

    /** Flush any pending appended frames in the active log (zero syscalls in none mode). */
    suspend fun flush(): Long = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val outLsn = LongArray(1)
        val rc = AlienDBNative.nativeDbFlush(dbHandle, outLsn)
        pollLossLocked()
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outLsn[0]
    }

    /** Point-read a single row by (tableId, pk) via OP-GET. */
    suspend fun get(tableId: Long, pk: Long): AlienDBRow? {
        val body = execDecoded(
            AlienDBOp.GET,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(tableId), AdmqValue.IntVal(pk)))
        )
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get response")
        if (items.size != 2) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get arity")
        val found = items[0].asBool() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get found flag")
        if (!found || items[1] is AdmrValue.Null) return null
        return AdmrCodec.decodeRow(items[1])
    }

    /** Execute an AQL query spec list via OP-QUERY. */
    suspend fun query(spec: List<AdmqValue>): AlienDBQueryResult {
        val body = execDecoded(AlienDBOp.QUERY, AdmqValue.ListVal(spec))
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid query response")
        if (items.size < 5) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid query arity")
        val hid = items[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid query hid")
        val lsn = items[1].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid query lsn")
        if (items.size == 7) {
            val rowVals = items[2].asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid query rows")
            return AlienDBQueryResult(
                handleId = hid,
                lsn = lsn,
                rows = rowVals.map { AdmrCodec.decodeRow(it) },
                hasMore = items[3].asBool() ?: false,
                nextPk = items[4].asInt() ?: 0L,
                workCharged = items[5].asInt() ?: 0L,
                heapCharged = items[6].asInt() ?: 0L,
                rawBody = items
            )
        }
        return AlienDBQueryResult(
            handleId = hid,
            lsn = lsn,
            rows = emptyList(),
            hasMore = false,
            nextPk = 0L,
            workCharged = items[3].asInt() ?: 0L,
            heapCharged = items[4].asInt() ?: 0L,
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
        val body = execDecoded(
            AlienDBOp.SEARCH,
            AdmqValue.ListVal(
                listOf(
                    AdmqValue.IntVal(tableId),
                    AdmqValue.StringVal(query),
                    AdmqValue.IntVal(k),
                    AdmqValue.BoolVal(allPrefix),
                    AdmqValue.BoolVal(unrankedOnly)
                )
            )
        )
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid search response")
        if (items.size != 5) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid search arity")
        val hid = items[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid search hid")
        val lsn = items[1].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid search lsn")
        val cacheHit = items[3].asBool() ?: false
        val indexGen = items[4].asInt() ?: 0L
        if (unrankedOnly) {
            return AlienDBSearchResult(hid, lsn, emptyList(), AdmrCodec.decodeLongList(items[2]), cacheHit, indexGen)
        }
        val hitVals = items[2].asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid search hits")
        val hits = hitVals.map { hv ->
            val p = hv.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid hit")
            if (p.size != 2) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid hit arity")
            AlienDBSearchHit(
                pk = p[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid hit pk"),
                score = p[1].asDouble() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid hit score")
            )
        }
        return AlienDBSearchResult(hid, lsn, hits, emptyList(), cacheHit, indexGen)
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
        val body = execDecoded(
            AlienDBOp.VECTOR_SEARCH,
            AdmqValue.ListVal(
                listOf(
                    AdmqValue.IntVal(structId),
                    AdmqValue.ListVal(vector.map { AdmqValue.DoubleVal(it) }),
                    AdmqValue.IntVal(k),
                    AdmqValue.IntVal(efSearch),
                    AdmqValue.BoolVal(exact),
                    allowedPks?.let { AdmqValue.ListVal(it.map { pk -> AdmqValue.IntVal(pk) }) } ?: AdmqValue.Null,
                    bm25Pks?.let { AdmqValue.ListVal(it.map { pk -> AdmqValue.IntVal(pk) }) } ?: AdmqValue.Null,
                    AdmqValue.DoubleVal(rrfK)
                )
            )
        )
        val outer = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vectorSearch response")
        val hitVals = outer.firstOrNull()?.asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vectorSearch hits")
        return hitVals.map { hv ->
            val p = hv.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vec hit")
            if (p.size != 2) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vec hit arity")
            AlienDBVectorHit(
                pk = p[0].asInt() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vec hit pk"),
                score = p[1].asDouble() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid vec hit score")
            )
        }
    }

    /** Request cooperative cancellation of an in-flight or upcoming maintainCheckpoint() from any thread. */
    fun requestCheckpointCancel() {
        val h = dbHandle
        if (h != 0L) {
            AlienDBNative.nativeRequestCheckpointCancel(h)
        }
    }

    /** Return the number of live POSIX-mmap-backed segments currently attached to this open handle. */
    suspend fun mappedSegmentCount(): Int = runOnDbThread {
        val cnt = AlienDBNative.nativeMappedSegmentCount(requireOpenHandleLocked())
        if (cnt < 0) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "failed to read mapped segment count")
        }
        cnt
    }

    /**
     * Encode a registered HNSW vector sidecar into an ADMH v1 / ADMV snapshot (OP-MAINTAIN action 25).
     * Inline ADMR export is bounded at [MAX_INLINE_VECTOR_EXPORT_BYTES] (4,194,274 bytes, matching ADM_ADMR_MAX_BYTES = 4,194,304).
     */
    suspend fun saveVectorIndex(structId: Long): ByteArray {
        validateSigned61(structId)
        if (structId < 1L) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "structId must be >= 1")
        }
        val body = execDecoded(
            AlienDBOp.MAINTAIN,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(25L), AdmqValue.IntVal(structId)))
        )
        val items = body.asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid saveVectorIndex response")
        if (items.size != 1) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid saveVectorIndex arity")
        }
        return items[0].asBytes()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid saveVectorIndex payload")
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
            if (tableId < 1L) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "tableId must be >= 1")
            }
        }
        if (structId < 1L || maxBytes < 1L || snapshot.isEmpty()) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "invalid loadVectorIndex arguments")
        }
        if (snapshot.size > MAX_REQUEST_BYTES - 128) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "vector snapshot exceeds 16 MiB ADMQ limit")
        }
        val args = ArrayList<AdmqValue>(if (tableId != null) 5 else 4)
        args.add(AdmqValue.IntVal(26L))
        args.add(AdmqValue.IntVal(structId))
        args.add(AdmqValue.IntVal(maxBytes))
        args.add(AdmqValue.BytesVal(snapshot))
        if (tableId != null) {
            args.add(AdmqValue.IntVal(tableId))
        }
        val body = execDecoded(
            AlienDBOp.MAINTAIN,
            AdmqValue.ListVal(args)
        )
        val items = body.asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid loadVectorIndex response")
        if (items.size != 2) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid loadVectorIndex arity")
        }
        val liveCount = items[0].asInt()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid loadVectorIndex liveCount")
        val shardCount = items[1].asInt()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid loadVectorIndex shardCount")
        return AlienDBVectorLoadResult(liveCount = liveCount, shardCount = shardCount)
    }

    /** Run a complete durable checkpoint via nativeDbMaintainCheckpoint. */
    suspend fun maintainCheckpoint(): AlienDBCheckpointResult = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbMaintainCheckpoint(dbHandle, outStatus), outStatus[0])
        val body = AdmrCodec.decodeOkBody(resp)
        val outer = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid checkpoint response")
        val obs = outer.firstOrNull()?.let { AdmrCodec.decodeStringList(it) } ?: emptyList()
        AlienDBCheckpointResult(obs)
    }

    /** Query engine and handle counters via OP-STATS. */
    suspend fun stats(): AlienDBStats {
        val body = execDecoded(AlienDBOp.STATS, AdmqValue.Null)
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid stats response")
        if (items.size == 2 && items[0] is AdmrValue.ListVal && items[1] is AdmrValue.ListVal) {
            val s1 = items[0].asList()!!
            val s2 = items[1].asList()!!
            if (s1.size == 8 && s2.size == 6) {
                return AlienDBStats(
                    phase = s1[0].asInt() ?: 0L,
                    profile = s1[1].asInt() ?: 0L,
                    durMode = s1[2].asInt() ?: 0L,
                    durClass = s1[3].asInt() ?: 0L,
                    readOnly = s1[4].asBool() ?: false,
                    poisoned = s1[5].asBool() ?: false,
                    publishedLsn = s1[6].asInt() ?: 0L,
                    durableFrontier = s1[7].asInt() ?: 0L,
                    cutLsn = s2[0].asInt() ?: 0L,
                    nextLsn = s2[1].asInt() ?: 0L,
                    manifestGen = s2[2].asInt() ?: 0L,
                    activeLogSeq = s2[3].asInt() ?: 0L,
                    liveBytes = s2[4].asInt() ?: 0L,
                    dirtySubscriptions = s2[5].asInt() ?: 0L
                )
            }
        }
        return AlienDBStats(
            phase = items.getOrNull(0)?.asInt() ?: 0L,
            profile = items.getOrNull(1)?.asInt() ?: 0L,
            durMode = items.getOrNull(2)?.asInt() ?: 0L,
            durClass = items.getOrNull(3)?.asInt() ?: 0L,
            readOnly = items.getOrNull(4)?.asBool() ?: false,
            poisoned = items.getOrNull(5)?.asBool() ?: false,
            publishedLsn = 0L,
            durableFrontier = 0L,
            cutLsn = 0L,
            nextLsn = 0L,
            manifestGen = 0L,
            activeLogSeq = 0L,
            liveBytes = 0L,
            dirtySubscriptions = 0L
        )
    }

    /** Poll dirty live subscriptions and handle status flags via OP-POLL. */
    suspend fun poll(): AlienDBPollResult {
        val body = execDecoded(AlienDBOp.POLL, AdmqValue.Null)
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid poll response")
        if (items.size != 4) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid poll arity")
        return AlienDBPollResult(
            dirtyIds = AdmrCodec.decodeLongList(items[0]),
            poisoned = items[1].asBool() ?: false,
            readOnly = items[2].asBool() ?: false,
            rebuildFencePending = items[3].asBool() ?: false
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
    ): AlienDBSyncBindResult = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val fb = freeBytes ?: sampleFreeBytesLocked()
        val items = execDurableSync(op, AdmqValue.ListVal(listOf(AdmqValue.IntVal(groupId), AdmqValue.IntVal(fb)))).asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid $operation response")
        if (items.size != 4) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid $operation arity")
        AlienDBSyncBindResult(
            groupId = items[0].asInt() ?: 0L,
            lsn = items[1].asInt() ?: 0L,
            flushBeforePublish = items[3].asBool() ?: false
        )
    }

    private fun execDurableSync(op: Int, body: AdmqValue): AdmrValue {
        val req = AdmqValue.encodeRequest(op, body)
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbSyncStepDurable(dbHandle, req, outStatus), outStatus[0])
        return AdmrCodec.decodeOkBody(resp)
    }

    /** Start or resume a CRDT requester sync pass via OP-SYNC-PASS. */
    suspend fun syncPass(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSyncPassStep = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val items = execDurableSync(
            AlienDBOp.SYNC_PASS,
            AdmqValue.ListVal(
                listOf(AdmqValue.StringVal(peerId), AdmqValue.IntVal(passId), AdmqValue.IntVal(budgetRoundTrips))
            )
        ).asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncPass response")
        if (items.size != 6) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncPass arity")
        AlienDBSyncPassStep(
            kind = items[0].asInt() ?: 0L,
            wire = items[1].asBytes(),
            clockSkew = items[2].asBool() ?: false,
            stageLsn = items[3].asInt() ?: 0L
        )
    }

    /** Execute one durable CRDT sync step via OP-SYNC-STEP (role 0=responder, 1=requester). */
    suspend fun syncStep(
        role: Long,
        peerId: String,
        wire: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long = 256L,
        freeBytes: Long? = null
    ): List<AdmrValue> = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val fb = freeBytes ?: sampleFreeBytesLocked()
        val items = execDurableSync(
            AlienDBOp.SYNC_STEP,
            AdmqValue.ListVal(
                listOf(
                    AdmqValue.IntVal(role),
                    AdmqValue.StringVal(peerId),
                    AdmqValue.BytesVal(wire),
                    AdmqValue.IntVal(physicalTimeMs),
                    AdmqValue.IntVal(maxRespRows),
                    AdmqValue.IntVal(fb)
                )
            )
        ).asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncStep response")
        if (items.size != 6) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncStep arity")
        items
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
            changed = items[1].asBool() ?: false,
            clockSkew = items[2].asBool() ?: false,
            stageLsn = items[3].asInt() ?: 0L
        )
    }

    /** Execute requester-role CRDT sync step (role=1) with durable merge persistence. */
    suspend fun syncStepRequest(
        peerId: String,
        wire: ByteArray,
        physicalTimeMs: Long,
        maxRespRows: Long = 256L,
        freeBytes: Long? = null
    ): AlienDBSyncPassStep {
        val items = syncStep(1L, peerId, wire, physicalTimeMs, maxRespRows, freeBytes)
        return AlienDBSyncPassStep(
            kind = items[0].asInt() ?: 0L,
            wire = items[1].asBytes(),
            clockSkew = items[2].asBool() ?: false,
            stageLsn = items[3].asInt() ?: 0L
        )
    }

    /** Abort an in-progress CRDT sync pass with peerId via OP-SYNC-ABORT; returns remaining active passes. */
    suspend fun syncAbort(peerId: String): Long {
        val body = execDecoded(AlienDBOp.SYNC_ABORT, AdmqValue.ListVal(listOf(AdmqValue.StringVal(peerId))))
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncAbort response")
        return items.firstOrNull()?.asInt() ?: 0L
    }

    /**
     * Run the clean close fence on the open database handle, cancelling any in-flight checkpoint first.
     * A cancelled caller waits for it like any other and gets no CancellationException, as in [shutdown].
     */
    suspend fun closeDatabase() {
        requestCheckpointCancel()
        withContext(NonCancellable) {
            runOnDbThread {
                val err = closeDbHandleLocked()
                if (err != null) {
                    throw err
                }
            }
        }
    }

    /** Destroy a database by name under lifecycle exclusion (S9). */
    suspend fun destroy(name: String) = runOnDbThread {
        validateDatabaseName(name)
        val shell = ensureShellLocked()
        val rc = AlienDBNative.nativeDbDestroy(shell, name)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
    }

    /** Detect the platform durability class for the storage root. */
    suspend fun detectDurabilityClass(): AlienDBDurabilityClass = runOnDbThread {
        val shell = ensureShellLocked()
        val outClass = IntArray(1)
        val rc = AlienDBNative.nativeDetectDurabilityClass(shell, outClass)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        AlienDBDurabilityClass.fromCode(outClass[0])
    }

    /** Query available storage bytes for the storage root. */
    suspend fun freeSpaceBytes(): Long = runOnDbThread {
        val shell = ensureShellLocked()
        val outBytes = LongArray(1)
        val rc = AlienDBNative.nativeFreeSpaceBytes(shell, outBytes)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outBytes[0]
    }

    /** Return the compiled engine profile level (0=local, 1=core, 2=search, 3=full; -1 on invalid shell). */
    suspend fun profileLevel(): Int = runOnDbThread {
        val shell = ensureShellLocked()
        AlienDBNative.nativeProfileLevel(shell)
    }

    /** Observe durability-lost flush failures until the database handle closes or shuts down. */
    fun observeDurabilityLoss(): Flow<AlienDBDurabilityLossEvent> =
        observe(16) { id, ch -> if (ch != null) durabilitySubscribers[id] = ch else durabilitySubscribers.remove(id) }

    /** Observe coalesced live-query invalidation hints for a validated queryTag; terminates on close/shutdown. */
    fun observeLiveHints(queryTag: String): Flow<AlienDBLiveHint> {
        validateBridgeQueryTag(queryTag)
        return observe(1) { id, ch ->
            if (ch != null) liveSubscribers[id] = LiveSubscriber(queryTag, ch) else liveSubscribers.remove(id)
        }
    }

    /**
     * A flow whose own channel is the subscriber that `register` adds, or removes for null, under subscribersLock.
     * It keeps the newest `capacity` events. Never relay them through a second channel, which loses the newest once full.
     */
    private fun <T> observe(capacity: Int, register: (Long, SendChannel<T>?) -> Unit): Flow<T> = callbackFlow {
        val id = nextSubscriberId.getAndIncrement()
        val live = synchronized(subscribersLock) {
            (lifecycleState.get() == STATE_OPEN && hasOpenHandle).also { if (it) register(id, channel) }
        }
        if (!live) close()
        awaitClose { synchronized(subscribersLock) { register(id, null) } }
    }.buffer(capacity, BufferOverflow.DROP_OLDEST)

    /** Validate a touch.bridge.db.v1 hint in JNI, then deliver it in Kotlin, coalescing non-decreasing generations. */
    suspend fun emitLiveHint(storeId: String, queryTag: String, generation: Long) =
        runOnDbThread {
            if (generation < 0L) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "live hint generation cannot be negative")
            }
            validateBridgeStoreId(storeId)
            validateBridgeQueryTag(queryTag)
            val rc = AlienDBNative.nativeEmitLiveHint(storeId, queryTag, generation)
            if (rc != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(rc), "native rejected bridge live hint")
            }
            val key = "$storeId\u0000$queryTag"
            val prev = liveGenerations[key] ?: -1L
            if (generation >= prev) {
                if (!liveGenerations.containsKey(key) && liveGenerations.size >= MAX_LIVE_GENERATION_ENTRIES) {
                    val oldestKey = liveGenerations.minByOrNull { it.value }?.key
                    if (oldestKey != null) {
                        liveGenerations.remove(oldestKey)
                    }
                }
                liveGenerations[key] = generation
                val hint = AlienDBLiveHint(storeId, queryTag, generation)
                val targets = synchronized(subscribersLock) {
                    liveSubscribers.values.filter { it.queryTag == queryTag }.map { it.channel }
                }
                for (ch in targets) {
                    ch.trySend(hint)
                }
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
        try {
            try {
                teardownError = closeDbHandleLocked()
            } finally {
                // Any error but LOCKED frees the shell.
                val shell = shellHandle
                shellHandle = 0L
                val rc = if (shell != 0L) AlienDBNative.nativeShellDestroy(shell) else AlienDBStatus.OK.code
                if (rc != AlienDBStatus.OK.code && teardownError == null) {
                    teardownError = AlienDBException(AlienDBStatus.fromCode(rc))
                }
            }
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
