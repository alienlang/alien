package com.alien.dbmobile

import android.content.Context
import kotlinx.coroutines.ExecutorCoroutineDispatcher
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.channels.BufferOverflow
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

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
    IO(-16);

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

/** Result metadata returned when opening a database handle. */
data class AlienDBOpenResult(
    val writable: Boolean,
    val durabilityDegraded: Boolean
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

        /** Encode one ADMQ v1 request envelope with CRC32C trailer. */
        fun encodeRequest(opCode: Int, body: AdmqValue): ByteArray {
            val out = ByteArrayOutputStream(64)
            out.write(byteArrayOf(0x41, 0x44, 0x4D, 0x51)) // "ADMQ"
            writeLe32(out, 1)
            writeLe32(out, 0) // total length patched below
            writeLe32(out, opCode)
            encodeValue(body, 1, out)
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

        private fun encodeValue(v: AdmqValue, depth: Int, out: ByteArrayOutputStream) {
            if (depth > MAX_DEPTH) {
                throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ nesting exceeds depth $MAX_DEPTH")
            }
            when (v) {
                Null -> out.write(0)
                is BoolVal -> out.write(if (v.value) 2 else 1)
                is IntVal -> {
                    val checked = AlienDB.validateSigned61(v.value)
                    out.write(3)
                    writeLe64(out, checked)
                }
                is DoubleVal -> {
                    if (!v.value.isFinite()) {
                        throw AlienDBException(AlienDBStatus.BAD_ARG, "ADMQ requires finite f64 values")
                    }
                    val canonical = if (v.value == 0.0) 0.0 else v.value
                    out.write(4)
                    writeLe64(out, java.lang.Double.doubleToRawLongBits(canonical))
                }
                is StringVal -> {
                    val utf8 = v.value.toByteArray(Charsets.UTF_8)
                    out.write(5)
                    writeLe32(out, utf8.size)
                    out.write(utf8)
                }
                is BytesVal -> {
                    out.write(6)
                    writeLe32(out, v.value.size)
                    out.write(v.value)
                }
                is ListVal -> {
                    out.write(7)
                    writeLe32(out, v.items.size)
                    for (item in v.items) {
                        encodeValue(item, depth + 1, out)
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

        private fun crc32c(data: ByteArray, offset: Int, length: Int): Int {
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
    external fun nativeDbCreate(
        shellHandle: Long,
        dbName: String,
        durMode: Int,
        heapBudgetBytes: Long,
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
    external fun nativeDbExecRaw(
        dbHandle: Long,
        reqBytes: ByteArray,
        outStatus: IntArray
    ): ByteArray?

    @JvmStatic
    external fun nativeDbClose(dbHandle: Long): Int

    @JvmStatic
    external fun nativeDbDestroy(shellHandle: Long, dbName: String): Int

    @JvmStatic
    external fun nativeProfileLevel(shellHandle: Long): Int

    @JvmStatic
    external fun nativeValidateBridgeStoreId(storeId: String): Int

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
) {

    private val dbDispatcher: ExecutorCoroutineDispatcher =
        Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "AlienDB-Mobile").apply { isDaemon = true }
        }.asCoroutineDispatcher()

    private var shellHandle: Long = 0L
    private var dbHandle: Long = 0L
    private val liveGenerations = HashMap<String, Long>()
    private val liveHintsFlow = MutableSharedFlow<AlienDBLiveHint>(
        replay = 0,
        extraBufferCapacity = 64,
        onBufferOverflow = BufferOverflow.DROP_OLDEST
    )

    companion object {
        const val BRIDGE_KIND_DB: String = "touch.bridge.db.v1"
        const val STORAGE_NO_BACKUP_DIR: String = "no_backup"
        const val STORAGE_ROOT_DIR: String = "AlienDB-Mobile-v1"
        const val MAX_REQUEST_BYTES: Int = 16 * 1024 * 1024
        const val MAX_RESPONSE_BYTES: Int = 4 * 1024 * 1024
        const val MAX_DATABASE_NAME_BYTES: Int = 120
        const val MAX_BRIDGE_STORE_ID_BYTES: Int = 64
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
        fun fromContext(
            context: Context,
            processBudgetBytes: Long = DEFAULT_PROCESS_BUDGET_BYTES,
            maxOpenSlots: Int = DEFAULT_MAX_OPEN_SLOTS
        ): AlienDB {
            val dataDir = context.dataDir
            val rootDir = computeStorageRoot(dataDir)
            return AlienDB(rootDir, dataDir, processBudgetBytes, maxOpenSlots)
        }

        /** Construct an AlienDB wrapper from an explicit container directory (for host tests). */
        fun fromContainerDir(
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

        /** Validate an AlienTouch touch.bridge.db.v1 store-id (1..64 ASCII bytes, [A-Za-z0-9._:-], no '..'). */
        fun validateBridgeStoreId(storeId: String) {
            val bytes = storeId.toByteArray(Charsets.UTF_8)
            if (bytes.isEmpty() || bytes.size > MAX_BRIDGE_STORE_ID_BYTES) {
                throw AlienDBException(
                    AlienDBStatus.BAD_ARG,
                    "touch.bridge.db.v1 store-id '$storeId' violates 1..64 byte limit"
                )
            }
            var prev = 0
            for (raw in bytes) {
                val b = raw.toInt() and 0xFF
                if (b == 46 && prev == 46) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "store-id cannot contain '..'")
                }
                val ok = (b in 48..57) || (b in 65..90) || (b in 97..122) ||
                    b == 45 || b == 46 || b == 58 || b == 95
                if (!ok) {
                    throw AlienDBException(AlienDBStatus.BAD_ARG, "store-id contains invalid ASCII byte $b")
                }
                prev = b
            }
            val nativeRc = AlienDBNative.nativeValidateBridgeStoreId(storeId)
            if (nativeRc != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(nativeRc), "native rejected bridge store-id '$storeId'")
            }
        }
    }

    private fun ensureShellLocked(): Long {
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
        if (created == 0L || outStatus[0] != AlienDBStatus.OK.code) {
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

    /** Create a new database under <dataDir>/no_backup/AlienDB-Mobile-v1/. */
    suspend fun create(
        name: String,
        durabilityMode: AlienDBDurabilityMode = AlienDBDurabilityMode.FULL,
        heapBudgetBytes: Long = DEFAULT_HEAP_BUDGET_BYTES,
        createRequest: ByteArray
    ): ByteArray = withContext(dbDispatcher) {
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

    /** Open an existing database on the dedicated single-thread CoroutineDispatcher. */
    suspend fun open(name: String, requireWritable: Boolean = true): AlienDBOpenResult =
        withContext(dbDispatcher) {
            validateDatabaseName(name)
            if (dbHandle != 0L) {
                throw AlienDBException(AlienDBStatus.LOCKED, "database handle already open")
            }
            val shell = ensureShellLocked()
            val outFlags = IntArray(3)
            val opened = AlienDBNative.nativeDbOpen(shell, name, requireWritable, outFlags)
            if (opened == 0L || outFlags[0] != AlienDBStatus.OK.code) {
                throw AlienDBException(AlienDBStatus.fromCode(outFlags[0]))
            }
            dbHandle = opened
            AlienDBOpenResult(
                writable = outFlags[1] != 0,
                durabilityDegraded = outFlags[2] != 0
            )
        }

    /** Execute one framed ADMQ request on the open database handle and return the ADMR response. */
    suspend fun execRaw(request: ByteArray): ByteArray = withContext(dbDispatcher) {
        if (dbHandle == 0L) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "database handle is not open")
        }
        if (request.isEmpty() || request.size > MAX_REQUEST_BYTES) {
            throw AlienDBException(AlienDBStatus.BAD_ARG, "request exceeds 16 MiB ADMQ limit")
        }
        val outStatus = IntArray(1)
        val resp = AlienDBNative.nativeDbExecRaw(dbHandle, request, outStatus)
        if (resp == null || outStatus[0] != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(outStatus[0]))
        }
        resp
    }

    /** Run the clean close fence on the open database handle. */
    suspend fun close() = withContext(dbDispatcher) {
        val h = dbHandle
        if (h == 0L) return@withContext
        dbHandle = 0L
        liveGenerations.clear()
        val rc = AlienDBNative.nativeDbClose(h)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
    }

    /** Destroy a database by name under lifecycle exclusion (S9). */
    suspend fun destroy(name: String) = withContext(dbDispatcher) {
        validateDatabaseName(name)
        val shell = ensureShellLocked()
        val rc = AlienDBNative.nativeDbDestroy(shell, name)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
    }

    /** Detect the platform durability class for the storage root. */
    suspend fun detectDurabilityClass(): AlienDBDurabilityClass = withContext(dbDispatcher) {
        val shell = ensureShellLocked()
        val outClass = IntArray(1)
        val rc = AlienDBNative.nativeDetectDurabilityClass(shell, outClass)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        AlienDBDurabilityClass.fromCode(outClass[0])
    }

    /** Query available storage bytes for the storage root. */
    suspend fun freeSpaceBytes(): Long = withContext(dbDispatcher) {
        val shell = ensureShellLocked()
        val outBytes = LongArray(1)
        val rc = AlienDBNative.nativeFreeSpaceBytes(shell, outBytes)
        if (rc != AlienDBStatus.OK.code) {
            throw AlienDBException(AlienDBStatus.fromCode(rc))
        }
        outBytes[0]
    }

    /** Return the compiled engine profile level (1=core, 2=search, 3=full). */
    suspend fun profileLevel(): Int = withContext(dbDispatcher) {
        val shell = ensureShellLocked()
        AlienDBNative.nativeProfileLevel(shell)
    }

    /** Observe coalesced live-query invalidation hints for a queryTag (zero result payloads). */
    fun observeLiveHints(queryTag: String): Flow<AlienDBLiveHint> =
        liveHintsFlow.filter { it.queryTag == queryTag }

    /** Emit a validated touch.bridge.db.v1 hint, coalescing non-decreasing generations. */
    suspend fun emitLiveHint(storeId: String, queryTag: String, generation: Long) =
        withContext(dbDispatcher) {
            validateBridgeStoreId(storeId)
            val key = "$storeId\u0000$queryTag"
            val prev = liveGenerations[key] ?: -1L
            if (generation >= prev) {
                liveGenerations[key] = generation
                liveHintsFlow.tryEmit(AlienDBLiveHint(storeId, queryTag, generation))
            }
        }

    /** Close any open database, destroy the native shell, and shut down the dedicated dispatcher. */
    suspend fun shutdown() {
        var firstErr: Throwable? = null
        try {
            withContext(dbDispatcher) {
                if (dbHandle != 0L) {
                    val h = dbHandle
                    dbHandle = 0L
                    val rc = AlienDBNative.nativeDbClose(h)
                    if (rc != AlienDBStatus.OK.code) {
                        firstErr = AlienDBException(AlienDBStatus.fromCode(rc))
                    }
                }
                if (shellHandle != 0L) {
                    val s = shellHandle
                    shellHandle = 0L
                    val rc = AlienDBNative.nativeShellDestroy(s)
                    if (rc != AlienDBStatus.OK.code && firstErr == null) {
                        firstErr = AlienDBException(AlienDBStatus.fromCode(rc))
                    }
                }
                liveGenerations.clear()
            }
        } finally {
            dbDispatcher.close()
        }
        firstErr?.let { throw it }
    }
}
