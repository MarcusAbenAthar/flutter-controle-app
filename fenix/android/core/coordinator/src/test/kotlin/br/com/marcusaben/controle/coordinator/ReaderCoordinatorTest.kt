package br.com.marcusaben.controle.coordinator

import br.com.marcusaben.controle.accessibility.control.ControlPort
import br.com.marcusaben.controle.reader.domain.PortaoColetaV3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 10 (:core:coordinator — corte final V4).
 */
class ReaderCoordinatorTest {

    @Test
    fun fluxoOfertaParaAceiteEEncerradaMantemIdentidadeESanitizaPii() {
        val coord = ReaderCoordinator.createDefault()
        val offerEvent = ReaderEvent(
            pacote = "com.ubercab.driver",
            chaveJanela = "uber|1|Offer",
            mudancaJanela = true,
            sinalForteEvento = true,
            arvoreMinimaEvento = false,
            linhasBrutas = listOf(
                "Exclusivo",
                "Comfort",
                "R$ 36,18",
                "11 min (4,1 km)",
                "25 min (21,12 km)",
                "Rua das Flores, 123 - Centro, Campinas - SP",
                "Aceitar",
            ),
            agoraMs = 1_000_000L,
        )
        val rOffer = coord.processEvent(offerEvent) as CoordinatorOutcome.Processed
        assertEquals("oferta", rOffer.fase)
        assertEquals("exclusiva", rOffer.tipoOferta)
        assertEquals(2, rOffer.prioridadeFila)
        assertNotNull(rOffer.captureId)
        assertFalse(rOffer.linhasSanitizadas.any { it.contains("Rua das Flores") })
        assertTrue(rOffer.linhasSanitizadas.contains("Centro, Campinas - SP"))

        val aceitaEvent = offerEvent.copy(
            chaveJanela = "uber|2|Ride",
            linhasBrutas = listOf("Corrida aceita", "Encontro com Carlos Silva"),
            agoraMs = 1_005_000L,
        )
        val rAceita = coord.processEvent(aceitaEvent) as CoordinatorOutcome.Processed
        assertEquals("aceita", rAceita.fase)
        assertEquals(rOffer.captureId, rAceita.captureId)
        assertFalse(rAceita.linhasSanitizadas.any { it.contains("Carlos Silva") })

        val encerradaEvent = offerEvent.copy(
            chaveJanela = "uber|3|Summary",
            linhasBrutas = listOf("Voce ganhou", "R$ 36,18"),
            agoraMs = 1_100_000L,
        )
        val rFim = coord.processEvent(encerradaEvent) as CoordinatorOutcome.Processed
        assertEquals("encerrada", rFim.fase)
        assertEquals(rOffer.captureId, rFim.captureId)
    }

    @Test
    fun throttleDoCoordenadorRetornaThrottledSemChamarCaptura() {
        val coord = ReaderCoordinator.createDefault()
        val ev = ReaderEvent(
            pacote = "com.app99.driver",
            chaveJanela = "99|1|Main",
            mudancaJanela = false,
            sinalForteEvento = false,
            arvoreMinimaEvento = true,
            linhasBrutas = emptyList(),
            agoraMs = 2_000_000L,
        )
        assertTrue(coord.processEvent(ev) is CoordinatorOutcome.Processed)
        val th = coord.processEvent(ev.copy(agoraMs = 2_000_100L)) as CoordinatorOutcome.Throttled
        assertEquals(PortaoColetaV3.Acao.THROTTLE_COM_RETRY, th.acao)
    }

    @Test
    fun falhaEmPluginViraOutcomeFailedContido() {
        val failingControl = object : ControlPort {
            override fun evaluateGate(
                pacote: String,
                chaveJanela: String,
                mudancaJanela: Boolean,
                sinalForteEvento: Boolean,
                arvoreMinimaEvento: Boolean,
                agoraMs: Long,
            ): PortaoColetaV3.Decisao = throw IllegalStateException("falha-simulada")

            override fun markRetryScheduled(pacote: String) = Unit
            override fun recordCollected(pacote: String, chaveJanela: String, agoraMs: Long) = Unit
            override fun lastWindowKey(pacote: String): String? = null
            override fun trackedWindowCount(): Int = 0
        }
        val coord = ReaderCoordinator(accessControl = failingControl)
        val res = coord.processEvent(
            ReaderEvent("com.ubercab.driver", "w", false, false, false, emptyList(), 1_000L),
        ) as CoordinatorOutcome.Failed
        assertEquals("processEvent", res.etapa)
        assertTrue(res.detalhe.contains("IllegalStateException"))
    }
}
