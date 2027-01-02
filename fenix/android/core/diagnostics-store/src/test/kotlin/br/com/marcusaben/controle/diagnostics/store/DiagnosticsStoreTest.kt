package br.com.marcusaben.controle.diagnostics.store

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.file.Files

/**
 * Testes unitários JVM Kotlin do Corte 4 (:core:diagnostics-store).
 */
class DiagnosticsStoreTest {

    private fun block(ts: Long, phase: String, body: String = "linha"): String =
        "=== $ts 01/01 10:00:00 v94 com.ubercab.driver [$phase] (1 nos, app, segura-v2) ===\n$body"

    @Test
    fun podaRetencaoCotaETetoEContabilizaDescartes() {
        val store = FileDiagnosticsStore(maxSnapshots = 5, retentionMs = 10_000L, maxBytes = 2_000)
        val now = 100_000L
        val blocks = listOf(
            block(80_000L, "oferta"), // fora da retencao
            block(91_000L, "oferta"),
            block(92_000L, "sem-fase"),
            block(93_000L, "sem-fase"),
            block(94_000L, "oferta"),
            block(95_000L, "oferta"),
            block(96_000L, "aceita"),
        )
        val res = store.pruneBlocksWithStats(blocks, now)
        assertEquals(5, res.kept.size)
        assertEquals(2, res.discardedCount)
        assertEquals(80_000L, res.discardedStartMs)
        assertEquals(92_000L, res.discardedEndMs)
        // Evicta fraco/sem-fase antes de oferta/aceita.
        assertTrue(res.kept.any { it.contains("91000") })
        assertTrue(res.kept.any { it.contains("96000") })
    }

    @Test
    fun expurgoLegadoELeituraEscritaPreservamApenasBlocosSeguros() {
        val store = FileDiagnosticsStore()
        val temp = Files.createTempFile("diag-test", ".log").toFile()
        try {
            val safe = block(1000L, "oferta")
            val legacy = "=== 900 01/01 09:00:00 v60 com.ubercab.driver [oferta] ===\nbruto"
            store.writeBlocks(temp, listOf(legacy, safe))
            assertEquals(1, store.purgeLegacy(temp, "segura-v2"))
            val reloaded = store.readBlocks(temp)
            assertEquals(1, reloaded.size)
            assertEquals(1000L, store.blockTimestampMs(reloaded[0]))
            val cob = store.formatCoverageSummary(reloaded, 3L)
            assertTrue(cob.contains("1/900 telas"))
            assertTrue(cob.contains("oferta 1"))
            assertTrue(cob.contains("repetidas colapsadas 3"))
        } finally {
            temp.delete()
        }
    }

    @Test
    fun cotaPorFaseMantemApenasMaisRecentes() {
        val store = FileDiagnosticsStore()
        val blocks = (1..5).map { block(it * 1000L, "ignorada") }
        val kept = store.pruneQuota(blocks, "[ignorada]", 2)
        assertEquals(2, kept.size)
        assertTrue(kept[0].contains("4000"))
        assertTrue(kept[1].contains("5000"))
    }
}
