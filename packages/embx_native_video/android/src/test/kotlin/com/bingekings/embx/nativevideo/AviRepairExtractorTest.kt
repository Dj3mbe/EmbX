package com.bingekings.embx.nativevideo

import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.DataReader
import androidx.media3.common.util.UnstableApi
import androidx.media3.extractor.DefaultExtractorInput
import androidx.media3.extractor.DiscardingTrackOutput
import androidx.media3.extractor.Extractor
import androidx.media3.extractor.ExtractorOutput
import androidx.media3.extractor.ExtractorsFactory
import androidx.media3.extractor.PositionHolder
import androidx.media3.extractor.SeekMap
import androidx.media3.extractor.TrackOutput
import androidx.media3.extractor.avi.AviExtractor
import androidx.media3.extractor.mp3.Mp3Extractor
import androidx.media3.extractor.text.SubtitleParser
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@OptIn(UnstableApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], manifest = Config.NONE)
class AviRepairExtractorTest {
    private fun ints(vararg values: Int): ByteArray =
        ByteBuffer.allocate(values.size * 4).order(ByteOrder.LITTLE_ENDIAN)
            .apply { values.forEach(::putInt) }.array()

    private fun chunk(id: String, content: ByteArray) = id.toByteArray() + ints(content.size) + content

    private fun list(type: String, content: ByteArray) = chunk("LIST", type.toByteArray() + content)

    /** A ten second film with its sound in 100 chunks, and no picture data. */
    private fun avi(scale: Int, rate: Int, length: Int, sampleSize: Int, indexFlags: Int): ByteArray {
        val mainHeader = chunk("avih", ints(100_000, 0, 0, 0x10, 100, 0, 1, 0, 0, 0, 0, 0, 0, 0))
        val streamHeader = chunk("strh", "auds".toByteArray() + ints(0, 0, 0, 0, scale, rate, 0, length, 0, 0, sampleSize, 0, 0))
        val format = chunk("strf", ints(0x2000 or (2 shl 16), 15_360, 1000, 1, 0))
        val videoHeader = chunk("strh", "vids".toByteArray() + ints(0, 0, 0, 0, 1, 24, 0, 240, 0, 0, 0, 0, 0))
        val videoFormat = chunk("strf", ints(40, 640, 480, 1, 0x44495658, 0, 0, 0, 0, 0))
        val header = list(
            "hdrl",
            mainHeader + list("strl", streamHeader + format) + list("strl", videoHeader + videoFormat),
        )
        val sound = chunk("00wb", ByteArray(100))
        var samples = ByteArray(0)
        var index = ByteArray(0)
        repeat(100) {
            index += "00wb".toByteArray() + ints(indexFlags, 4 + samples.size, 100)
            samples += sound
        }
        return chunk("RIFF", "AVI ".toByteArray() + header + list("movi", samples) + chunk("idx1", index))
    }

    private class Times : ExtractorOutput {
        val us = ArrayList<Long>()
        override fun track(id: Int, type: Int): TrackOutput = object : TrackOutput by DiscardingTrackOutput() {
            override fun sampleMetadata(
                timeUs: Long, flags: Int, size: Int, offset: Int, cryptoData: TrackOutput.CryptoData?,
            ) {
                us += timeUs
            }
        }
        override fun endTracks() = Unit
        override fun seekMap(seekMap: SeekMap) = Unit
    }

    private fun input(bytes: ByteArray, from: Long): DefaultExtractorInput {
        var at = from.toInt()
        val reader = DataReader { buffer, offset, length ->
            if (at >= bytes.size) return@DataReader C.RESULT_END_OF_INPUT
            val count = minOf(length, bytes.size - at)
            bytes.copyInto(buffer, offset, at, at + count)
            at += count
            count
        }
        return DefaultExtractorInput(reader, from, bytes.size.toLong())
    }

    private fun audioTimes(bytes: ByteArray): List<Long> {
        val times = Times()
        val extractor = AviRepairExtractor(AviExtractor(0, SubtitleParser.Factory.UNSUPPORTED))
        extractor.init(times)
        var input = input(bytes, 0)
        val seek = PositionHolder()
        while (true) {
            when (extractor.read(input, seek)) {
                Extractor.RESULT_END_OF_INPUT -> break
                Extractor.RESULT_SEEK -> input = input(bytes, seek.position)
            }
        }
        return times.us
    }

    private fun assertInTime(bytes: ByteArray) =
        assertEquals(List(100) { it * 100_000L }, audioTimes(bytes))

    @Test
    fun soundWithoutKeyFrameMarksKeepsItsTimes() =
        assertInTime(avi(scale = 1, rate = 1000, length = 10_000, sampleSize = 1, indexFlags = 0))

    @Test
    fun soundCountedInBytesWithoutSampleSizeKeepsItsTimes() {
        assertInTime(avi(scale = 1, rate = 1000, length = 10_000, sampleSize = 0, indexFlags = 0x10))
        assertInTime(avi(scale = 1, rate = 1000, length = 10_000, sampleSize = 0, indexFlags = 0))
    }

    @Test
    fun soundCountedInChunksIsLeftAlone() =
        assertInTime(avi(scale = 1, rate = 10, length = 100, sampleSize = 0, indexFlags = 0x10))

    // A sample rate of 15,360 makes one AC-3 frame a tenth of a second.
    @Test
    fun soundWithTheWrongTimeForAChunkKeepsItsTimes() {
        assertInTime(avi(scale = 7, rate = 24_000, length = 100, sampleSize = 0, indexFlags = 0x10))
        assertInTime(avi(scale = 7, rate = 24_000, length = 100, sampleSize = 7, indexFlags = 0))
    }

    @Test
    fun soundWithTheWrongLengthIsSpreadOverTheFilm() =
        assertInTime(avi(scale = 7, rate = 24_000, length = 60, sampleSize = 7, indexFlags = 0))

    @Test
    fun aviIsAskedFirst() {
        val factory = ExtractorsFactory {
            arrayOf(Mp3Extractor(), AviExtractor(0, SubtitleParser.Factory.UNSUPPORTED))
        }.withAviSupport()
        val extractors = factory.createExtractors()
        assertEquals(2, extractors.size)
        assertTrue(extractors[0] is AviRepairExtractor)
        assertTrue(extractors[1] is Mp3Extractor)
    }
}
