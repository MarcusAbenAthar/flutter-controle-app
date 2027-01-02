package br.com.marcusaben.controle;

import br.com.marcusaben.controle.reader.domain.DetectorOferta;
import br.com.marcusaben.controle.reader.domain.LeitorDecisoes;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import java.util.Arrays;
import java.util.Collections;
import org.junit.Test;

/**
 * Teste nativo JVM das decisoes puras do leitor (reauditoria
 * GPT 30/12, itens 2/6/12/13 + privacidade do depurador).
 * Roda com ./gradlew testDiretaDebugUnitTest; nao prova
 * aparelho/layout real — isso e prova de rua.
 */
public class LeitorDecisoesTest {

    private static final long JANELA = 10 * 60 * 1000L;

    @Test
    public void uberComplementaOcrQuandoFaltaCampoEssencial() {
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, true, true, false, true, true));
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, true, false, true, true, true));
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, true, true, true, false, true));
        assertTrue(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, true, true, true, true, false));
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, true, true, true, true, true));
        // Sem valor provado, o fluxo normal ja dispara OCR.
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(
                true, false, false, false, false, false));
        // A regra nao altera o caminho da 99.
        assertFalse(LeitorDecisoes.uberPrecisaComplementoOcr(
                false, true, false, false, false, false));
    }

    // Item 12: projecao aprovada com identidade.
    @Test
    public void projecaoSemCapturaNuncaAprova() {
        // Processo reiniciado: snapshot persistido orfao.
        assertFalse(LeitorDecisoes.projecaoAprovada(
                false, true, true, "", 1000, 2000, JANELA));
    }

    @Test
    public void projecaoSubstituidaOuEncerradaNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, false, "captura-substituida",
                1000, 2000, JANELA));
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, false, "ciclo-encerrado",
                1000, 2000, JANELA));
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, false, true, "", 1000, 2000, JANELA));
    }

    @Test
    public void projecaoConsumidaOcrDentroDaJanelaAprova() {
        assertTrue(LeitorDecisoes.projecaoAprovada(
                true, true, false, "consumida-ocr",
                1000, 1000 + JANELA, JANELA, 2000, true));
        assertTrue(LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 1000, 2000, JANELA,
                2000, true));
    }

    @Test
    public void projecaoForaDaJanelaNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, true, "",
                1000, 1000 + JANELA + 1, JANELA));
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 100000, 1000, JANELA));
    }

    // Reauditoria 2 item 12: aberta sozinha nao aprova;
    // exige aceiteMs > 0, exclusiva provada e decisao Dart.
    @Test
    public void projecaoAbertaSemAceiteNaoAprova() {
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 1000, 2000, JANELA,
                0, true));
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 1000, 2000, JANELA,
                2000, false));
        assertFalse(LeitorDecisoes.projecaoAprovada(
                true, true, true, "", 1000, 2000, JANELA,
                500, true));
    }

    @Test
    public void decisaoDartExigeIdentidadeEAceite() {
        assertFalse(LeitorDecisoes.decisaoDartAprovada(
                "cap-1", "ciclo-1", 0));
        assertFalse(LeitorDecisoes.decisaoDartAprovada(
                "cap-1", "cap-1", 2000));
        assertFalse(LeitorDecisoes.decisaoDartAprovada(
                "", "ciclo-1", 2000));
        assertTrue(LeitorDecisoes.decisaoDartAprovada(
                "cap-1", "ciclo-1", 2000));
    }

    // Item 13: cycleId real nunca e o captureId disfarcado.
    @Test
    public void cycleIdIgualCaptureIdNaoEReal() {
        assertFalse(LeitorDecisoes.cycleIdReal("abc", "abc"));
        assertFalse(LeitorDecisoes.cycleIdReal("", "abc"));
        assertFalse(LeitorDecisoes.cycleIdReal(null, "abc"));
        assertFalse(LeitorDecisoes.cycleIdReal("ciclo-1", ""));
        assertTrue(LeitorDecisoes.cycleIdReal("ciclo-1", "abc"));
    }

    // Item 6: prova estrutural da captura alternativa.
    private boolean alternativa(String fase, long nos,
            long textos, long area, boolean uber,
            boolean janelaApp, boolean ativa, boolean mesmo,
            double valor, String anterior, boolean nova,
            long semCardAte, long agora, long ultima) {
        return LeitorDecisoes.alternativaEstruturalAprovada(
                fase, nos, textos, area, uber, janelaApp, ativa,
                mesmo, valor, anterior, nova, semCardAte, agora,
                ultima);
    }

    @Test
    public void alternativaEstruturalConjuncaoCompleta() {
        assertTrue(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 0, "espera", true, 0,
                100000, 0));
        // Cada elo quebrado derruba a conjuncao.
        assertFalse(alternativa("oferta", 10, 0, 60, false,
                true, true, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 5, 60, false,
                true, true, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 20, false,
                true, true, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, true,
                true, true, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                false, true, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, false, true, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, false, 0, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 18.50, "espera", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 0, "aceita", true, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 0, "espera", false, 0,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 0, "espera", true, 200000,
                100000, 0));
        assertFalse(alternativa("sem-fase", 10, 0, 60, false,
                true, true, true, 0, "espera", true, 0,
                100000, 90000));
    }

    @Test
    public void ocrAlternativaExigeDiscriminadorForte() {
        // Valor solto nao vira card.
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("Valor lido da tela", "R$ 18,50"),
                18.50));
        // Aceitar sozinho nao e discriminador forte.
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("R$ 18,50", "Aceitar"), 18.50));
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("R$ 18,50", "5 min (2,5 km)",
                        "Aceitar"),
                18.50));
        // Valor + tempo/km + R$/km prova card (nao exclusiva).
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("R$ 18,50", "R$ 2,20 por km",
                        "5 min (2,5 km)"),
                18.50));
        // Marcador de lista e selo tambem discriminam.
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("R$ 18,50", "5 min", "2,5 km",
                        "Escolher"),
                18.50));
        assertTrue(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("Exclusivo", "R$ 18,50",
                        "5 min (2,5 km)"),
                18.50));
        // Sem valor nao aprova, mesmo com marcador.
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(
                Arrays.asList("Escolher", "5 min (2,5 km)"), 0));
    }

    // Item 2: exclusiva so com selo (prova positiva).
    @Test
    public void aceitarNaoProvaExclusiva() {
        assertEquals("desconhecida",
                CorridaAccessibilityService.tipoOferta(
                        Arrays.asList("R$ 18,50", "5 min (2,5 km)",
                                "Aceitar", "Recusar")));
    }

    @Test
    public void card99SemBotaoNaoProvaExclusiva() {
        assertEquals("desconhecida",
                CorridaAccessibilityService.tipoOferta(
                        Arrays.asList("R$ 18,50",
                                "R$ 2,20 por km",
                                "5 min (2,5 km)")));
    }

    @Test
    public void seloExclusivoComValorETempoKmProva() {
        assertEquals("exclusiva",
                CorridaAccessibilityService.tipoOferta(
                        Arrays.asList("Exclusivo", "R$ 18,50",
                                "5 min (2,5 km)")));
        // Selo sem valor/tempo-km e banner, nao card.
        assertEquals("desconhecida",
                CorridaAccessibilityService.tipoOferta(
                        Collections.singletonList("Exclusivo")));
        // Marcador de lista vence o selo.
        assertEquals("lista",
                CorridaAccessibilityService.tipoOferta(
                        Arrays.asList("Exclusivo", "R$ 18,50",
                                "5 min (2,5 km)", "Escolher")));
    }

    // Privacidade do depurador: numero isolado, telefone e
    // fragmento de endereco nao passam na allowlist.
    @Test
    public void depuradorBarraNumeroIsolado() {
        String saida = CorridaAccessibilityService
                .textoTecnicoDepurador("191");
        assertFalse(saida.contains("191"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("12345678")
                .contains("12345678"));
    }

    @Test
    public void depuradorBarraTelefoneECep() {
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("(19) 98765-4321")
                .contains("98765"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("98765-4321")
                .contains("98765"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("13184-000")
                .contains("13184"));
        // Nem como resto de vocabulario tecnico.
        String saida = CorridaAccessibilityService
                .textoTecnicoDepurador("Entrega 98765-4321");
        assertFalse(saida.contains("98765"));
    }

    @Test
    public void depuradorBarraFragmentoEndereco() {
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("191 - Centro")
                .contains("191"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("Apto 42")
                .contains("42"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("Entrega 191")
                .contains("191"));
        assertFalse(CorridaAccessibilityService
                .textoTecnicoDepurador("Rua Duarte da Costa, 191")
                .contains("Duarte"));
    }

    @Test
    public void depuradorMantemTecnicoFechado() {
        assertEquals("R$ 18,50", CorridaAccessibilityService
                .textoTecnicoDepurador("R$ 18,50"));
        assertEquals("5 min (2,5 km)",
                CorridaAccessibilityService
                        .textoTecnicoDepurador("5 min (2,5 km)"));
        assertEquals("Aceitar", CorridaAccessibilityService
                .textoTecnicoDepurador("Aceitar"));
        assertEquals("Exclusivo", CorridaAccessibilityService
                .textoTecnicoDepurador("Exclusivo"));
        assertTrue(CorridaAccessibilityService
                .restoTecnicoDepurador("r$ 2,20 por km"));
        assertFalse(CorridaAccessibilityService
                .restoTecnicoDepurador("191"));
        assertFalse(CorridaAccessibilityService
                .restoTecnicoDepurador("98765-4321"));
    }

    // Motor novo 31/12 (A2/A3): vocabulario Aceitar fonte
    // unica e farejo que nao retorna ciclo havendo card.
    @Test
    public void aceitarComfortEhBotaoEmTodoVocabulario() {
        assertTrue(DetectorOferta.ehBotaoAceitar(
                DetectorOferta.norm("Aceitar Comfort")));
        assertTrue(CorridaAccessibilityService.temAceitar(
                Arrays.asList("Aceitar Comfort")));
        assertEquals("oferta",
                CorridaAccessibilityService.faseDaTela(
                        Arrays.asList("Comfort", "R$ 36,18",
                                "24 min (21,12 km)",
                                "Aceitar Comfort")));
        assertFalse(DetectorOferta.ehBotaoAceitar(
                DetectorOferta.norm("Aceitar dinheiro")));
        assertFalse(CorridaAccessibilityService.temAceitar(
                Arrays.asList("Aceitar dinheiro")));
    }

    @Test
    public void farejoNaoRetornaCicloHavendoCard() {
        // Frase de ciclo acima do botao nao bloqueia a coleta.
        assertEquals(DetectorOferta.Farejo.OFERTA_PROVAVEL,
                DetectorOferta.farejar(Arrays.asList(
                        "Chegue antes de 12:05", "R$ 36,18",
                        "24 min (21,12 km)", "Aceitar")));
        // Card so com pares km/min + valor tambem fareja.
        assertEquals(DetectorOferta.Farejo.OFERTA_PROVAVEL,
                DetectorOferta.farejar(Arrays.asList(
                        "Ultima viagem", "R$ 13,90",
                        "13 min (6,6 km)")));
        // Ciclo puro continua ciclo forte.
        assertEquals(DetectorOferta.Farejo.CICLO_FORTE,
                DetectorOferta.farejar(Arrays.asList(
                        "Corrida aceita", "A caminho do passageiro")));
    }

    // Motor novo 31/12: OCR sem discriminador vira conferir.
    @Test
    public void ocrValorPlausivelComKmTempoViraConferir() {
        assertTrue(LeitorDecisoes.ocrCandidatoConferir(
                36.18, true, true));
        assertTrue(LeitorDecisoes.ocrCandidatoConferir(
                13.90, true, false));
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(
                36.18, false, false));
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(
                370.51, false, false));
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(
                900, true, true));
        assertFalse(LeitorDecisoes.ocrCandidatoConferir(
                0, true, true));
    }

    // A7: R$/km, espera e total do dia fora do valor.
    @Test
    public void sufixoTaxaELinhaExcluida() {
        assertTrue(LeitorDecisoes.ehSufixoTaxa("/km aprox"));
        assertTrue(LeitorDecisoes.ehSufixoTaxa(" / km"));
        assertTrue(LeitorDecisoes.ehSufixoTaxa("por km"));
        assertTrue(LeitorDecisoes.ehSufixoTaxa("/min"));
        assertFalse(LeitorDecisoes.ehSufixoTaxa(""));
        assertFalse(LeitorDecisoes.ehSufixoTaxa(" hoje"));
        assertTrue(LeitorDecisoes.linhaValorExcluida(
                "taxa de espera inclusa"));
        assertTrue(LeitorDecisoes.linhaValorExcluida(
                "ganhos do dia"));
        assertFalse(LeitorDecisoes.linhaValorExcluida(
                "r$ 13,90"));
    }

    @Test
    public void velocidadeKmPorHoraNaoProvaDistanciaDeCard() {
        java.util.List<String> linhas = Arrays.asList(
                "UberX", "R$ 18,50", "4 min", "30 km/h");

        assertFalse(CorridaAccessibilityService.temMinKm(linhas));
        assertFalse(LeitorDecisoes.ocrAlternativaAprovada(
                linhas, 18.50));
        assertEquals(DetectorOferta.Farejo.SEM_FAREJO,
                DetectorOferta.farejar(Arrays.asList(
                        "UberX", "30 km/h")));
    }

    @Test
    public void sinaisPositivosDeCardAcordamLeituraPesada() {
        assertEquals(DetectorOferta.Farejo.OFERTA_PROVAVEL,
                DetectorOferta.farejar(Arrays.asList(
                        "UberX", "R$ 18,50", "4 min", "6,0 km")));
        assertTrue(DetectorOferta.temBotaoOferta(
                Arrays.asList("Aceitar Comfort")));
        assertFalse(DetectorOferta.temBotaoOferta(
                Arrays.asList("Aceitar dinheiro")));
    }

    @Test
    public void capturaIdenticaNaoEReutilizadaDepoisDeTransicaoForte() {
        assertTrue(LeitorDecisoes.capturaPodeSerReutilizada(
                true, true, true, 2000, 10000, 0, 0, 0));
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(
                true, true, true, 2000, 10000, 1100, 0, 0));
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(
                true, true, true, 2000, 10000, 0, 1200, 0));
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(
                true, true, true, 2000, 10000, 0, 0, 1300));
        assertFalse(LeitorDecisoes.capturaPodeSerReutilizada(
                true, true, true, 10000, 10000, 0, 0, 0));
    }
}
