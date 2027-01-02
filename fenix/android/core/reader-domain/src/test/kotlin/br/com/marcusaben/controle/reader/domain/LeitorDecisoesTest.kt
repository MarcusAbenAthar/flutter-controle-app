package br.com.marcusaben.controle.reader.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin das decisões puras do leitor (:core:reader-domain).
 * Paridade com android/app/src/test/.../LeitorDecisoesTest.java (exceto métodos ainda
 * acoplados em CorridaAccessibilityService).
 */
class LeitorDecisoesTest {

    private val janela = 10L * 60 * 1000

    @Test
    fun uberComplementaOcrQuandoFaltaCampoEssencial() {
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(true, true, true, false, true, true))
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(true, true, false, true, true, true))
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(true, true, true, true, false, true))
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(true, true, true, true, true, false))
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(true, true, true, true, true, true))
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(true, false, false, false, false, false))
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(false, true, false, false, false, false))
    }

    @Test
    fun projecaoSemCapturaNuncaAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(false, true, true, "", 1000, 2000, janela))
    }

    @Test
    fun projecaoSubstituidaOuEncerradaNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, false, "captura-substituida", 1000, 2000, janela))
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, false, "ciclo-encerrado", 1000, 2000, janela))
        assertFalse(LeitorDecisoes.projecaoAprovada(true, false, true, "", 1000, 2000, janela))
    }

    @Test
    fun projecaoConsumidaOcrDentroDaJanelaAprova() {
        assertTrue(
            LeitorDecisoes.projecaoAprovada(
                true, true, false, "consumida-ocr", 1000, 1000 + janela, janela, 2000, true,
            ),
        )
        assertTrue(
            LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 1000, 2000, janela, 2000, true,
            ),
        )
    }

    @Test
    fun projecaoForaDaJanelaNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, true, "", 1000, 1000 + janela + 1, janela))
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, true, "", 100_000, 1000, janela))
    }

    @Test
    fun projecaoAbertaSemAceiteNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, true, "", 1000, 2000, janela, 0, true))
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, true, "", 1000, 2000, janela, 2000, false))
        assertFalse(LeitorDecisoes.projecaoAprovada(true, true, true, "", 1000, 2000, janela, 500, true))
    }

    @Test
    fun decisaoDartExigeIdentidadeEAceite() {
        assertFalse(LeitorDecisoes.decisaoDartAprovada("cap-1", "ciclo-1", 0))
        assertFalse(LeitorDecisoes.decisaoDartAprovada("cap-1", "cap-1", 2000))
        assertFalse(LeitorDecisoes.decisaoDartAprovada("", "ciclo-1", 2000))
        assertTrue(LeitorDecisoes.decisaoDartAprovada("cap-1", "ciclo-1", 2000))
    }

    @Test
    fun cycleIdIgualCaptureIdNaoEReal() {
        assertFalse(LeitorDecisoes.cycleIdReal("abc", "abc"))
        assertFalse(LeitorDecisoes.cycleIdReal("", "abc"))
        assertFalse(LeitorDecisoes.cycleIdReal(null, "abc"))
        assertFalse(LeitorDecisoes.cycleIdReal("ciclo-1", ""))
        assertTrue(LeitorDecisoes.cycleIdReal("ciclo-1", "abc"))
    }

    private fun alternativa(
        fase: String?,
        nos: Long,
        textos: Long,
        area: Long,
        uber: Boolean,
        janelaApp: Boolean,
        ativa: Boolean,
        mesmo: Boolean,
        valor: Double,
        anterior: String?,
        nova: Boolean,
        semCardAte: Long,
        agora: Long,
        ultima: Long,
    ): Boolean = LeitorDecisoes.alternativaEstruturalAprovada(
        fase, nos, textos, area, uber, janelaApp, ativa, mesmo, valor, anterior, nova, semCardAte, agora, ultima,
    )

    @Test
    fun alternativaEstruturalConjuncaoCompleta() {
        assertTrue(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("oferta", 10, 0, 60, false, true, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 5, 60, false, true, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 20, false, true, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, true, true, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, false, true, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, false, true, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, false, 0.0, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 18.50, "espera", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 0.0, "aceita", true, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 0.0, "espera", false, 0, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 0.0, "espera", true, 200_000, 100_000, 0))
        assertFalse(alternativa("sem-fase", 10, 0, 60, false, true, true, true, 0.0, "espera", true, 0, 100_000, 90_000))
    }

    @Test
    fun ocrAlternativaExigeDiscriminadorForte() {
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(listOf("Valor lido da tela", "R$ 18,50"), 18.50))
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(listOf("R$ 18,50", "Aceitar"), 18.50))
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(listOf("R$ 18,50", "5 min (2,5 km)", "Aceitar"), 18.50))
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(listOf("R$ 18,50", "R$ 2,20 por km", "5 min (2,5 km)"), 18.50))
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(listOf("R$ 18,50", "5 min", "2,5 km", "Escolher"), 18.50))
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(listOf("Exclusivo", "R$ 18,50", "5 min (2,5 km)"), 18.50))
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(listOf("Escolher", "5 min (2,5 km)"), 0.0))
    }

    @Test
    fun aceitarNaoProvaExclusiva() {
        assertEquals(
            "desconhecida",
            ClassificadorFase.tipoOferta(listOf("R$ 18,50", "5 min (2,5 km)", "Aceitar", "Recusar")),
        )
    }

    @Test
    fun card99SemBotaoNaoProvaExclusiva() {
        assertEquals(
            "desconhecida",
            ClassificadorFase.tipoOferta(listOf("R$ 18,50", "R$ 2,20 por km", "5 min (2,5 km)")),
        )
    }

    @Test
    fun seloExclusivoComValorETempoKmProva() {
        assertEquals(
            "exclusiva",
            ClassificadorFase.tipoOferta(listOf("Exclusivo", "R$ 18,50", "5 min (2,5 km)")),
        )
        assertEquals(
            "desconhecida",
            ClassificadorFase.tipoOferta(listOf("Exclusivo")),
        )
        assertEquals(
            "lista",
            ClassificadorFase.tipoOferta(listOf("Exclusivo", "R$ 18,50", "5 min (2,5 km)", "Escolher")),
        )
    }

    @Test
    fun depuradorBarraNumeroIsolado() {
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("191").contains("191"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("12345678").contains("12345678"))
    }

    @Test
    fun depuradorBarraTelefoneECep() {
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("(19) 98765-4321").contains("98765"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("98765-4321").contains("98765"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("13184-000").contains("13184"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("Entrega 98765-4321").contains("98765"))
    }

    @Test
    fun depuradorBarraFragmentoEndereco() {
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("191 - Centro").contains("191"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("Apto 42").contains("42"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("Entrega 191").contains("191"))
        assertFalse(DepuradorTecnico.textoTecnicoDepurador("Rua Duarte da Costa, 191").contains("Duarte"))
    }

    @Test
    fun depuradorMantemTecnicoFechado() {
        assertEquals("R$ 18,50", DepuradorTecnico.textoTecnicoDepurador("R$ 18,50"))
        assertEquals("5 min (2,5 km)", DepuradorTecnico.textoTecnicoDepurador("5 min (2,5 km)"))
        assertEquals("Aceitar", DepuradorTecnico.textoTecnicoDepurador("Aceitar"))
        assertEquals("Exclusivo", DepuradorTecnico.textoTecnicoDepurador("Exclusivo"))
        assertTrue(DepuradorTecnico.restoTecnicoDepurador("r$ 2,20 por km"))
        assertFalse(DepuradorTecnico.restoTecnicoDepurador("191"))
        assertFalse(DepuradorTecnico.restoTecnicoDepurador("98765-4321"))
    }

    @Test
    fun aceitarComfortEhBotaoEExcluirDinheiro() {
        assertTrue(DetectorOferta.ehBotaoAceitar(DetectorOferta.norm("Aceitar Comfort")))
        assertTrue(ClassificadorFase.temAceitar(listOf("Aceitar Comfort")))
        assertEquals(
            "oferta",
            ClassificadorFase.faseDaTela(listOf("Comfort", "R$ 36,18", "24 min (21,12 km)", "Aceitar Comfort")),
        )
        assertFalse(DetectorOferta.ehBotaoAceitar(DetectorOferta.norm("Aceitar dinheiro")))
        assertFalse(ClassificadorFase.temAceitar(listOf("Aceitar dinheiro")))
        assertTrue(DetectorOferta.temBotaoOferta(listOf("Aceitar Comfort")))
        assertFalse(DetectorOferta.temBotaoOferta(listOf("Aceitar dinheiro")))
    }

    @Test
    fun farejoNaoRetornaCicloHavendoCard() {
        assertEquals(
            DetectorOferta.Farejo.OFERTA_PROVAVEL,
            DetectorOferta.farejar(listOf("Chegue antes de 12:05", "R$ 36,18", "24 min (21,12 km)", "Aceitar")),
        )
        assertEquals(
            DetectorOferta.Farejo.OFERTA_PROVAVEL,
            DetectorOferta.farejar(listOf("Ultima viagem", "R$ 13,90", "13 min (6,6 km)")),
        )
        assertEquals(
            DetectorOferta.Farejo.CICLO_FORTE,
            DetectorOferta.farejar(listOf("Corrida aceita", "A caminho do passageiro")),
        )
    }

    @Test
    fun ocrValorPlausivelComKmTempoViraConferir() {
        assertTrue(LeitorDecisoes.ocrCandidatoConferir(36.18, true, true))
        assertTrue(LeitorDecisoes.ocrCandidatoConferir(13.90, true, false))
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(36.18, false, false))
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(370.51, false, false))
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(900.0, true, true))
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(0.0, true, true))
    }

    @Test
    fun sufixoTaxaELinhaExcluida() {
        assertTrue(LeitorDecisoes.ehSufixoTaxa("/km aprox"))
        assertTrue(LeitorDecisoes.ehSufixoTaxa(" / km"))
        assertTrue(LeitorDecisoes.ehSufixoTaxa("por km"))
        assertTrue(LeitorDecisoes.ehSufixoTaxa("/min"))
        assertFalse(LeitorDecisoes.ehSufixoTaxa(""))
        assertFalse(LeitorDecisoes.ehSufixoTaxa(" hoje"))
        assertTrue(LeitorDecisoes.linhaValorExcluida("taxa de espera inclusa"))
        assertTrue(LeitorDecisoes.linhaValorExcluida("ganhos do dia"))
        assertFalse(LeitorDecisoes.linhaValorExcluida("r$ 13,90"))
    }

    @Test
    fun velocidadeKmPorHoraNaoProvaDistanciaDeCard() {
        val linhas = listOf("UberX", "R$ 18,50", "4 min", "30 km/h")
        assertFalse(ClassificadorFase.temMinKm(linhas))
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(linhas, 18.50))
        assertEquals(DetectorOferta.Farejo.SEM_FAREJO, DetectorOferta.farejar(listOf("UberX", "30 km/h")))
    }

    @Test
    fun sinaisPositivosDeCardAcordamLeituraPesada() {
        assertEquals(
            DetectorOferta.Farejo.OFERTA_PROVAVEL,
            DetectorOferta.farejar(listOf("UberX", "R$ 18,50", "4 min", "6,0 km")),
        )
        assertTrue(DetectorOferta.temBotaoOferta(listOf("Aceitar Comfort")))
        assertFalse(DetectorOferta.temBotaoOferta(listOf("Aceitar dinheiro")))
    }

    @Test
    fun capturaIdenticaNaoEReutilizadaDepoisDeTransicaoForte() {
        assertTrue(LeitorDecisoes.capturaPodeSerReutilizada(true, true, true, 2000, 10_000, 0, 0, 0))
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(true, true, true, 2000, 10_000, 1100, 0, 0))
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(true, true, true, 2000, 10_000, 0, 1200, 0))
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(true, true, true, 2000, 10_000, 0, 0, 1300))
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(true, true, true, 10_000, 10_000, 0, 0, 0))
    }
}
