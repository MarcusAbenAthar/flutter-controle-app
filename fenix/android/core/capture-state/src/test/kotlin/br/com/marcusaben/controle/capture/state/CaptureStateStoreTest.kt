package br.com.marcusaben.controle.capture.state

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 2 (:core:capture-state).
 * Valida a porta fixa V4 [CaptureStatePort] com relógio determinístico.
 */
class CaptureStateStoreTest {

    private var now = 1_000_000L
    private var seq = 0

    private fun newStore(): DefaultCaptureStateStore =
        DefaultCaptureStateStore(
            clock = CaptureClock { now },
            idGenerator = { "cap%029d".format(++seq) },
        )

    @Test
    fun abreReusaEMudaIdentidadeAposAceite() {
        val store = newStore()
        val c1 = store.open("com.ubercab.driver", "sig-1", now, "exclusiva", false, 10_000L)
        assertNotEquals(c1.id, c1.appearanceId)
        val c2 = store.open("com.ubercab.driver", "sig-1", now + 2_000L, "exclusiva", false, 10_000L)
        assertEquals(c1.id, c2.id)

        store.onStrongPhase("com.ubercab.driver", "aceita", now + 3_000L, c1.id)
        val c3 = store.open("com.ubercab.driver", "sig-1", now + 4_000L, "exclusiva", false, 10_000L)
        assertNotEquals(c1.id, c3.id)
    }

    @Test
    fun radarEListaNuncaViramAceiteECunhamIntencaoDeclarada() {
        val store = newStore()
        val radar = store.open("com.ubercab.driver", "radar-1", now, "radar", false, 10_000L)
        val resolvido = store.resolveCycleIdentity("com.ubercab.driver", "aceita", now + 2_000L, 0.0)
        assertNotEquals(radar.id, resolvido)
        val intencao = store.byId(resolvido)!!
        assertEquals("intencao-aceite", intencao.origemIdentidade)
        assertEquals(now + 2_000L, intencao.aceiteMs)
    }

    @Test
    fun encerradaSemProvaCunhaIdentidadeDeclaradaERejeitaRepeticaoVelha() {
        val store = newStore()
        val card = store.open("com.app99.driver", "sig-99", now, "exclusiva", false, 10_000L)
        val semCardId = store.resolveCycleIdentity("com.app99.driver", "encerrada", now + 5_000L, 0.0)
        assertNotEquals(card.id, semCardId)
        val semCard = store.byId(semCardId)!!
        assertEquals("encerrada-sem-card", semCard.origemIdentidade)

        val fechadas = store.onStrongPhase("com.app99.driver", "encerrada", now + 5_000L, semCardId)
        assertEquals(1, fechadas.size)
        assertEquals("ciclo-encerrado", fechadas[0].motivoFechamento)

        assertEquals(semCardId, store.resolveCycleIdentity("com.app99.driver", "encerrada", now + 60_000L, 20.0))
        assertNull(store.resolveCycleIdentity("com.app99.driver", "encerrada", now + 200_000L, 20.0))
    }

    @Test
    fun gracaPosAceiteSobreviveAValidadeENaoExcedeLimite() {
        val store = newStore()
        val c = store.open("com.ubercab.driver", "sig-2", now, "exclusiva", false, 10_000L)
        store.onStrongPhase("com.ubercab.driver", "aceita", now + 25_000L, c.id)

        // 35s após card, mas apenas 10s após aceite -> ainda dentro da graça de 15s.
        now += 35_000L
        assertNull(store.discardReason(c.id, "com.ubercab.driver"))

        // 41s após card e 16s após aceite -> expira.
        now += 6_000L
        assertEquals("ocr-captura-expirada", store.discardReason(c.id, "com.ubercab.driver"))
    }

    @Test
    fun snapshotAprovadoExigeCapturaVivaExclusivaEAceita() {
        val store = newStore()
        val c = store.open("com.ubercab.driver", "sig-3", now, "exclusiva", false, 10_000L)
        assertFalse(store.isSnapshotApproved(c.id, "com.ubercab.driver", now + 1_000L, 600_000L))
        store.onStrongPhase("com.ubercab.driver", "aceita", now + 1_000L, c.id)
        assertTrue(store.isSnapshotApproved(c.id, "com.ubercab.driver", now + 2_000L, 600_000L))
        assertFalse(store.isSnapshotApproved("orfao-id", "com.ubercab.driver", now + 2_000L, 600_000L))
    }

    @Test
    fun descarteRespeitaPacoteEConsumidaEFormataResumoSemPii() {
        val store = newStore()
        val c = store.open("com.ubercab.driver", "sig-4", now, "exclusiva", false, 10_000L)
        assertEquals("ocr-sem-capture-id", store.discardReason("", "com.ubercab.driver"))
        assertEquals("ocr-captura-desconhecida", store.discardReason("inexistente", "com.ubercab.driver"))
        assertEquals("ocr-captura-outro-pacote", store.discardReason(c.id, "com.app99.driver"))
        c.consumidaOcr = true
        assertEquals("ocr-ja-consumido", store.discardReason(c.id, "com.ubercab.driver"))

        val linha = store.formatSummaryLine(c, "Uber")
        assertTrue(linha.contains("pkg=Uber"))
        assertTrue(linha.contains("tipo=exclusiva"))
    }
}
