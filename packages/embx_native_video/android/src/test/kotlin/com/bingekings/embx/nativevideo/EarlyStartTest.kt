package com.bingekings.embx.nativevideo

import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.ByteArrayDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.extractor.DefaultExtractorInput
import androidx.media3.extractor.DiscardingTrackOutput
import androidx.media3.extractor.Extractor
import androidx.media3.extractor.ExtractorOutput
import androidx.media3.extractor.PositionHolder
import androidx.media3.extractor.SeekMap
import androidx.media3.extractor.TrackOutput
import androidx.media3.extractor.text.SubtitleParser
import io.github.peerless2012.ass.media.AssHandler
import io.github.peerless2012.ass.media.type.AssRenderType
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.file.Files
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@OptIn(UnstableApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], manifest = Config.NONE)
class EarlyStartTest {
    private val uri = Uri.parse("https://example.com/v.mkv")
    private val mb = 1024 * 1024

    private fun element(id: Long, content: ByteArray): ByteArray {
        val idBytes = ByteBuffer.allocate(8).putLong(id).array().dropWhile { it == 0.toByte() }.toByteArray()
        val size = ByteBuffer.allocate(8).putLong(content.size.toLong() or (1L shl 56)).array()
        return idBytes + size + content
    }

    private fun number(id: Long, value: Long) = element(id, ByteBuffer.allocate(8).putLong(value).array())

    private fun text(id: Long, value: String) = element(id, value.toByteArray())

    /** A film with one video track, a picture of [pictureBytes] in front of it and its Cues at the end. */
    private class Film(val bytes: ByteArray, val pictureEnd: Long, val cluster: Long)

    private fun film(pictureBytes: Int, filmBytes: Int = 9 * mb): Film {
        val header = element(0x1A45DFA3, text(0x4282, "matroska"))
        val info = element(0x1549A966, number(0x2AD7B1, 1_000_000) + element(0x4489, ByteBuffer.allocate(8).putDouble(60_000.0).array()))
        val video = element(0xE0, number(0xB0, 1920) + number(0xBA, 1080))
        val tracks = element(0x1654AE6B, element(0xAE, number(0xD7, 1) + number(0x83, 1) + text(0x86, "V_VP8") + video))
        val picture = element(
            0x1941A469,
            element(0x61A7, text(0x466E, "cover.jpg") + text(0x4660, "image/jpeg") + element(0x465C, ByteArray(pictureBytes))),
        )
        fun seekHead(cues: Long) =
            element(0x114D9B74, element(0x4DBB, element(0x53AB, byteArrayOf(0x1C, 0x53, 0xBB.toByte(), 0x6B)) + number(0x53AC, cues)))
        val front = seekHead(0).size + info.size + tracks.size
        val block = byteArrayOf(0x81.toByte(), 0, 0, 0x80.toByte()) + ByteArray(filmBytes)
        val cluster = element(0x1F43B675, number(0xE7, 0) + element(0xA3, block))
        val clusterAt = front + picture.size
        val cues = element(
            0x1C53BB6B,
            element(0xBB, number(0xB3, 0) + element(0xB7, number(0xF7, 1) + number(0xF1, clusterAt.toLong()))),
        )
        val body = ByteArrayOutputStream()
        listOf(seekHead((clusterAt + cluster.size).toLong()), info, tracks, picture, cluster, cues).forEach(body::write)
        val segmentStart = header.size + 12L
        return Film(
            header + element(0x18538067, body.toByteArray()),
            pictureEnd = segmentStart + clusterAt,
            cluster = segmentStart + clusterAt,
        )
    }

    private fun index(film: Film) =
        CueIndex(uri, { ByteArrayDataSource(film.bytes) }, CueStore(Files.createTempDirectory("cues").toFile()))

    private class Output : ExtractorOutput {
        var samples = 0

        override fun track(id: Int, type: Int): TrackOutput = object : TrackOutput by DiscardingTrackOutput() {
            override fun sampleMetadata(timeUs: Long, flags: Int, size: Int, offset: Int, cryptoData: TrackOutput.CryptoData?) {
                samples++
            }
        }

        override fun endTracks() = Unit

        override fun seekMap(seekMap: SeekMap) = Unit
    }

    /** Reads [film] to its first sample as Media3's loader does, and returns every place it was sent to. */
    private fun readToFirstSample(film: Film, skipped: MutableList<AttachmentSkip>): List<Long> {
        val matroska = EmbxMatroskaExtractor(
            SubtitleParser.Factory.UNSUPPORTED, AssHandler(AssRenderType.CUES), AssDialogueQueue(),
        )
        val extractor = EarlyStartExtractor.wrap(matroska, skipped::add) { index(film) }
        val output = Output()
        extractor.init(output)
        val opened = ArrayList<Long>()
        val next = PositionHolder()
        while (output.samples == 0) {
            val source: DataSource = ByteArrayDataSource(film.bytes)
            val length = source.open(DataSpec.Builder().setUri(uri).setPosition(next.position).build())
            opened += next.position
            val input = DefaultExtractorInput(source, next.position, next.position + length)
            var result = Extractor.RESULT_CONTINUE
            while (result == Extractor.RESULT_CONTINUE && output.samples == 0) result = extractor.read(input, next)
            assertTrue(result != Extractor.RESULT_END_OF_INPUT)
        }
        extractor.release()
        return opened
    }

    @Test
    fun `a large picture in front of the film is left behind`() {
        val film = film(pictureBytes = 5 * mb)
        val skipped = ArrayList<AttachmentSkip>()
        assertEquals(listOf(0L, film.pictureEnd), readToFirstSample(film, skipped))
        assertEquals(listOf("image/jpeg" to 5 * mb), skipped.map { it.mimeType to it.size })
    }

    @Test
    fun `a small one is read through`() {
        val skipped = ArrayList<AttachmentSkip>()
        assertEquals(listOf(0L), readToFirstSample(film(pictureBytes = mb), skipped))
        assertTrue(skipped.isEmpty())
    }

    private fun CueIndex.waitForCues(): Map<Int, List<Cue>>? {
        val deadline = System.nanoTime() + 5_000_000_000
        while (cuesByTrack == null && System.nanoTime() < deadline) Thread.sleep(5)
        return cuesByTrack
    }

    @Test
    fun `a held start finds the seek points by itself`() {
        val film = film(pictureBytes = mb)
        val index = index(film)
        index.prefetch()
        assertEquals(film.cluster, index.waitForCues()!!.getValue(1).single().clusterPosition)
    }

    @Test
    fun `a file that isn't Matroska is left alone`() {
        val index = CueIndex(uri, { ByteArrayDataSource(ByteArray(mb)) }, CueStore(Files.createTempDirectory("cues").toFile()))
        index.prefetch()
        Thread.sleep(200)
        assertNull(index.cuesByTrack)
        assertEquals(false, index.isStarted)
    }

    @Test
    fun `seek points come from the store the second time`() {
        val film = film(pictureBytes = mb)
        val store = CueStore(Files.createTempDirectory("cues").toFile())
        CueIndex(uri, { ByteArrayDataSource(film.bytes) }, store).run {
            prefetch()
            waitForCues()
        }
        var opens = 0
        val again = CueIndex(uri, { opens++; ByteArrayDataSource(film.bytes) }, store)
        // The kept copy is written just after the points are handed out.
        Thread.sleep(200)
        again.prefetch()
        assertEquals(1, again.waitForCues()!!.getValue(1).size)
        assertEquals(1, opens)
    }
}
