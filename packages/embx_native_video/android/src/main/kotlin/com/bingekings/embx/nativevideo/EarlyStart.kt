package com.bingekings.embx.nativevideo

import android.net.Uri
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.common.util.Util
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSourceUtil
import androidx.media3.datasource.DataSpec
import androidx.media3.extractor.Extractor
import androidx.media3.extractor.ExtractorInput
import androidx.media3.extractor.ExtractorOutput
import androidx.media3.extractor.ForwardingExtractor
import androidx.media3.extractor.ForwardingExtractorOutput
import androidx.media3.extractor.PositionHolder
import androidx.media3.extractor.SeekMap
import androidx.media3.extractor.SeekPoint
import java.io.EOFException
import java.io.File
import java.io.IOException
import java.io.InterruptedIOException
import java.util.UUID
import java.util.concurrent.ExecutionException
import java.util.concurrent.FutureTask

/** One seek point: when it is, in the file's own ticks, and where its cluster starts. */
internal class Cue(val ticks: Long, val clusterPosition: Long)

/**
 * A Matroska file's seek points (its Cues), read on a connection of their own.
 *
 * They usually sit near the end of the file. Media3 leaves the start, reads
 * them and opens the start again before anything plays, which on a slow
 * server costs seconds. Read beside the start instead, they hold up only a
 * jump made before they are in. [store] keeps them, so the next start of the
 * same file has them at once.
 */
@UnstableApi
internal class CueIndex(
    private val uri: Uri,
    private val dataSourceFactory: DataSource.Factory,
    private val store: CueStore,
) {
    private var cuesPosition = 0L
    private var segmentStart = 0L
    private var storeKey = ""

    @Volatile
    var isStarted = false
        private set

    @Volatile
    private var closed = false

    /** The seek points of each track, or null until they have been read. */
    @Volatile
    var cuesByTrack: Map<Int, List<Cue>>? = null
        private set

    private val reading = FutureTask { read() }

    /**
     * Starts reading the Cues at [cuesPosition] of a segment whose content
     * begins at [segmentStart] and is [segmentSize] long, or takes the ones
     * kept from last time. False when they are near enough to the start that
     * Media3's own way costs nothing.
     */
    @Synchronized
    fun start(cuesPosition: Long, segmentStart: Long, segmentSize: Long): Boolean {
        if (isStarted) return true
        if (cuesPosition - segmentStart < NEAR_START_BYTES) return false
        this.cuesPosition = cuesPosition
        this.segmentStart = segmentStart
        isStarted = true
        storeKey = CueStore.key(uri, segmentStart, segmentSize, cuesPosition)
        cuesByTrack = store.read(storeKey)?.let(::parseKept)
        if (cuesByTrack != null) return true
        Thread(reading, "MatroskaCues").apply { isDaemon = true }.start()
        return true
    }

    /**
     * Finds the Cues from the head of the file on a connection of its own, for
     * a start that is held before the player opens the file. Whatever goes
     * wrong here is left to the extractor, which looks for them itself.
     */
    fun prefetch() {
        Thread({
            try {
                locate()
            } catch (_: Exception) {
            }
        }, "MatroskaCuesPrefetch").apply { isDaemon = true }.start()
    }

    private fun locate() {
        val source = dataSourceFactory.createDataSource()
        val head = ByteArray(HEAD_BYTES)
        try {
            source.open(DataSpec.Builder().setUri(uri).build())
            source.readFully(head)
        } finally {
            DataSourceUtil.closeQuietly(source)
        }
        val cursor = EbmlCursor(head, 0, head.size)
        // Anything but Matroska, or a head laid out some other way, stops here.
        if (cursor.readId() != ID_EBML) return
        cursor.skip(cursor.readSize())
        if (cursor.readId() != ID_SEGMENT) return
        val segmentSize = cursor.readSize()
        val segmentStart = cursor.position.toLong()
        while (cursor.readId() != ID_SEEK_HEAD) cursor.skip(cursor.readSize())
        val seekHeadSize = cursor.readSize()
        if (seekHeadSize > head.size - cursor.position) return
        val seekHead = EbmlCursor(head, cursor.position, cursor.position + seekHeadSize.toInt())
        seekHead.forEachChild { id, entry ->
            if (id != ID_SEEK) return@forEachChild
            var target = -1L
            var position = -1L
            entry.forEachChild { childId, child ->
                when (childId) {
                    ID_SEEK_ID -> target = child.readUnsigned()
                    ID_SEEK_POSITION -> position = child.readUnsigned()
                }
            }
            if (target == ID_CUES && position >= 0) {
                if (!closed) start(segmentStart + position, segmentStart, segmentSize)
                return
            }
        }
    }

    /** Waits for the seek points, and tries once more here if reading them failed. */
    @Throws(IOException::class)
    fun await(): Map<Int, List<Cue>> {
        cuesByTrack?.let { return it }
        try {
            reading.get()
        } catch (_: ExecutionException) {
            // Read again below, on the caller's thread.
        } catch (_: InterruptedException) {
            throw InterruptedIOException("Waiting for the seek points was interrupted")
        }
        return cuesByTrack ?: read()
    }

    fun close() {
        closed = true
    }

    private fun read(): Map<Int, List<Cue>> {
        val source = dataSourceFactory.createDataSource()
        try {
            source.open(DataSpec.Builder().setUri(uri).setPosition(cuesPosition).build())
            val header = ByteArray(MAX_HEADER_BYTES)
            source.readFully(header)
            val cursor = EbmlCursor(header, 0, header.size)
            val id = cursor.readId()
            val size = cursor.readSize()
            if (id != ID_CUES || size !in 1..MAX_CUES_BYTES) {
                throw IOException("No readable Cues at $cuesPosition")
            }
            val content = ByteArray(size.toInt())
            val inHeader = minOf(header.size - cursor.position, content.size)
            header.copyInto(content, 0, cursor.position, cursor.position + inHeader)
            source.readFully(content, inHeader)
            val cues = parse(content)
            if (cues.isEmpty()) throw IOException("The Cues at $cuesPosition are empty")
            cuesByTrack = cues
            store.write(storeKey, content)
            return cues
        } catch (e: IndexOutOfBoundsException) {
            throw IOException("The Cues at $cuesPosition are damaged", e)
        } finally {
            DataSourceUtil.closeQuietly(source)
        }
    }

    private fun DataSource.readFully(target: ByteArray, from: Int = 0) {
        var offset = from
        while (offset < target.size) {
            if (closed) throw InterruptedIOException("The source was closed")
            val count = read(target, offset, target.size - offset)
            if (count == C.RESULT_END_OF_INPUT) throw EOFException()
            offset += count
        }
    }

    private fun parseKept(content: ByteArray): Map<Int, List<Cue>>? = try {
        parse(content).takeIf { it.isNotEmpty() }
    } catch (_: IndexOutOfBoundsException) {
        null
    }

    private fun parse(content: ByteArray): Map<Int, List<Cue>> {
        val cues = HashMap<Int, MutableList<Cue>>()
        EbmlCursor(content, 0, content.size).forEachChild { id, point ->
            if (id != ID_CUE_POINT) return@forEachChild
            var ticks = -1L
            val positions = ArrayList<Pair<Int, Long>>(1)
            point.forEachChild { childId, child ->
                when (childId) {
                    ID_CUE_TIME -> ticks = child.readUnsigned()
                    ID_CUE_TRACK_POSITIONS -> child.readTrackPosition()?.let(positions::add)
                }
            }
            if (ticks < 0) return@forEachChild
            for ((track, position) in positions) {
                cues.getOrPut(track) { ArrayList() }.add(Cue(ticks, segmentStart + position))
            }
        }
        for (list in cues.values) list.sortBy { it.ticks }
        return cues
    }

    private fun EbmlCursor.readTrackPosition(): Pair<Int, Long>? {
        var track = -1L
        var position = -1L
        forEachChild { id, child ->
            when (id) {
                ID_CUE_TRACK -> track = child.readUnsigned()
                ID_CUE_CLUSTER_POSITION -> if (position < 0) position = child.readUnsigned()
            }
        }
        return if (track < 0 || position < 0) null else track.toInt() to position
    }

    private companion object {
        /** Under this, the Cues are already on their way with the start. */
        const val NEAR_START_BYTES = 8L * 1024 * 1024

        /** Far above any real film's, so a damaged size can't exhaust a weak box. */
        const val MAX_CUES_BYTES = 16L * 1024 * 1024

        /** A four byte id and the longest size field. */
        const val MAX_HEADER_BYTES = 12

        /** The seek head sits right after the file's own header. */
        const val HEAD_BYTES = 16 * 1024

        const val ID_EBML = 0x1A45DFA3L
        const val ID_SEGMENT = 0x18538067L
        const val ID_SEEK_HEAD = 0x114D9B74L
        const val ID_SEEK = 0x4DBBL
        const val ID_SEEK_ID = 0x53ABL
        const val ID_SEEK_POSITION = 0x53ACL
        const val ID_CUES = 0x1C53BB6BL
        const val ID_CUE_POINT = 0xBBL
        const val ID_CUE_TIME = 0xB3L
        const val ID_CUE_TRACK_POSITIONS = 0xB7L
        const val ID_CUE_TRACK = 0xF7L
        const val ID_CUE_CLUSTER_POSITION = 0xF1L
    }
}

/** The seek points of the last [MAX_FILES] files played, as they stand in the file. */
internal class CueStore(private val directory: File) {

    fun read(key: String): ByteArray? = try {
        val file = File(directory, key)
        if (file.exists()) file.readBytes().also { file.setLastModified(System.currentTimeMillis()) } else null
    } catch (_: IOException) {
        null
    }

    // Written beside its place and moved there, so a kept file is always whole.
    fun write(key: String, content: ByteArray) {
        if (content.size > MAX_BYTES) return
        try {
            directory.mkdirs()
            val part = File.createTempFile("part", null, directory)
            part.writeBytes(content)
            if (!part.renameTo(File(directory, key))) part.delete()
            directory.listFiles()?.sortedByDescending { it.lastModified() }?.drop(MAX_FILES)?.forEach { it.delete() }
        } catch (_: IOException) {
            // A full disk only costs the next start its head start.
        }
    }

    companion object {
        private const val MAX_FILES = 50
        private const val MAX_BYTES = 2 * 1024 * 1024

        /**
         * Names one version of one file: where it is served from, less the
         * session and token in the address, and the sizes its own header gives.
         */
        fun key(uri: Uri, segmentStart: Long, segmentSize: Long, cuesPosition: Long): String {
            val source = uri.queryParameterNames.firstOrNull { it.equals("MediaSourceId", ignoreCase = true) }
                ?.let(uri::getQueryParameter)
            val name = "${uri.authority}${uri.path}|$source|$segmentStart|$segmentSize|$cuesPosition"
            return UUID.nameUUIDFromBytes(name.toByteArray()).toString()
        }
    }
}

/** Reads EBML elements out of [data] between [position] and [end]. */
private class EbmlCursor(private val data: ByteArray, var position: Int, private val end: Int) {

    fun readId(): Long = readVarint(keepMarker = true)

    fun readSize(): Long = readVarint(keepMarker = false)

    fun skip(size: Long) {
        if (size > end - position) throw IndexOutOfBoundsException("Element past the end")
        position += size.toInt()
    }

    /** The rest of this cursor as one unsigned number. */
    fun readUnsigned(): Long {
        var value = 0L
        while (position < end) value = (value shl 8) or (data[position++].toLong() and 0xFF)
        return value
    }

    inline fun forEachChild(action: (id: Long, child: EbmlCursor) -> Unit) {
        while (position < end) {
            val id = readId()
            val size = readSize()
            if (size > end - position) throw IndexOutOfBoundsException("Element past its parent")
            val childEnd = position + size.toInt()
            action(id, EbmlCursor(data, position, childEnd))
            position = childEnd
        }
    }

    private fun readVarint(keepMarker: Boolean): Long {
        val first = data[position].toInt() and 0xFF
        val length = Integer.numberOfLeadingZeros(first) - 23
        if (length > 8 || position + length > end) throw IndexOutOfBoundsException("Damaged element")
        var value = (if (keepMarker) first else first and (0xFF shr length)).toLong()
        for (i in 1 until length) value = (value shl 8) or (data[position + i].toLong() and 0xFF)
        position += length
        return value
    }
}

/**
 * Lets a Matroska file play from its start while its Cues are still being
 * read. The player is told at once that it can seek. A jump that comes before
 * the Cues do waits for them here, on the loading thread, and then opens the
 * file where Media3 would have.
 */
@UnstableApi
internal class EarlyStartExtractor private constructor(
    delegate: Extractor,
    private val matroska: EmbxMatroskaExtractor,
    private val index: CueIndex,
    private val onAttachmentSkipped: (AttachmentSkip) -> Unit,
) : ForwardingExtractor(delegate) {

    private var seekMap: CueSeekMap? = null

    /** The jump to resolve before reading on, or [C.TIME_UNSET]. */
    private var awaitedTimeUs = C.TIME_UNSET

    override fun init(output: ExtractorOutput) {
        super.init(object : ForwardingExtractorOutput(output) {
            override fun seekMap(seekMap: SeekMap) {
                if (!index.isStarted || seekMap.isSeekable || seekMap.durationUs == C.TIME_UNSET) {
                    super.seekMap(seekMap)
                    return
                }
                val early = CueSeekMap(
                    index, seekMap.durationUs, matroska.timecodeScale, matroska.videoTrackNumber,
                )
                this@EarlyStartExtractor.seekMap = early
                super.seekMap(early)
            }
        })
    }

    // Until the Cues are in, the seek map sends every jump to byte 0. No
    // cluster starts there, so that position always means "not known yet".
    override fun seek(position: Long, timeUs: Long) {
        awaitedTimeUs = if (seekMap != null && position == 0L) timeUs else C.TIME_UNSET
        super.seek(position, timeUs)
    }

    override fun read(input: ExtractorInput, seekPosition: PositionHolder): Int {
        val map = seekMap
        if (map == null || awaitedTimeUs == C.TIME_UNSET) {
            return try {
                super.read(input, seekPosition)
            } catch (skip: AttachmentSkip) {
                onAttachmentSkipped(skip)
                seekPosition.position = skip.position
                Extractor.RESULT_SEEK
            }
        }
        index.await()
        seekPosition.position = map.getSeekPoints(awaitedTimeUs).first.position
        awaitedTimeUs = C.TIME_UNSET
        return Extractor.RESULT_SEEK
    }

    override fun release() {
        index.close()
        super.release()
    }

    companion object {
        /** [extractor] set up to start early when it reads Matroska, else as it is. */
        fun wrap(
            extractor: Extractor,
            onAttachmentSkipped: (AttachmentSkip) -> Unit = {},
            createIndex: () -> CueIndex,
        ): Extractor {
            val matroska = extractor.underlyingImplementation as? EmbxMatroskaExtractor
                ?: return extractor
            val index = createIndex()
            matroska.cueIndex = index
            return EarlyStartExtractor(extractor, matroska, index, onAttachmentSkipped)
        }
    }
}

/** Seekable from the start, and answering from [index] once it has been read. */
@UnstableApi
private class CueSeekMap(
    private val index: CueIndex,
    private val durationUs: Long,
    private val timecodeScale: Long,
    private val videoTrackNumber: Int,
) : SeekMap {

    @Volatile
    private var points: List<SeekPoint>? = null

    // Asked for on the playback and the loading thread. Both would build the
    // same list, so a race only builds it twice.
    private fun points(): List<SeekPoint>? {
        points?.let { return it }
        val cues = index.cuesByTrack ?: return null
        val track = cues[videoTrackNumber] ?: cues.values.maxBy { it.size }
        return track.map {
            SeekPoint(Util.scaleLargeTimestamp(it.ticks, timecodeScale, 1000), it.clusterPosition)
        }.also { points = it }
    }

    override fun isSeekable(): Boolean = true

    override fun getDurationUs(): Long = durationUs

    override fun getSeekPoints(timeUs: Long): SeekMap.SeekPoints {
        val points = points() ?: return SeekMap.SeekPoints(SeekPoint.START)
        val after = points.binarySearch { if (it.timeUs <= timeUs) -1 else 1 }.inv()
        val at = points[(after - 1).coerceAtLeast(0)]
        val next = points.getOrNull(after)
        return if (at.timeUs >= timeUs || next == null) SeekMap.SeekPoints(at) else SeekMap.SeekPoints(at, next)
    }
}
