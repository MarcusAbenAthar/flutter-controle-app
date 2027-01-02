package br.com.marcusaben.controle;

import br.com.marcusaben.controle.reader.domain.ContadoresVersaoV3;
import br.com.marcusaben.controle.reader.domain.DetectorDerivaLayoutV3;
import br.com.marcusaben.controle.reader.domain.OlhosV3;
import br.com.marcusaben.controle.reader.domain.PoliticaCofreFotosV3;
import br.com.marcusaben.controle.reader.domain.PortaoColetaV3;
import br.com.marcusaben.controle.reader.domain.RegrasV3;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.Test;

/**
 * Testes unitarios JVM do Motor V3 — zero dependencia de
 * Android. Cobre Uber E 99, filtro de missao, exclusao de
 * parcelas por token, anti-throttle, contadores >= 0, cofre
 * de 4 fotos e detector de deriva de layout.
 */
public class MotorV3Test {

    @Test
    public void missaoNuncaViraValorMesmoComVoceGanhou() {
        assertTrue(RegrasV3.ehTelaMissaoOuPromocao(Arrays.asList(
                "Parabens! Voce ganhou R$ 28,00",
                "Missao concluida",
                "7/7 viagens")));
        assertEquals(0.0, RegrasV3.maiorValorPrincipal(Arrays.asList(
                "Parabens! Voce ganhou R$ 28,00",
                "Missao 7/7 viagens")), 0.001);
        assertEquals("ignorada", CorridaAccessibilityService.faseDaTela(
                Arrays.asList(
                        "Parabens! Voce ganhou R$ 28,00",
                        "Missao concluida",
                        "7/7 viagens")));
    }

    @Test
    public void cardUberDinamicoEEsperaNaoMorremEMantemValorPrincipal() {
        assertFalse(RegrasV3.ehTelaMissaoOuPromocao(Arrays.asList(
                "Exclusivo",
                "UberX",
                "R$ 13,90",
                "R$ 1,91/km",
                "R$ 1,02 por espera",
                "Preco dinamico 1,7x",
                "2 min (648 m)",
                "13 min (6,6 km)",
                "Aceitar")));
        assertEquals(13.90, RegrasV3.maiorValorPrincipal(Arrays.asList(
                "Exclusivo",
                "R$ 13,90 • Dinamico 1,7x",
                "R$ 1,91/km",
                "R$ 1,02 por espera",
                "Aceitar")), 0.001);
        assertEquals("oferta", CorridaAccessibilityService.faseDaTela(
                Arrays.asList(
                        "Exclusivo",
                        "Comfort",
                        "R$ 8.63",
                        "Est. de R$2,78/km",
                        "Preco dinamico 1,5x",
                        "3 min (0,7 km)",
                        "6 min (2,4 km)",
                        "Aceitar")));
    }

    @Test
    public void maiorValorPrincipalPulaElementoNuloSemNpe() {
        // Regressao da migracao Java->Kotlin: o Java pulava
        // elemento null; a primeira versao Kotlin chamava
        // isEmpty() direto e estourava NPE com lista do Java.
        assertEquals(13.90, RegrasV3.maiorValorPrincipal(Arrays.asList(
                null,
                "Exclusivo",
                "R$ 13,90",
                "13 min (6,6 km)",
                "Aceitar")), 0.001);
        assertFalse(RegrasV3.ehCard99SemBotao(Arrays.asList(
                null, "R$19,10", "R$1,80 por km")));
    }

    @Test
    public void olhoUberE99ReconhecemOsDoisSemContaminacao() {
        OlhosV3.LeituraOlho uberExclusiva = OlhosV3.avaliar(
                "com.ubercab.driver",
                Arrays.asList(
                        "Exclusivo",
                        "Comfort",
                        "R$36,18",
                        "11 min (4.1 km)",
                        "25 min (21.12 km)",
                        "Aceitar"),
                true, true, 36.18, false);
        assertEquals(OlhosV3.App.UBER, uberExclusiva.app);
        assertEquals("oferta", uberExclusiva.fase);
        assertEquals("exclusiva", uberExclusiva.tipoOferta);
        assertFalse(uberExclusiva.precisaOcr);

        OlhosV3.LeituraOlho n99SemBotao = OlhosV3.avaliar(
                "com.app99.driver",
                Arrays.asList(
                        "99Pop",
                        "R$54,89",
                        "R$2,20 por km",
                        "5Min (2,5km)",
                        "35Min (22,0km)"),
                true, true, 54.89, false);
        assertEquals(OlhosV3.App.NOVENTA_E_NOVE, n99SemBotao.app);
        assertEquals("oferta", n99SemBotao.fase);
        assertEquals("99-exclusiva-sem-botao-v1", n99SemBotao.motivo);

        OlhosV3.LeituraOlho n99BaseParada = OlhosV3.avaliar(
                "com.app99.driver",
                Arrays.asList(
                        "99Pop",
                        "R$19,10",
                        "Dinamico 1,5x",
                        "R$1,80 por km",
                        "Tarifa base dinamica R$ 3,46 inclusa",
                        "Taxa de parada R$ 0,70 inclusa",
                        "9Min (2,7km)",
                        "19Min (7,9km)"),
                true, true,
                RegrasV3.maiorValorPrincipal(Arrays.asList(
                        "R$19,10",
                        "R$1,80 por km",
                        "Tarifa base dinamica R$ 3,46 inclusa",
                        "Taxa de parada R$ 0,70 inclusa")),
                false);
        assertEquals("oferta", n99BaseParada.fase);
        assertEquals(19.10, RegrasV3.maiorValorPrincipal(Arrays.asList(
                "R$19,10",
                "R$1,80 por km",
                "Tarifa base dinamica R$ 3,46 inclusa",
                "Taxa de parada R$ 0,70 inclusa")), 0.001);

        // Radar Uber e lista 99 continuam tipados por app.
        OlhosV3.LeituraOlho radar = OlhosV3.avaliar(
                "com.ubercab.driver",
                Arrays.asList("Radar de viagens", "Selecionar"),
                false, false, 0, false);
        assertEquals("radar", radar.tipoOferta);
        assertTrue(radar.precisaOcr);

        OlhosV3.LeituraOlho lista99 = OlhosV3.avaliar(
                "com.app99.driver",
                Arrays.asList("Opcoes de corridas", "Escolher"),
                false, false, 0, false);
        assertEquals("lista", lista99.tipoOferta);
        assertTrue(lista99.precisaOcr);
    }

    @Test
    public void portaoAntiThrottleGaranteRetryParaArvoreVazia() {
        PortaoColetaV3.Decisao d1 = PortaoColetaV3.avaliar(
                false, false, true, 120, 1, 0);
        assertEquals(PortaoColetaV3.Acao.THROTTLE_COM_RETRY, d1.acao);
        assertEquals("arvore-vazia-retry-agendado", d1.motivo);
        assertEquals(PortaoColetaV3.RETRY_ARVORE_VAZIA_MS, d1.delayMs);

        PortaoColetaV3.Decisao d2 = PortaoColetaV3.avaliar(
                false, true, false, 50, 5, 1);
        assertEquals(PortaoColetaV3.Acao.COLETAR_DIRETO, d2.acao);
        assertEquals("furo-sinal-forte", d2.motivo);

        PortaoColetaV3.Decisao d3 = PortaoColetaV3.avaliar(
                false, false, true, 120, 4, 1);
        assertEquals(PortaoColetaV3.Acao.THROTTLE_IGNORAR, d3.acao);
    }

    @Test
    public void contadoresNuncaFicamNegativos() {
        assertEquals(0L, ContadoresVersaoV3.deltaSeguro(10, 1050));
        Map<String, String> rotulos = new LinkedHashMap<>();
        rotulos.put("ev", "eventos");
        Map<String, Long> atuais = Collections.singletonMap("ev", 10L);
        Map<String, Long> base = Collections.singletonMap("ev", 1050L);
        assertTrue(ContadoresVersaoV3.houveInversaoDeBase(atuais, base));
        String txt = ContadoresVersaoV3.formatarDelta(
                94, "V3", rotulos, atuais, base);
        assertTrue(txt.contains("eventos 0."));
        assertTrue(txt.contains("motor V3"));
        assertTrue(txt.contains("[base-recongelada-clamp-zero]"));
        assertFalse(txt.contains("-1040"));
    }

    @Test
    public void cofreFotosRespeitaQuatroSlotsETetoFechado() {
        assertEquals(4, PoliticaCofreFotosV3.MAX_FOTOS);
        assertEquals(720, PoliticaCofreFotosV3.MAX_LADO_PX);
        assertEquals(55, PoliticaCofreFotosV3.JPEG_QUALIDADE);
        assertEquals(60 * 1024, PoliticaCofreFotosV3.MAX_BYTES_FOTO);
        assertEquals(240 * 1024, PoliticaCofreFotosV3.MAX_BYTES_TOTAL);
        assertEquals("oferta_uber", PoliticaCofreFotosV3.escolherSlot(
                "com.ubercab.driver", "oferta"));
        assertEquals("oferta_99", PoliticaCofreFotosV3.escolherSlot(
                "com.app99.driver", "oferta"));
        assertEquals("descarte_missao", PoliticaCofreFotosV3.escolherSlot(
                "com.ubercab.driver", "descarte"));
        assertEquals("oferta_99", PoliticaCofreFotosV3.slotDaDescricao(
                "99-exclusiva [slot=oferta_99]"));
        assertEquals("", PoliticaCofreFotosV3.slotDaDescricao(
                "99-exclusiva [slot=slot-invalido]"));
        assertEquals("", PoliticaCofreFotosV3.slotDaDescricao(
                "99-exclusiva sem metadata"));
        int[] dim = PoliticaCofreFotosV3.calcularDimensoes(1080, 2400);
        assertTrue(Math.max(dim[0], dim[1]) <= 720);
        assertTrue(PoliticaCofreFotosV3.tamanhoPermitido(50_000, 200_000));
        assertFalse(PoliticaCofreFotosV3.tamanhoPermitido(70_000, 200_000));
        assertFalse(PoliticaCofreFotosV3.tamanhoPermitido(50_000, 250_000));
    }

    @Test
    public void canceladaEhFasePropriaENuncaAceite() {
        assertEquals("cancelada",
                CorridaAccessibilityService.faseDaTela(
                        Arrays.asList("Reserva cancelada")));
        assertEquals("cancelada",
                CorridaAccessibilityService.faseDaTela(
                        Arrays.asList("Corrida cancelada")));
        assertEquals("encerrada",
                CorridaAccessibilityService.faseDaTela(
                        Arrays.asList("Corrida cancelada",
                                "Taxa de cancelamento R$ 5,00")));
        OlhosV3.LeituraOlho olho = OlhosV3.avaliar(
                "com.ubercab.driver",
                Arrays.asList("Agendamento cancelado"),
                false, false, 0, false);
        assertEquals("cancelada", olho.fase);
        OlhosV3.LeituraOlho aceita = OlhosV3.avaliar(
                "com.app99.driver",
                Arrays.asList("Corrida aceita",
                        "A caminho do passageiro"),
                false, false, 0, false);
        assertEquals("aceita", aceita.fase);
        OlhosV3.LeituraOlho encerrada = OlhosV3.avaliar(
                "com.ubercab.driver",
                Arrays.asList("Voce ganhou", "R$ 20,00"),
                false, false, 20, false);
        assertEquals("encerrada", encerrada.fase);
    }

    @Test
    public void tokenParcelaExcluidoPorPrefixoESufixo() {
        String linha = "Tarifa base R$ 3,46 inclusa";
        int ini = linha.indexOf("R$");
        assertTrue(RegrasV3.tokenValorExcluido(
                linha, ini, linha.indexOf(" inclusa")));
        String parada = "Taxa de parada R$ 0,70";
        assertTrue(RegrasV3.tokenValorExcluido(
                parada, parada.indexOf("R$"), parada.length()));
        String principal = "R$19,10";
        assertFalse(RegrasV3.tokenValorExcluido(
                principal, 0, principal.length()));
        assertTrue(RegrasV3.linhaExcluidaCardOferta(
                "voce ganhou r$ 99,00"));
        assertEquals(600.0, RegrasV3.VALOR_MAX_CARD, 0.001);
        assertEquals(2000.0, RegrasV3.VALOR_MAX_ENCERRADA,
                0.001);
        assertEquals("chave__slot_oferta_uber",
                PoliticaCofreFotosV3.chaveMetadado("chave",
                        PoliticaCofreFotosV3.SLOT_OFERTA_UBER));
        assertEquals("encerrada_suspeita",
                PoliticaCofreFotosV3.escolherSlot(
                        "com.ubercab.driver", "encerrada"));
    }

    @Test
    public void encerradaSoLigaCardRecenteComValorSecaoProvado() {
        // Aceite provado liga mesmo sem valor de secao.
        assertTrue(RegrasV3.encerradaLigaCardRecente(
                1000, 3600000, 0, "exclusiva"));
        // Card recente sem aceite: so com valor de secao.
        assertTrue(RegrasV3.encerradaLigaCardRecente(
                0, 600000, 36.18, "exclusiva"));
        assertFalse(RegrasV3.encerradaLigaCardRecente(
                0, 600000, 0, "exclusiva"));
        // Card velho sem aceite nao liga nem com secao.
        assertFalse(RegrasV3.encerradaLigaCardRecente(
                0, 600001, 36.18, "exclusiva"));
        // Vitrine nunca e aceite: radar/lista nao ligam.
        assertFalse(RegrasV3.encerradaLigaCardRecente(
                0, 60000, 36.18, "radar"));
        assertFalse(RegrasV3.encerradaLigaCardRecente(
                0, 60000, 36.18, "lista"));
    }

    @Test
    public void fotoSuspeitaSemIdentidadeUsaIdProvaDeclarado() {
        assertEquals("cap-provado",
                PoliticaCofreFotosV3.idProvaEncerradaSuspeita(
                        "cap-provado", "abc123"));
        String prova = PoliticaCofreFotosV3
                .idProvaEncerradaSuspeita(null, "abc123");
        assertEquals("prova-encerrada-abc123", prova);
        assertTrue(PoliticaCofreFotosV3
                .ehIdProvaDeclarado(prova));
        assertFalse(PoliticaCofreFotosV3
                .ehIdProvaDeclarado("cap-provado"));
        assertFalse(PoliticaCofreFotosV3
                .ehIdProvaDeclarado("prova-encerrada-"));
    }

    @Test
    public void faseComOlhoVenceLegadoEmAceiteECancelada() {
        // Aceite na tela com botao residual: legado diria
        // oferta, olho do dono diz aceita (enfileirarInterno
        // usa esta fase, parcial 4).
        assertEquals("aceita",
                CorridaAccessibilityService
                        .classificarFaseComOlho(
                                "com.ubercab.driver",
                                Arrays.asList(
                                        "A caminho do passageiro",
                                        "Aceitar",
                                        "R$ 20,00",
                                        "5 min (2,0 km)")));
        // Cancelamento pelo passageiro e desfecho proprio.
        assertEquals("cancelada",
                CorridaAccessibilityService
                        .classificarFaseComOlho(
                                "com.ubercab.driver",
                                Arrays.asList(
                                        "Passageiro cancelou")));
        assertEquals("cancelada",
                CorridaAccessibilityService
                        .classificarFaseComOlho(
                                "com.app99.driver",
                                Arrays.asList(
                                        "Cancelada pelo passageiro")));
        // Missao nunca vira encerrada/oferta.
        assertEquals("ignorada",
                CorridaAccessibilityService
                        .classificarFaseComOlho(
                                "com.ubercab.driver",
                                Arrays.asList(
                                        "Parabens! Voce ganhou R$ 28,00",
                                        "Missao concluida",
                                        "7/7 viagens")));
    }

    @Test
    public void detectorDerivaLayoutAlertaEm5FalhasEResetaNoSucesso() {
        DetectorDerivaLayoutV3 d = new DetectorDerivaLayoutV3();
        for (int i = 0; i < 4; i++) {
            d.registrarTentativaCard("com.app99.driver", false);
        }
        assertFalse(d.alertaAtivo("99"));
        d.registrarTentativaCard("com.app99.driver", false);
        assertTrue(d.alertaAtivo("99"));
        assertTrue(d.resumoFlags().contains("deriva-layout-99(5)"));
        d.registrarTentativaCard("com.app99.driver", true);
        assertFalse(d.alertaAtivo("99"));
    }
}
