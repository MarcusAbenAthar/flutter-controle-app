package br.com.marcusaben.controle.reader.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.max

/**
 * Testes unitários JVM Kotlin do Motor V3 (:core:reader-domain) — zero Android.
 */
class MotorV3Test {

    @Test
    fun missaoNuncaViraValorMesmoComVoceGanhou() {
        assertTrue(
            RegrasV3.ehTelaMissaoOuPromocao(
                listOf("Parabens! Voce ganhou R$ 28,00", "Missao concluida", "7/7 viagens"),
            ),
        )
        assertEquals(
            0.0,
            RegrasV3.maiorValorPrincipal(listOf("Parabens! Voce ganhou R$ 28,00", "Missao 7/7 viagens")),
            0.001,
        )
        assertEquals(
            "ignorada",
            ClassificadorFase.faseDaTela(listOf("Parabens! Voce ganhou R$ 28,00", "Missao concluida", "7/7 viagens")),
        )
    }

    @Test
    fun cardUberDinamicoEEsperaNaoMorremEMantemValorPrincipal() {
        assertFalse(
            RegrasV3.ehTelaMissaoOuPromocao(
                listOf(
                    "Exclusivo", "UberX", "R$ 13,90", "R$ 1,91/km",
                    "R$ 1,02 por espera", "Preco dinamico 1,7x",
                    "2 min (648 m)", "13 min (6,6 km)", "Aceitar",
                ),
            ),
        )
        assertEquals(
            13.90,
            RegrasV3.maiorValorPrincipal(
                listOf("Exclusivo", "R$ 13,90 • Dinamico 1,7x", "R$ 1,91/km", "R$ 1,02 por espera", "Aceitar"),
            ),
            0.001,
        )
        assertEquals(
            "oferta",
            ClassificadorFase.faseDaTela(
                listOf(
                    "Exclusivo", "Comfort", "R$ 8.63", "Est. de R$2,78/km",
                    "Preco dinamico 1,5x", "3 min (0,7 km)", "6 min (2,4 km)", "Aceitar",
                ),
            ),
        )
    }

    @Test
    fun olhoUberE99ReconhecemOsDoisSemContaminacao() {
        val uberExclusiva = OlhosV3.avaliar(
            "com.ubercab.driver",
            listOf("Exclusivo", "Comfort", "R$36,18", "11 min (4.1 km)", "25 min (21.12 km)", "Aceitar"),
            true,
            true,
            36.18,
            false,
        )
        assertEquals(OlhosV3.App.UBER, uberExclusiva.app)
        assertEquals("oferta", uberExclusiva.fase)
        assertEquals("exclusiva", uberExclusiva.tipoOferta)
        assertFalse(uberExclusiva.precisaOcr)

        val n99SemBotao = OlhosV3.avaliar(
            "com.app99.driver",
            listOf("99Pop", "R$54,89", "R$2,20 por km", "5Min (2,5km)", "35Min (22,0km)"),
            true,
            true,
            54.89,
            false,
        )
        assertEquals(OlhosV3.App.NOVENTA_E_NOVE, n99SemBotao.app)
        assertEquals("oferta", n99SemBotao.fase)
        assertEquals("99-exclusiva-sem-botao-v1", n99SemBotao.motivo)

        val n99BaseParada = OlhosV3.avaliar(
            "com.app99.driver",
            listOf(
                "99Pop", "R$19,10", "Dinamico 1,5x", "R$1,80 por km",
                "Tarifa base dinamica R$ 3,46 inclusa", "Taxa de parada R$ 0,70 inclusa",
                "9Min (2,7km)", "19Min (7,9km)",
            ),
            true,
            true,
            RegrasV3.maiorValorPrincipal(
                listOf("R$19,10", "R$1,80 por km", "Tarifa base dinamica R$ 3,46 inclusa", "Taxa de parada R$ 0,70 inclusa"),
            ),
            false,
        )
        assertEquals("oferta", n99BaseParada.fase)
        assertEquals(
            19.10,
            RegrasV3.maiorValorPrincipal(
                listOf("R$19,10", "R$1,80 por km", "Tarifa base dinamica R$ 3,46 inclusa", "Taxa de parada R$ 0,70 inclusa"),
            ),
            0.001,
        )

        val radar = OlhosV3.avaliar("com.ubercab.driver", listOf("Radar de viagens", "Selecionar"), false, false, 0.0, false)
        assertEquals("radar", radar.tipoOferta)
        assertTrue(radar.precisaOcr)

        val lista99 = OlhosV3.avaliar("com.app99.driver", listOf("Opcoes de corridas", "Escolher"), false, false, 0.0, false)
        assertEquals("lista", lista99.tipoOferta)
        assertTrue(lista99.precisaOcr)
    }

    @Test
    fun portaoAntiThrottleGaranteRetryParaArvoreVazia() {
        val d1 = PortaoColetaV3.avaliar(false, false, true, 120, 1, 0)
        assertEquals(PortaoColetaV3.Acao.THROTTLE_COM_RETRY, d1.acao)
        assertEquals("arvore-vazia-retry-agendado", d1.motivo)
        assertEquals(PortaoColetaV3.RETRY_ARVORE_VAZIA_MS, d1.delayMs)

        val d2 = PortaoColetaV3.avaliar(false, true, false, 50, 5, 1)
        assertEquals(PortaoColetaV3.Acao.COLETAR_DIRETO, d2.acao)
        assertEquals("furo-sinal-forte", d2.motivo)

        val d3 = PortaoColetaV3.avaliar(false, false, true, 120, 4, 1)
        assertEquals(PortaoColetaV3.Acao.THROTTLE_IGNORAR, d3.acao)
    }

    @Test
    fun contadoresNuncaFicamNegativos() {
        assertEquals(0L, ContadoresVersaoV3.deltaSeguro(10, 1050))
        val rotulos = linkedMapOf("ev" to "eventos")
        val atuais = mapOf("ev" to 10L)
        val base = mapOf("ev" to 1050L)
        assertTrue(ContadoresVersaoV3.houveInversaoDeBase(atuais, base))
        val txt = ContadoresVersaoV3.formatarDelta(94, "V3", rotulos, atuais, base)
        assertTrue(txt.contains("eventos 0."))
        assertTrue(txt.contains("motor V3"))
        assertTrue(txt.contains("[base-recongelada-clamp-zero]"))
        assertFalse(txt.contains("-1040"))
    }

    @Test
    fun cofreFotosRespeitaQuatroSlotsETetoFechado() {
        assertEquals(4, PoliticaCofreFotosV3.MAX_FOTOS)
        assertEquals(720, PoliticaCofreFotosV3.MAX_LADO_PX)
        assertEquals(55, PoliticaCofreFotosV3.JPEG_QUALIDADE)
        assertEquals(60 * 1024, PoliticaCofreFotosV3.MAX_BYTES_FOTO)
        assertEquals(240 * 1024, PoliticaCofreFotosV3.MAX_BYTES_TOTAL)
        assertEquals("oferta_uber", PoliticaCofreFotosV3.escolherSlot("com.ubercab.driver", "oferta"))
        assertEquals("oferta_99", PoliticaCofreFotosV3.escolherSlot("com.app99.driver", "oferta"))
        assertEquals("descarte_missao", PoliticaCofreFotosV3.escolherSlot("com.ubercab.driver", "descarte"))
        assertEquals("oferta_99", PoliticaCofreFotosV3.slotDaDescricao("99-exclusiva [slot=oferta_99]"))
        assertEquals("", PoliticaCofreFotosV3.slotDaDescricao("99-exclusiva [slot=slot-invalido]"))
        assertEquals("", PoliticaCofreFotosV3.slotDaDescricao("99-exclusiva sem metadata"))
        val dim = PoliticaCofreFotosV3.calcularDimensoes(1080, 2400)
        assertTrue(max(dim[0], dim[1]) <= 720)
        assertTrue(PoliticaCofreFotosV3.tamanhoPermitido(50_000, 200_000))
        assertFalse(PoliticaCofreFotosV3.tamanhoPermitido(70_000, 200_000))
        assertFalse(PoliticaCofreFotosV3.tamanhoPermitido(50_000, 250_000))
    }

    @Test
    fun canceladaEhFasePropriaENuncaAceite() {
        assertEquals("cancelada", ClassificadorFase.faseDaTela(listOf("Reserva cancelada")))
        assertEquals("cancelada", ClassificadorFase.faseDaTela(listOf("Corrida cancelada")))
        assertEquals(
            "encerrada",
            ClassificadorFase.faseDaTela(listOf("Corrida cancelada", "Taxa de cancelamento R$ 5,00")),
        )
        val olho = OlhosV3.avaliar("com.ubercab.driver", listOf("Agendamento cancelado"), false, false, 0.0, false)
        assertEquals("cancelada", olho.fase)
        val aceita = OlhosV3.avaliar("com.app99.driver", listOf("Corrida aceita", "A caminho do passageiro"), false, false, 0.0, false)
        assertEquals("aceita", aceita.fase)
        val encerrada = OlhosV3.avaliar("com.ubercab.driver", listOf("Voce ganhou", "R$ 20,00"), false, false, 20.0, false)
        assertEquals("encerrada", encerrada.fase)
        val taxaCancel = OlhosV3.avaliar(
            "com.ubercab.driver",
            listOf("Corrida cancelada", "Taxa de cancelamento R$ 5,00"),
            false,
            false,
            5.0,
            false,
        )
        assertEquals("encerrada", taxaCancel.fase)
    }

    @Test
    fun tokenParcelaExcluidoPorPrefixoESufixo() {
        val linha = "Tarifa base R$ 3,46 inclusa"
        assertTrue(RegrasV3.tokenValorExcluido(linha, linha.indexOf("R$"), linha.indexOf(" inclusa")))
        val parada = "Taxa de parada R$ 0,70"
        assertTrue(RegrasV3.tokenValorExcluido(parada, parada.indexOf("R$"), parada.length))
        val principal = "R$19,10"
        assertFalse(RegrasV3.tokenValorExcluido(principal, 0, principal.length))
        assertTrue(RegrasV3.linhaExcluidaCardOferta("voce ganhou r$ 99,00"))
        assertEquals(600.0, RegrasV3.VALOR_MAX_CARD, 0.001)
        assertEquals(2000.0, RegrasV3.VALOR_MAX_ENCERRADA, 0.001)
        assertEquals("chave__slot_oferta_uber", PoliticaCofreFotosV3.chaveMetadado("chave", PoliticaCofreFotosV3.SLOT_OFERTA_UBER))
        assertEquals("encerrada_suspeita", PoliticaCofreFotosV3.escolherSlot("com.ubercab.driver", "encerrada"))
    }

    @Test
    fun encerradaSoLigaCardRecenteComValorSecaoProvado() {
        assertTrue(RegrasV3.encerradaLigaCardRecente(1000, 3_600_000, 0.0, "exclusiva"))
        assertTrue(RegrasV3.encerradaLigaCardRecente(0, 600_000, 36.18, "exclusiva"))
        assertFalse(RegrasV3.encerradaLigaCardRecente(0, 600_000, 0.0, "exclusiva"))
        assertFalse(RegrasV3.encerradaLigaCardRecente(0, 600_001, 36.18, "exclusiva"))
        assertFalse(RegrasV3.encerradaLigaCardRecente(0, 60_000, 36.18, "radar"))
        assertFalse(RegrasV3.encerradaLigaCardRecente(0, 60_000, 36.18, "lista"))
    }

    @Test
    fun fotoSuspeitaSemIdentidadeUsaIdProvaDeclarado() {
        assertEquals("cap-provado", PoliticaCofreFotosV3.idProvaEncerradaSuspeita("cap-provado", "abc123"))
        val prova = PoliticaCofreFotosV3.idProvaEncerradaSuspeita(null, "abc123")
        assertEquals("prova-encerrada-abc123", prova)
        assertTrue(PoliticaCofreFotosV3.ehIdProvaDeclarado(prova))
        assertFalse(PoliticaCofreFotosV3.ehIdProvaDeclarado("cap-provado"))
        assertFalse(PoliticaCofreFotosV3.ehIdProvaDeclarado("prova-encerrada-"))
    }

    @Test
    fun faseComOlhoVenceLegadoEmAceiteECancelada() {
        assertEquals(
            "aceita",
            ClassificadorFase.classificarFaseComOlho(
                "com.ubercab.driver",
                listOf("A caminho do passageiro", "Aceitar", "R$ 20,00", "5 min (2,0 km)"),
            ),
        )
        assertEquals(
            "cancelada",
            ClassificadorFase.classificarFaseComOlho("com.ubercab.driver", listOf("Passageiro cancelou")),
        )
        assertEquals(
            "cancelada",
            ClassificadorFase.classificarFaseComOlho("com.app99.driver", listOf("Cancelada pelo passageiro")),
        )
        assertEquals(
            "ignorada",
            ClassificadorFase.classificarFaseComOlho(
                "com.ubercab.driver",
                listOf("Parabens! Voce ganhou R$ 28,00", "Missao concluida", "7/7 viagens"),
            ),
        )
    }

    @Test
    fun detectorDerivaLayoutAlertaEm5FalhasEResetaNoSucesso() {
        val d = DetectorDerivaLayoutV3()
        repeat(4) { d.registrarTentativaCard("com.app99.driver", false) }
        assertFalse(d.alertaAtivo("99"))
        d.registrarTentativaCard("com.app99.driver", false)
        assertTrue(d.alertaAtivo("99"))
        assertTrue(d.resumoFlags().contains("deriva-layout-99(5)"))
        d.registrarTentativaCard("com.app99.driver", true)
        assertFalse(d.alertaAtivo("99"))
    }
}
