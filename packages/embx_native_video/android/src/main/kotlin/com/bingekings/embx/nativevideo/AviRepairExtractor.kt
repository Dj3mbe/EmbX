package com.bingekings.embx.nativevideo

import androidx.annotation.OptIn
import androidx.media3.common.util.Log
import androidx.media3.common.util.UnstableApi
import androidx.media3.extractor.Extractor
import androidx.media3.extractor.ExtractorInput
import androidx.media3.extractor.ExtractorsFactory
import androidx.media3.extractor.ForwardingExtractor
import androidx.media3.extractor.ForwardingExtractorInput
import androidx.media3.extractor.PositionHolder
import androidx.media3.extractor.avi.AviExtractor
import kotlin.math.abs

/**
 * Wraps Media3's AVI extractor in [AviRepairExtractor] and asks it first. AVI
 * files are known by their first 12 bytes, while the MP3 and AC-3 extractors
 * search further in and can take one for its sound track alone.
 */
@OptIn(UnstableApi::class)
fun ExtractorsFactory.withAviSupport(): ExtractorsFactory {
    return ExtractorsFactory {
        val (avi, others) = createExtractors().partition { it is AviExtractor }
        (avi.map<Extractor, Extractor>(::AviRepairExtractor) + others).toTypedArray()
    }
}

/**
 * Mends flaws of old AVI files that have Media3 time all of the sound near the
 * start, where the clock then stays. Media3 1.11 mends only the last of them.
 *
 * - The audio header's length is nowhere near the film's.
 * - It gives that length in bytes, without the sample size that says so.
 * - The index doesn't mark the audio chunks as key frames, so none are counted.
 *
 * What the file said goes to the log, for the report of one that stays stuck.
 */
@UnstableApi
internal class AviRepairExtractor(delegate: Extractor) : ForwardingExtractor(delegate) {

    private var source: ExtractorInput? = null
    private var repairedInput: RepairedInput? = null

    /** The size of the stream headers about to be read, or 0. */
    private var headersSize = 0

    /** The size of the index about to be read, or 0. */
    private var indexSize = 0

    override fun read(input: ExtractorInput, seekPosition: PositionHolder): Int {
        val wrapped = repairedInput?.takeIf { source === input }
            ?: RepairedInput(input).also {
                source = input
                repairedInput = it
            }
        return super.read(wrapped, seekPosition)
    }

    override fun seek(position: Long, timeUs: Long) {
        headersSize = 0
        indexSize = 0
        super.seek(position, timeUs)
    }

    // The extractor reads the heading of the stream headers, and of the index,
    // in one call and all that is under it in the next.
    private inner class RepairedInput(input: ExtractorInput) : ForwardingExtractorInput(input) {
        override fun readFully(target: ByteArray, offset: Int, length: Int) {
            super.readFully(target, offset, length)
            when (length) {
                headersSize -> {
                    AviStreams(target, offset, offset + length).repairAudio()
                    headersSize = 0
                }
                indexSize -> {
                    markAudioChunks(target, offset, length)
                    indexSize = 0
                }
                LIST_HEADING_BYTES -> if (target.intAt(offset + 8) == HDRL) {
                    headersSize = target.intAt(offset + 4) - 4
                }
                CHUNK_HEADING_BYTES -> if (target.intAt(offset) == IDX1) {
                    indexSize = target.intAt(offset + 4)
                }
            }
        }
    }

    private companion object {
        const val CHUNK_HEADING_BYTES = 8
        const val LIST_HEADING_BYTES = 12
        const val ENTRY_BYTES = 16
        const val HDRL = 0x6C726468
        const val IDX1 = 0x31786469
        const val KEY_FRAME = 0x10

        fun markAudioChunks(index: ByteArray, offset: Int, length: Int) {
            var chunks = 0
            var marked = 0
            for (entry in offset..offset + length - ENTRY_BYTES step ENTRY_BYTES) {
                // A chunk is named by its track number and kind, as in "01wb".
                if (index[entry + 2] == 'w'.code.toByte() && index[entry + 3] == 'b'.code.toByte()) {
                    val flags = index[entry + 4].toInt()
                    chunks++
                    if (flags and KEY_FRAME != 0) marked++
                    index[entry + 4] = (flags or KEY_FRAME).toByte()
                }
            }
            Log.w(TAG, "Index: $chunks sound chunks, $marked marked")
        }
    }
}

/** The stream headers of an AVI, held in [bytes] from [from] up to [end]. */
@UnstableApi
private class AviStreams(private val bytes: ByteArray, from: Int, private val end: Int) {

    private val streams = (from..end - HEADER_BYTES).filter { bytes.intAt(it) == STRH }

    fun repairAudio() {
        val video = streams.firstOrNull { bytes.intAt(it + TYPE) == VIDS && seconds(it) > 0 } ?: return
        for (audio in streams) {
            if (bytes.intAt(audio + TYPE) == AUDS) repairAudio(audio, video)
        }
    }

    private fun repairAudio(audio: Int, video: Int) {
        val filmSeconds = seconds(video)
        val format = audio + CHUNK_HEADING + bytes.intAt(audio + SIZE)
        val hasFormat = format in audio..end - FORMAT_BYTES && bytes.intAt(format) == STRF
        val codec = if (hasFormat) bytes.intAt(format + CHUNK_HEADING) and 0xFFFF else 0
        val sampleRate = if (hasFormat) bytes.intAt(format + FORMAT_SAMPLE_RATE) else 0
        Log.w(
            TAG,
            "Sound: codec $codec, $sampleRate Hz, scale ${bytes.intAt(audio + SCALE)}, " +
                "rate ${bytes.intAt(audio + RATE)}, length ${bytes.intAt(audio + LENGTH)}, " +
                "sample size ${bytes.intAt(audio + SAMPLE_SIZE)}, film ${filmSeconds.toInt()} s",
        )
        if (seconds(audio) < filmSeconds / 2) {
            val frame = FRAME_SAMPLES[codec] ?: 0
            val framesSeconds = if (sampleRate > 0) unsigned(audio + LENGTH) * frame / sampleRate else 0.0
            if (abs(framesSeconds - filmSeconds) < filmSeconds / 20) {
                // The length counts the chunks, and each holds one frame.
                bytes.putInt(audio + SCALE, frame)
                bytes.putInt(audio + RATE, sampleRate)
                bytes.putInt(audio + SAMPLE_SIZE, 0)
            } else {
                // Spreads the chunks the index counts over the film.
                for (field in intArrayOf(SCALE, RATE, LENGTH)) {
                    bytes.putInt(audio + field, bytes.intAt(video + field))
                }
                bytes.putInt(audio + SAMPLE_SIZE, 1)
            }
        } else if (bytes.intAt(audio + SAMPLE_SIZE) == 0 &&
            unsigned(audio + SCALE) / unsigned(audio + RATE) < SHORTEST_FRAME_SECONDS
        ) {
            bytes.putInt(audio + SAMPLE_SIZE, 1)
        }
    }

    private fun seconds(stream: Int): Double {
        val rate = unsigned(stream + RATE)
        return if (rate > 0) unsigned(stream + LENGTH) * unsigned(stream + SCALE) / rate else 0.0
    }

    private fun unsigned(at: Int): Double = (bytes.intAt(at).toLong() and 0xFFFFFFFFL).toDouble()

    private companion object {
        const val STRH = 0x68727473
        const val STRF = 0x66727473
        const val AUDS = 0x73647561
        const val VIDS = 0x73646976

        // Where the fields of a stream header are, from the start of its chunk.
        const val SIZE = 4
        const val TYPE = 8
        const val SCALE = 28
        const val RATE = 32
        const val LENGTH = 40
        const val SAMPLE_SIZE = 52
        const val HEADER_BYTES = 56

        const val CHUNK_HEADING = 8
        const val FORMAT_SAMPLE_RATE = 12
        const val FORMAT_BYTES = 16

        /** Samples in one frame of AC-3 and of MP3, by their format tags. */
        val FRAME_SAMPLES = mapOf(0x2000 to 1536, 0x55 to 1152)

        /** No codec's audio frame is this short, so it is a block of bytes. */
        const val SHORTEST_FRAME_SECONDS = 0.002
    }
}

private const val TAG = "AviRepairExtractor"

private fun ByteArray.intAt(at: Int): Int =
    (this[at].toInt() and 0xFF) or
        (this[at + 1].toInt() and 0xFF shl 8) or
        (this[at + 2].toInt() and 0xFF shl 16) or
        (this[at + 3].toInt() and 0xFF shl 24)

private fun ByteArray.putInt(at: Int, value: Int) {
    for (i in 0..3) this[at + i] = (value ushr (8 * i)).toByte()
}
