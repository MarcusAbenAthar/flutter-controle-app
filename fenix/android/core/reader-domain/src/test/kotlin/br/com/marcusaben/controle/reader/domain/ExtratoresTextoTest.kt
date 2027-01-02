package br.com.marcusaben.controle.reader.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 1 (:core:reader-domain):
 * MetricasTexto, LocalizacaoTexto e SanitizadorTexto.
 */
class ExtratoresTextoTest {

    @Test
    fun kmDoCardETempoIgnoramVelocidadeEDuplicatas() {
        val linhas = listOf("2 min (648 m)", "13 min (6,6 km)", "13 min (6,6 km)", "60 km/h")
        assertEquals(6.6, MetricasTexto.kmDoCard(linhas), 0.001)
        assertEquals(15, MetricasTexto.tempoTotalDoCard(linhas))
        assertEquals(1, MetricasTexto.quantidadeLinhasComKm(linhas))
        assertEquals(2, MetricasTexto.quantidadeLinhasComTempo(linhas))
        assertEquals(6.6, MetricasTexto.maiorKm(linhas), 0.001)
        assertEquals(0.0, MetricasTexto.maiorKm(listOf("45 km/h")), 0.001)
    }

    @Test
    fun brlEAssinaturaCardIgnoramContagemRegressiva() {
        assertEquals("R$ 19,10", MetricasTexto.brl(19.10))
        val a1 = MetricasTexto.assinaturaCard("com.ubercab.driver", listOf("R$ 13,90", "0:12", "12 s"))
        val a2 = MetricasTexto.assinaturaCard("com.ubercab.driver", listOf("R$ 13,90", "0:05", "5 s"))
        val a3 = MetricasTexto.assinaturaCard("com.ubercab.driver", listOf("R$ 18,50", "0:05"))
        assertEquals(a1, a2)
        assertTrue(a1 != a3)
        val ab = MetricasTexto.assinaturaCard("com.app99.driver", listOf("Lista"), "0,100,1080x500")
        assertTrue(ab != MetricasTexto.assinaturaCard("com.app99.driver", listOf("Lista"), "0,200,1080x500"))
    }

    @Test
    fun extrairLocalTrechoRemoveRuaECepEPreservaBairroCidadeUf() {
        assertEquals(
            "Centro, Campinas - SP",
            LocalizacaoTexto.extrairLocalTrecho("Rua Duarte da Costa, 191 - Centro, Campinas - SP 13010-000"),
        )
        assertEquals(
            "Local: Jardim Nova Europa, Campinas",
            LocalizacaoTexto.extrairLocalTrecho("Rua X, 123 - Jardim Nova Europa, Campinas"),
        )
        assertEquals(
            "Local: Centro, Campinas",
            LocalizacaoTexto.extrairLocalTrecho("Centro, Campinas", contextoCorrida = true),
        )
        assertNull(LocalizacaoTexto.extrairLocalTrecho("Centro, Campinas", contextoCorrida = false))
        assertFalse(LocalizacaoTexto.localPlausivel("Hoje, mais tarde"))
        assertTrue(LocalizacaoTexto.localPlausivel("Jardim 31 de Marco"))
    }

    @Test
    fun papelLocalizacaoRespeitaParadaEmbarqueEDestinoEncerrado() {
        assertEquals("parada", LocalizacaoTexto.papelLocalizacao(listOf("Chegou na parada"), "andamento"))
        assertEquals("embarque", LocalizacaoTexto.papelLocalizacao(listOf("Encontro com Joao"), "aceita"))
        assertEquals("destino", LocalizacaoTexto.papelLocalizacao(listOf("Voce ganhou R$ 20,00"), "encerrada"))
        assertNull(LocalizacaoTexto.papelLocalizacao(listOf("Ultima viagem R$ 20,00"), "encerrada"))
    }

    @Test
    fun sanitizadorMascaraNomeEEnderecoEPreservaSinalCorrida() {
        val brutas = listOf(
            "Valor lido da tela",
            "Encontro com Carlos Silva • 2 min",
            "Rua das Flores, 123 - Centro, Campinas - SP",
            "R$ 37,08 • Rua das Flores, 123",
            "Maria Santos",
            ClassificadorFase.MARCADOR_OCR_CONFERIR,
        )
        val saida = SanitizadorTexto.linhasParaSaida(brutas, "oferta")
        assertTrue(saida.contains("Valor lido da tela"))
        assertTrue(saida.contains(ClassificadorFase.MARCADOR_OCR_CONFERIR))
        assertTrue(saida.contains("Encontro com [nome] • 2 min"))
        assertTrue(saida.contains("Centro, Campinas - SP"))
        assertTrue(saida.contains("R$ 37,08"))
        assertFalse(saida.any { it.contains("Carlos Silva") })
        assertFalse(saida.any { it.contains("Maria Santos") })
        assertFalse(saida.any { it.contains("Rua das Flores") })
    }
}
