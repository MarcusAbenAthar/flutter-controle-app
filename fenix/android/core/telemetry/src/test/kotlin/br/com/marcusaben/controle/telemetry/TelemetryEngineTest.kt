package br.com.marcusaben.controle.telemetry

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 3 (:core:telemetry).
 * Valida a porta fixa V4 [TelemetryPort].
 */
class TelemetryEngineTest {

    @Test
    fun throttleDeDescarteRespeitaJanelaDe5Segundos() {
        val t = DefaultTelemetryEngine()
        assertTrue(t.shouldRecordDiscard("arvore-vazia", "com.app99.driver", 10_000L))
        assertFalse(t.shouldRecordDiscard("arvore-vazia", "com.app99.driver", 14_999L))
        assertTrue(t.shouldRecordDiscard("arvore-vazia", "com.app99.driver", 15_000L))
        assertTrue(t.shouldRecordDiscard("sem-pacote", "com.app99.driver", 15_100L))
    }

    @Test
    fun taxonomiaEtiquetaDescartesEMotivosDeOferta() {
        val t = DefaultTelemetryEngine()
        val ent = t.taxonomyForDiscard("erro-ao-gravar")!!
        assertEquals("ENT", ent.classe)
        assertEquals("erro-interno", ent.codigo)
        assertFalse(ent.ocr)
        assertNull(t.taxonomyForDiscard("dedupe-intencional"))

        val cls = t.taxonomyForOfferReason("ocr-sem-discriminador-descartado")!!
        assertEquals("CLS", cls.classe)
        assertEquals("ocr-sem-discriminador", cls.codigo)
        assertTrue(cls.ocr)
        assertNotNull(t.taxonomyForOfferReason("captura-vazia-valor-pendente"))
    }

    @Test
    fun ofertaVistaDeduplicaPorAssinaturaESilencio() {
        val t = DefaultTelemetryEngine()
        val r1 = t.recordOfferSeen("com.ubercab.driver", "sig-a", "exclusiva", 1_000L, 10_000L)
        assertEquals(Long.MAX_VALUE, r1.gapAnteriorMs)
        assertTrue(r1.nova)
        assertEquals("sig-a", t.signatureSeen("com.ubercab.driver"))
        assertEquals("exclusiva", t.offerTypeSeen("com.ubercab.driver"))

        val r2 = t.recordOfferSeen("com.ubercab.driver", "sig-a", "exclusiva", 3_000L, 10_000L)
        assertEquals(2_000L, r2.gapAnteriorMs)
        assertFalse(r2.nova)

        val r3 = t.recordOfferSeen("com.ubercab.driver", "sig-a", "exclusiva", 12_000L, 10_000L)
        assertTrue(r3.nova)

        assertTrue(t.shouldLogOfferReason("com.ubercab.driver", "motivo-1"))
        assertFalse(t.shouldLogOfferReason("com.ubercab.driver", "motivo-1"))
        assertTrue(t.shouldLogOfferGate("com.ubercab.driver", "gate-1", "sig-a"))
        assertFalse(t.shouldLogOfferGate("com.ubercab.driver", "gate-1", "sig-a"))
    }

    @Test
    fun derivaLayoutEDeltaDeContadoresNuncaNegativo() {
        val t = DefaultTelemetryEngine()
        repeat(5) { t.recordDriftAttempt("com.app99.driver", false) }
        assertTrue(t.driftSummary().contains("deriva-layout-99(5)"))
        t.resetDrift()
        assertEquals("", t.driftSummary())

        val atuais = mapOf("ev" to 5L)
        val base = mapOf("ev" to 100L)
        assertTrue(t.hasCounterBaseInversion(atuais, base))
        val msg = t.formatCounterDelta(94, "V3", mapOf("ev" to "eventos"), atuais, base)
        assertTrue(msg.contains("eventos 0."))
        assertTrue(msg.contains("[base-recongelada-clamp-zero]"))
    }

    @Test
    fun formatErrorLimitaTamanho() {
        val t = DefaultTelemetryEngine()
        val longo = RuntimeException("x".repeat(500))
        assertEquals(200, t.formatError(longo).length)
    }
}
