package com.alien.dbmobile

import android.content.Context
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExecutorCoroutineDispatcher
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.channels.BufferOverflow
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.CharacterCodingException
import java.nio.charset.CodingErrorAction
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
) : Exception(message)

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
        const val MAX_FIELDS: Int = 16
        const val MAX_FIELD_WEIGHT: Double = 1000.0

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
        const val MAX_DEPTH: Int = 8
        const val MAX_LIST_ITEMS: Int = 65536
        private const val MAX_BODY_BYTES: Int = AlienDB.MAX_REQUEST_BYTES - 20

        /** Encode one raw ADMP v1 value body (without ADMQ framing, e.g. for AdmOpenOpts.open_defs_mv). */
        fun encodeBody(body: AdmqValue): ByteArray {
            val out = ByteArrayOutputStream(64)
            val remaining = intArrayOf(MAX_BODY_BYTES)
            encodeValue(body, 1, remaining, out)
            return out.toByteArray()
        }

        /** Encode one ADMQ v1 request envelope with CRC32C trailer. */
        fun encodeRequest(opCode: Int, body: AdmqValue): ByteArray {
            val out = ByteArrayOutputStream(64)
            out.write(byteArrayOf(0x41, 0x44, 0x4D, 0x51)) // "ADMQ"
            writeLe32(out, 1)
            writeLe32(out, 0) // total length patched below
            writeLe32(out, opCode)
            val remaining = intArrayOf(MAX_BODY_BYTES)
            encodeValue(body, 1, remaining, out)
            val prefix = out.toByteArray()
            val totalLen = prefix.size + 4
            if (totalLen > AlienDB.MAX_REQUEST_BYTES) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ request exceeds 16 MiB limit: $totalLen")
            }
            val result = ByteArray(totalLen)
            System.arraycopy(prefix, 0, result, 0, prefix.size)
            putLe32(result, 8, totalLen)
            val crc = crc32c(result, 0, totalLen - 4)
            putLe32(result, totalLen - 4, crc)
            return result
        }

        private fun consumeBudget(needed: Int, remaining: IntArray) {
            if (needed < 0 || needed > remaining[0]) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ body exceeds 16 MiB request size budget")
            }
            remaining[0] -= needed
        }

        private fun encodeValue(v: AdmqValue, depth: Int, remaining: IntArray, out: ByteArrayOutputStream) {
            if (depth > MAX_DEPTH) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ nesting exceeds depth $MAX_DEPTH")
            }
            when (v) {
                Null -> {
                    consumeBudget(1, remaining)
                    out.write(0)
                }
                is BoolVal -> {
                    consumeBudget(1, remaining)
                    out.write(if (v.value) 2 else 1)
                }
                is IntVal -> {
                    val checked = AlienDB.validateSigned61(v.value)
                    consumeBudget(9, remaining)
                    out.write(3)
                    writeLe64(out, checked)
                }
                is DoubleVal -> {
                    if (!v.value.isFinite()) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ requires finite f64 values")
                    }
                    consumeBudget(9, remaining)
                    val canonical = if (v.value == 0.0) 0.0 else v.value
                    out.write(4)
                    writeLe64(out, java.lang.Double.doubleToRawLongBits(canonical))
                }
                is StringVal -> {
                    if (remaining[0] < 5 || v.value.length > remaining[0] - 5) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ string exceeds remaining request size budget")
                    }
                    val utf8 = v.value.toByteArray(Charsets.UTF_8)
                    if (utf8.size > remaining[0] - 5) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ string exceeds remaining request size budget")
                    }
                    remaining[0] -= 5 + utf8.size
                    out.write(5)
                    writeLe32(out, utf8.size)
                    out.write(utf8)
                }
                is BytesVal -> {
                    if (remaining[0] < 5 || v.value.size > remaining[0] - 5) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ bytes exceeds remaining request size budget")
                    }
                    remaining[0] -= 5 + v.value.size
                    out.write(6)
                    writeLe32(out, v.value.size)
                    out.write(v.value)
                }
                is ListVal -> {
                    if (v.items.size > MAX_LIST_ITEMS) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ list exceeds $MAX_LIST_ITEMS items")
                    }
                    if (remaining[0] < 5 || v.items.size > remaining[0] - 5) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ list exceeds remaining request size budget")
                    }
                    remaining[0] -= 5
                    out.write(7)
                    writeLe32(out, v.items.size)
                    for (item in v.items) {
                        encodeValue(item, depth + 1, remaining, out)
                    }
                }
            }
        }

        private fun writeLe32(out: ByteArrayOutputStream, value: Int) {
            val buf = ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(value).array()
            out.write(buf)
        }

        private fun writeLe64(out: ByteArrayOutputStream, value: Long) {
            val buf = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN).putLong(value).array()
            out.write(buf)
        }

        private fun putLe32(dst: ByteArray, offset: Int, value: Int) {
            dst[offset] = (value and 0xFF).toByte()
            dst[offset + 1] = ((value ushr 8) and 0xFF).toByte()
            dst[offset + 2] = ((value ushr 16) and 0xFF).toByte()
            dst[offset + 3] = ((value ushr 24) and 0xFF).toByte()
        }

        internal fun crc32c(data: ByteArray, offset: Int, length: Int): Int {
            var crc = -1
            for (i in offset until (offset + length)) {
                crc = crc xor (data[i].toInt() and 0xFF)
                repeat(8) {
                    crc = if ((crc and 1) != 0) {
                        (crc ushr 1) xor 0x82F63B78.toInt()
                    } else {
                        crc ushr 1
                    }
                }
            }
            return crc xor -1
        }
    }
}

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
        is Insert -> AdmqValue.ListVal(
            listOf(
                AdmqValue.IntVal(1L),
                AdmqValue.IntVal(tableId),
                AdmqValue.ListVal(listOf(AdmqValue.IntVal(pk), AdmqValue.ListVal(values)))
            )
        )
        is Upsert -> AdmqValue.ListVal(
            listOf(
                AdmqValue.IntVal(2L),
                AdmqValue.IntVal(tableId),
                AdmqValue.ListVal(listOf(AdmqValue.IntVal(pk), AdmqValue.ListVal(values)))
            )
        )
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
    private const val MIN_MSG_BYTES = 21
    private const val MAX_DEPTH = 8
    private const val MAX_LIST_ITEMS = 65536

    data class DecodedResponse(val status: Int, val body: AdmrValue)

    fun decodeResponse(data: ByteArray): DecodedResponse {
        if (data.size < MIN_MSG_BYTES || data.size > AlienDB.MAX_RESPONSE_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR length out of range: ${data.size}")
        }
        if (data[0] != 0x41.toByte() || data[1] != 0x44.toByte() ||
            data[2] != 0x4D.toByte() || data[3] != 0x52.toByte()
        ) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR bad magic")
        }
        val ver = getLe32(data, 4)
        val total = getLe32(data, 8)
        if (ver != 1 || total != data.size) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR bad version or total length")
        }
        val wantCrc = getLe32(data, data.size - 4)
        val gotCrc = AdmqValue.crc32c(data, 0, data.size - 4)
        if (wantCrc != gotCrc) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR CRC32C mismatch")
        }
        val status = getLe32(data, 12)
        val pos = IntArray(1) { 16 }
        val end = data.size - 4
        val body = decodeValue(data, pos, end, 1)
        if (pos[0] != end) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR trailing bytes")
        }
        return DecodedResponse(status, body)
    }

    fun decodeOkBody(data: ByteArray): AdmrValue {
        val dec = decodeResponse(data)
        if (dec.status != 0) {
            val mapped = mapAdmrStatus(dec.status)
            val msg = dec.body.asString() ?: "ADMR error status ${dec.status}"
            throw AlienDBException(mapped, msg)
        }
        return dec.body
    }

    internal fun mapAdmrStatus(status: Int): AlienDBStatus = when (status) {
        1 -> AlienDBStatus.CAPACITY_EXCEEDED
        110 -> AlienDBStatus.QUOTA_FULL
        901 -> AlienDBStatus.BAD_ARG
        902 -> AlienDBStatus.NOT_OPEN
        903 -> AlienDBStatus.ALREADY_OPEN
        904 -> AlienDBStatus.UNSUPPORTED_PLATFORM
        905 -> AlienDBStatus.DURABILITY_UNAVAILABLE
        906 -> AlienDBStatus.DURABILITY_DEGRADED
        907 -> AlienDBStatus.CAPACITY_EXCEEDED
        908 -> AlienDBStatus.INDEX_UNAVAILABLE
        909 -> AlienDBStatus.POISONED
        911 -> AlienDBStatus.EXISTS
        912 -> AlienDBStatus.NOT_FOUND
        913 -> AlienDBStatus.BUSY
        914 -> AlienDBStatus.CORRUPT
        else -> AlienDBStatus.CORRUPT
    }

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

    private fun decodeValue(data: ByteArray, pos: IntArray, end: Int, depth: Int): AdmrValue {
        if (depth > MAX_DEPTH) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR nesting too deep")
        }
        if (pos[0] >= end) {
            throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated")
        }
        val tag = data[pos[0]++].toInt() and 0xFF
        return when (tag) {
            0 -> AdmrValue.Null
            1 -> AdmrValue.BoolVal(false)
            2 -> AdmrValue.BoolVal(true)
            3 -> {
                if (pos[0] + 8 > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated int")
                val v = getLe64(data, pos[0])
                pos[0] += 8
                AlienDB.validateSigned61(v)
                AdmrValue.IntVal(v)
            }
            4 -> {
                if (pos[0] + 8 > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated f64")
                val bits = getLe64(data, pos[0])
                pos[0] += 8
                val d = java.lang.Double.longBitsToDouble(bits)
                if (!d.isFinite()) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR non-finite f64")
                AdmrValue.DoubleVal(d)
            }
            5 -> {
                if (pos[0] + 4 > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated str len")
                val n = getLe32(data, pos[0])
                pos[0] += 4
                if (n < 0 || pos[0] + n > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated str")
                val s = try {
                    Charsets.UTF_8.newDecoder()
                        .onMalformedInput(CodingErrorAction.REPORT)
                        .onUnmappableCharacter(CodingErrorAction.REPORT)
                        .decode(ByteBuffer.wrap(data, pos[0], n))
                        .toString()
                } catch (_: CharacterCodingException) {
                    throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR invalid UTF-8")
                }
                pos[0] += n
                AdmrValue.StringVal(s)
            }
            6 -> {
                if (pos[0] + 4 > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated bytes len")
                val n = getLe32(data, pos[0])
                pos[0] += 4
                if (n < 0 || pos[0] + n > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated bytes")
                val out = data.copyOfRange(pos[0], pos[0] + n)
                pos[0] += n
                AdmrValue.BytesVal(out)
            }
            7 -> {
                if (pos[0] + 4 > end) throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR truncated list len")
                val cnt = getLe32(data, pos[0])
                pos[0] += 4
                if (cnt < 0 || cnt > MAX_LIST_ITEMS || cnt > end - pos[0]) {
                    throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR invalid list count")
                }
                val items = ArrayList<AdmrValue>(cnt)
                repeat(cnt) {
                    items.add(decodeValue(data, pos, end, depth + 1))
                }
                AdmrValue.ListVal(items)
            }
            else -> throw AlienDBException(AlienDBStatus.BAD_RECORD, "ADMR unknown tag $tag")
        }
    }

    private fun getLe32(b: ByteArray, off: Int): Int =
        (b[off].toInt() and 0xFF) or
            ((b[off + 1].toInt() and 0xFF) shl 8) or
            ((b[off + 2].toInt() and 0xFF) shl 16) or
            ((b[off + 3].toInt() and 0xFF) shl 24)

    private fun getLe64(b: ByteArray, off: Int): Long {
        val lo = getLe32(b, off).toLong() and 0xFFFFFFFFL
        val hi = getLe32(b, off + 4).toLong() and 0xFFFFFFFFL
        return lo or (hi shl 32)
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
        val channel: Channel<AlienDBLiveHint>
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
    private var shellHandle: Long = 0L
    @Volatile
    private var dbHandle: Long = 0L
    private var hasOpenHandle: Boolean = false
    private val liveGenerations = HashMap<String, Long>()
    private val subscribersLock = Any()
    private val nextSubscriberId = AtomicLong(1L)
    private val liveSubscribers = LinkedHashMap<Long, LiveSubscriber>()
    private val durabilitySubscribers = LinkedHashMap<Long, Channel<AlienDBDurabilityLossEvent>>()

    companion object {
        const val BRIDGE_KIND_DB: String = "touch.bridge.db.v1"
        const val STORAGE_NO_BACKUP_DIR: String = "no_backup"
        const val STORAGE_ROOT_DIR: String = "AlienDB-Mobile-v1"
        const val MAX_REQUEST_BYTES: Int = 16 * 1024 * 1024
        const val MAX_RESPONSE_BYTES: Int = 4 * 1024 * 1024

        /** Maximum inline vector snapshot export payload returned by saveVectorIndex (4,194,274 B; ADM_ADMR_MAX_BYTES = 4,194,304 minus 30 B framing). */
        const val MAX_INLINE_VECTOR_EXPORT_BYTES: Int = MAX_RESPONSE_BYTES - 30
        const val MAX_DATABASE_NAME_BYTES: Int = 120
        const val MAX_BRIDGE_STORE_ID_BYTES: Int = 64
        const val MAX_LIVE_GENERATION_ENTRIES: Int = 256
        private const val STATE_OPEN: Int = 0
        private const val STATE_CLOSING: Int = 1
        private const val STATE_CLOSED: Int = 2
        const val DEFAULT_PROCESS_BUDGET_BYTES: Long = 64L * 1024L * 1024L
        const val DEFAULT_HEAP_BUDGET_BYTES: Long = 32L * 1024L * 1024L
        const val DEFAULT_MAX_OPEN_SLOTS: Int = 4

        /** Alien signed 61-bit fixnum lower bound (-2^60). */
        const val MIN_SIGNED_61: Long = -(1L shl 60)

        /** Alien signed 61-bit fixnum upper bound (2^60 - 1). */
        const val MAX_SIGNED_61: Long = (1L shl 60) - 1L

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
            val bytes = storeId.toByteArray(Charsets.UTF_8)
            if (bytes.isEmpty() || bytes.size > MAX_BRIDGE_STORE_ID_BYTES) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "touch.bridge.db.v1 store-id '$storeId' violates 1..64 byte limit"
                )
            }
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                val ok = (b in 48..57) || (b in 65..90) || (b in 97..122) || b == 45 || b == 95
                if (!ok) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "store-id contains invalid ASCII byte $b")
                }
            }
            val nativeRc = AlienDBNative.nativeValidateBridgeStoreId(storeId)
            if (nativeRc != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(nativeRc), "native rejected bridge store-id '$storeId'")
            }
        }

        /** Validate an AlienTouch touch.bridge.db.v1 query-tag (1..64 ASCII [A-Za-z0-9_.:-], no '..'). */
        fun validateBridgeQueryTag(queryTag: String) {
            val bytes = queryTag.toByteArray(Charsets.UTF_8)
            if (bytes.isEmpty() || bytes.size > MAX_BRIDGE_STORE_ID_BYTES) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "touch.bridge.db.v1 query-tag '$queryTag' violates 1..64 byte limit"
                )
            }
            var prev = 0
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                if (b == 46 && prev == 46) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "query-tag cannot contain '..'")
                }
                val ok = (b in 48..57) || (b in 65..90) || (b in 97..122) ||
                    b == 45 || b == 46 || b == 58 || b == 95
                if (!ok) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "query-tag contains invalid ASCII byte $b")
                }
                prev = b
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

    private fun validateDatabaseName(name: String) {
        val bytes = name.toByteArray(Charsets.UTF_8)
        if (bytes.isEmpty() || bytes.size > MAX_DATABASE_NAME_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "database name length out of bounds (1..120)")
        }
        for (raw in bytes) {
            val b = raw.toInt() and 0xFF
            val ok = (b in 48..57) || (b in 65..90) || (b in 97..122) || b == 45 || b == 95
            if (!ok) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "database name contains invalid ASCII byte $b")
            }
        }
    }

    private fun deliverDurabilityLoss(event: AlienDBDurabilityLossEvent) {
        val snapshot = synchronized(subscribersLock) {
            durabilitySubscribers.values.toList()
        }
        for (ch in snapshot) {
            ch.trySend(event)
        }
    }

    private fun closeAllObservationFlows() {
        val liveList: List<Channel<AlienDBLiveHint>>
        val durList: List<Channel<AlienDBDurabilityLossEvent>>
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
        runOnDbThread {
            validateDatabaseName(name)
            if (dbHandle != 0L) {
                throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
            }
            val shell = ensureShellLocked()
            val outFlags = IntArray(3)
            val opened = AlienDBNative.nativeDbOpen(shell, name, requireWritable, outFlags)
            if (opened <= 0L || outFlags[0] != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(outFlags[0]))
            }
            dbHandle = opened
            synchronized(subscribersLock) {
                hasOpenHandle = true
            }
            val outGen = LongArray(1)
            AlienDBNative.nativeDbManifestGeneration(opened, outGen)
            AlienDBOpenResult(
                writable = outFlags[1] != 0,
                durabilityDegraded = outFlags[2] != 0,
                manifestGeneration = outGen[0]
            )
        }

    /**
     * Open an existing database with R2 options (mmap override, openVerify, segFormat, and pre-replay SearchDefs)
     * via the versioned adm_db_open_with_opts2 ABI. A corrupt open after downgrade must never trigger recreation.
     */
    suspend fun open(name: String, options: OpenOptions): AlienDBOpenResult =
        runOnDbThread {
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
            if (opened <= 0L || outFlags[0] != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(outFlags[0]))
            }
            dbHandle = opened
            synchronized(subscribersLock) {
                hasOpenHandle = true
            }
            val outGen = LongArray(1)
            AlienDBNative.nativeDbManifestGeneration(opened, outGen)
            AlienDBOpenResult(
                writable = outFlags[1] != 0,
                durabilityDegraded = outFlags[2] != 0,
                manifestGeneration = outGen[0]
            )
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
    ): AlienDBOpenResult = runOnDbThread {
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
        if (opened <= 0L || outFlags[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outFlags[0]))
        }
        dbHandle = opened
        synchronized(subscribersLock) {
            hasOpenHandle = true
        }
        val outGen = LongArray(1)
        AlienDBNative.nativeDbManifestGeneration(opened, outGen)
        AlienDBOpenResult(
            writable = outFlags[1] != 0,
            durabilityDegraded = outFlags[2] != 0,
            manifestGeneration = outGen[0]
        )
    }

    /** Return the authenticated manifest generation of the currently open database handle. */
    suspend fun manifestGeneration(): Long = runOnDbThread {
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
        val outGen = LongArray(1)
        val rc = AlienDBNative.nativeDbManifestGeneration(dbHandle, outGen)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outGen[0]
    }

    /** Seal a raw ADMC sync envelope with ADME v1 direction separation (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncSeal(direction: Int, rawAdmc: ByteArray): ByteArray = runOnDbThread {
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
        val outStatus = IntArray(1)
        val outEnv = AlienDBNative.nativeDbSyncSeal(dbHandle, direction, rawAdmc, outStatus)
        if (outEnv == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        outEnv
    }

    /** Open and authenticate an ADME v1 sealed ADMC sync envelope with expected direction (1 = SyncReq, 2 = SyncResp). */
    suspend fun syncOpen(expectedDir: Int, sealedEnv: ByteArray): ByteArray = runOnDbThread {
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
        val outStatus = IntArray(1)
        val outAdmc = AlienDBNative.nativeDbSyncOpen(dbHandle, expectedDir, sealedEnv, outStatus)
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
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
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
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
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
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
        if (request.isEmpty() || request.size > MAX_REQUEST_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "request exceeds 16 MiB ADMQ limit")
        }
        if (request.size >= 16) {
            val op = (request[12].toInt() and 0xFF) or
                ((request[13].toInt() and 0xFF) shl 8) or
                ((request[14].toInt() and 0xFF) shl 16) or
                ((request[15].toInt() and 0xFF) shl 24)
            if (op == 16 || (op in 48..51) || (op in 64..69)) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "raw storage-pump/storage-report opcode $op disallowed in execRaw"
                )
            }
            if (op == 70 && request.size >= 30 &&
                request[0] == 0x41.toByte() && request[1] == 0x44.toByte() &&
                request[2] == 0x4D.toByte() && request[3] == 0x51.toByte() &&
                request[16] == 7.toByte()
            ) {
                val cnt = (request[17].toInt() and 0xFF) or
                    ((request[18].toInt() and 0xFF) shl 8) or
                    ((request[19].toInt() and 0xFF) shl 16) or
                    ((request[20].toInt() and 0xFF) shl 24)
                if (cnt >= 1 && request[21] == 3.toByte()) {
                    var act = 0L
                    for (i in 0 until 8) {
                        act = act or ((request[22 + i].toLong() and 0xFFL) shl (i * 8))
                    }
                    if (act == 1L || act == 2L) {
                        throw AlienDBException(
                            AlienDBStatus.BAD_ARG,
                            "raw OP-MAINTAIN action $act disallowed in execRaw; use maintainCheckpoint()"
                        )
                    }
                }
            }
        }
        val outStatus = IntArray(1)
        val resp = AlienDBNative.nativeDbExecRaw(dbHandle, request, outStatus)
        val lossRange = LongArray(2)
        val polled = AlienDBNative.nativePollDurabilityLoss(dbHandle, lossRange)
        if (polled > 0) {
            deliverDurabilityLoss(AlienDBDurabilityLossEvent(lossRange[0], lossRange[1]))
        }
        if (resp == null || outStatus[0] != AlienDBStatus.OK.code) {
            val st = AlienDBStatus.fromCode(outStatus[0])
            val msg = if (st == AlienDBStatus.DURABILITY_LOST && polled > 0) {
                "AlienDB durability lost for LSN range ${lossRange[0]}..${lossRange[1]}"
            } else {
                "AlienDB error: ${st.name} (${st.code})"
            }
            throw AlienDBException(st, msg)
        }
        resp
    }

    private fun checkPumpRespLocked(resp: ByteArray?, status: Int): ByteArray {
        val lossRange = LongArray(2)
        val polled = AlienDBNative.nativePollDurabilityLoss(dbHandle, lossRange)
        if (polled > 0) {
            deliverDurabilityLoss(AlienDBDurabilityLossEvent(lossRange[0], lossRange[1]))
        }
        if (resp == null || status != AlienDBStatus.OK.code) {
            val st = AlienDBStatus.fromCode(status)
            val msg = if (st == AlienDBStatus.DURABILITY_LOST && polled > 0) {
                "AlienDB durability lost for LSN range ${lossRange[0]}..${lossRange[1]}"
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
        val req = AdmqValue.encodeRequest(AlienDBOp.NEW_ID, AdmqValue.ListVal(listOf(AdmqValue.BytesVal(rnd))))
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val lossRange = LongArray(2)
        val polled = AlienDBNative.nativePollDurabilityLoss(dbHandle, lossRange)
        if (polled > 0) {
            deliverDurabilityLoss(AlienDBDurabilityLossEvent(lossRange[0], lossRange[1]))
        }
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outLsn[0]
    }

    /** Point-read a single row by (tableId, pk) via OP-GET. */
    suspend fun get(tableId: Long, pk: Long): AlienDBRow? {
        val req = AdmqValue.encodeRequest(
            AlienDBOp.GET,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(tableId), AdmqValue.IntVal(pk)))
        )
        val body = AdmrCodec.decodeOkBody(execRaw(req))
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get response")
        if (items.size != 2) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get arity")
        val found = items[0].asBool() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid get found flag")
        if (!found || items[1] is AdmrValue.Null) return null
        return AdmrCodec.decodeRow(items[1])
    }

    /** Execute an AQL query spec list via OP-QUERY. */
    suspend fun query(spec: List<AdmqValue>): AlienDBQueryResult {
        val req = AdmqValue.encodeRequest(AlienDBOp.QUERY, AdmqValue.ListVal(spec))
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val req = AdmqValue.encodeRequest(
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
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val req = AdmqValue.encodeRequest(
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
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.NOT_OPEN, "database handle is not open")
        }
        val cnt = AlienDBNative.nativeMappedSegmentCount(dbHandle)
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
        val req = AdmqValue.encodeRequest(
            AlienDBOp.MAINTAIN,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(25L), AdmqValue.IntVal(structId)))
        )
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val req = AdmqValue.encodeRequest(
            AlienDBOp.MAINTAIN,
            AdmqValue.ListVal(args)
        )
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val req = AdmqValue.encodeRequest(AlienDBOp.STATS, AdmqValue.Null)
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
        val req = AdmqValue.encodeRequest(AlienDBOp.POLL, AdmqValue.Null)
        val body = AdmrCodec.decodeOkBody(execRaw(req))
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
    suspend fun syncCreateGroup(groupId: Long, freeBytes: Long? = null): AlienDBSyncBindResult = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val fb = freeBytes ?: sampleFreeBytesLocked()
        val req = AdmqValue.encodeRequest(
            AlienDBOp.SYNC_CREATE_GROUP,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(groupId), AdmqValue.IntVal(fb)))
        )
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbSyncStepDurable(dbHandle, req, outStatus), outStatus[0])
        val items = AdmrCodec.decodeOkBody(resp).asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncCreateGroup response")
        if (items.size != 4) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncCreateGroup arity")
        AlienDBSyncBindResult(
            groupId = items[0].asInt() ?: 0L,
            lsn = items[1].asInt() ?: 0L,
            flushBeforePublish = items[3].asBool() ?: false
        )
    }

    /** Join and durably bind an existing CRDT sync group via OP-SYNC-JOIN. */
    suspend fun syncJoin(groupId: Long, freeBytes: Long? = null): AlienDBSyncBindResult = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val fb = freeBytes ?: sampleFreeBytesLocked()
        val req = AdmqValue.encodeRequest(
            AlienDBOp.SYNC_JOIN,
            AdmqValue.ListVal(listOf(AdmqValue.IntVal(groupId), AdmqValue.IntVal(fb)))
        )
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbSyncStepDurable(dbHandle, req, outStatus), outStatus[0])
        val items = AdmrCodec.decodeOkBody(resp).asList()
            ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncJoin response")
        if (items.size != 4) throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncJoin arity")
        AlienDBSyncBindResult(
            groupId = items[0].asInt() ?: 0L,
            lsn = items[1].asInt() ?: 0L,
            flushBeforePublish = items[3].asBool() ?: false
        )
    }

    /** Start or resume a CRDT requester sync pass via OP-SYNC-PASS. */
    suspend fun syncPass(
        peerId: String,
        passId: Long,
        budgetRoundTrips: Long = 16L
    ): AlienDBSyncPassStep = runOnDbThread {
        if (dbHandle == 0L) throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        val req = AdmqValue.encodeRequest(
            AlienDBOp.SYNC_PASS,
            AdmqValue.ListVal(
                listOf(AdmqValue.StringVal(peerId), AdmqValue.IntVal(passId), AdmqValue.IntVal(budgetRoundTrips))
            )
        )
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbSyncStepDurable(dbHandle, req, outStatus), outStatus[0])
        val items = AdmrCodec.decodeOkBody(resp).asList()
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
        val req = AdmqValue.encodeRequest(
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
        )
        val outStatus = IntArray(1)
        val resp = checkPumpRespLocked(AlienDBNative.nativeDbSyncStepDurable(dbHandle, req, outStatus), outStatus[0])
        val items = AdmrCodec.decodeOkBody(resp).asList()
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
        val req = AdmqValue.encodeRequest(AlienDBOp.SYNC_ABORT, AdmqValue.ListVal(listOf(AdmqValue.StringVal(peerId))))
        val body = AdmrCodec.decodeOkBody(execRaw(req))
        val items = body.asList() ?: throw AlienDBException(AlienDBStatus.BAD_RECORD, "invalid syncAbort response")
        return items.firstOrNull()?.asInt() ?: 0L
    }

    /** Run the clean close fence on the open database handle, cancelling any in-flight checkpoint first. */
    suspend fun closeDatabase() {
        requestCheckpointCancel()
        runOnDbThread {
            val err = closeDbHandleLocked()
            if (err != null) {
                throw err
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
    fun observeDurabilityLoss(): Flow<AlienDBDurabilityLossEvent> = callbackFlow {
        if (lifecycleState.get() != STATE_OPEN) {
            close()
            return@callbackFlow
        }
        val id = nextSubscriberId.getAndIncrement()
        val ch = Channel<AlienDBDurabilityLossEvent>(capacity = 16, onBufferOverflow = BufferOverflow.DROP_OLDEST)
        synchronized(subscribersLock) {
            if (lifecycleState.get() != STATE_OPEN || !hasOpenHandle) {
                ch.close()
                close()
                return@callbackFlow
            }
            durabilitySubscribers[id] = ch
        }
        try {
            for (event in ch) {
                trySend(event)
            }
            close()
        } finally {
            synchronized(subscribersLock) {
                durabilitySubscribers.remove(id)
            }
            ch.close()
        }
        awaitClose {
            synchronized(subscribersLock) {
                durabilitySubscribers.remove(id)
            }
            ch.close()
        }
    }

    /** Observe coalesced live-query invalidation hints for a validated queryTag; terminates on close/shutdown. */
    fun observeLiveHints(queryTag: String): Flow<AlienDBLiveHint> {
        validateBridgeQueryTag(queryTag)
        return callbackFlow {
            if (lifecycleState.get() != STATE_OPEN) {
                close()
                return@callbackFlow
            }
            val id = nextSubscriberId.getAndIncrement()
            val ch = Channel<AlienDBLiveHint>(capacity = 1, onBufferOverflow = BufferOverflow.DROP_OLDEST)
            synchronized(subscribersLock) {
                if (lifecycleState.get() != STATE_OPEN || !hasOpenHandle) {
                    ch.close()
                    close()
                    return@callbackFlow
                }
                liveSubscribers[id] = LiveSubscriber(queryTag, ch)
            }
            try {
                for (hint in ch) {
                    trySend(hint)
                }
                close()
            } finally {
                synchronized(subscribersLock) {
                    liveSubscribers.remove(id)
                }
                ch.close()
            }
            awaitClose {
                synchronized(subscribersLock) {
                    liveSubscribers.remove(id)
                }
                ch.close()
            }
        }
    }

    /** Emit a validated touch.bridge.db.v1 hint through JNI adm_bridge_emit_hint, coalescing non-decreasing generations. */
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

    /** Close any open database, destroy the native shell, terminate all Flows, and shut down the dispatcher. */
    suspend fun shutdown() {
        if (!lifecycleState.compareAndSet(STATE_OPEN, STATE_CLOSING)) {
            return
        }
        requestCheckpointCancel()
        var firstErr: Throwable? = null
        try {
            withContext(dbDispatcher) {
                firstErr = closeDbHandleLocked()
                if (shellHandle != 0L) {
                    val s = shellHandle
                    val rc = AlienDBNative.nativeShellDestroy(s)
                    if (rc == AlienDBStatus.OK.code) {
                        shellHandle = 0L
                    } else if (firstErr == null) {
                        firstErr = AlienDBException(AlienDBStatus.fromCode(rc))
                    }
                }
            }
        } catch (_: RejectedExecutionException) {
            // Already shut down concurrently.
        } finally {
            lifecycleState.set(STATE_CLOSED)
            closeAllObservationFlows()
            dbDispatcher.close()
            dbExecutor.shutdown()
        }
        firstErr?.let { throw it }
    }

    /** Synchronous AutoCloseable shutdown for try-with-resources / Kotlin use { ... } blocks. */
    override fun close() {
        if (!lifecycleState.compareAndSet(STATE_OPEN, STATE_CLOSING)) {
            return
        }
        requestCheckpointCancel()
        var firstErr: Throwable? = null
        val teardown = {
            firstErr = closeDbHandleLocked()
            if (shellHandle != 0L) {
                val s = shellHandle
                val rc = AlienDBNative.nativeShellDestroy(s)
                if (rc == AlienDBStatus.OK.code) {
                    shellHandle = 0L
                } else if (firstErr == null) {
                    firstErr = AlienDBException(AlienDBStatus.fromCode(rc))
                }
            }
        }
        try {
            if (Thread.currentThread() === dbThread) {
                teardown()
            } else {
                dbExecutor.submit(teardown).get()
            }
        } catch (_: RejectedExecutionException) {
            // Already shut down concurrently.
        } finally {
            lifecycleState.set(STATE_CLOSED)
            closeAllObservationFlows()
            dbDispatcher.close()
            dbExecutor.shutdown()
        }
        firstErr?.let { throw it }
    }
}
