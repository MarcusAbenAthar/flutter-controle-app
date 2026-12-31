package br.com.marcusaben.controle;

import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * Decisoes puras do leitor (reauditoria GPT 30/12), sem
 * dependencia de Android: a mesma conjuncao que roda no
 * servico e exercitada em teste nativo JVM
 * (android/app/src/test). Quem chama nao redecide por conta
 * propria — tempo, fechamento e discriminador moram aqui e
 * nos predicados do servico, uma fonte so.
 */
final class LeitorDecisoes {

    private LeitorDecisoes() {
    }

    /** Valor da arvore pode estar correto enquanto campos
     *  operacionais do card Uber ainda faltam. Nessa situacao a
     *  foto/OCR complementa a mesma captura; nunca substitui os
     *  campos ja lidos nem autoriza inventar ausencias. */
    static boolean uberPrecisaComplementoOcr(boolean uber,
            boolean valorProvadoNaArvore, boolean temCategoria,
            boolean temDuasPernasKm, boolean temDoisTempos,
            boolean temOrigemEDestino) {
        return uber && valorProvadoNaArvore
                && (!temCategoria || !temDuasPernasKm || !temDoisTempos
                        || !temOrigemEDestino);
    }

    /** Projecao aprovada da notificacao: captura existe neste
     *  processo, mesmo pacote, nao substituida nem encerrada
     *  com o ciclo, aceite dentro da janela do card.
     *  capturaExiste=false (processo reiniciado, snapshot
     *  persistido orfao) NUNCA aprova. Falha de foto/OCR nao
     *  invalida a projecao da arvore exclusiva provada;
     *  consumida pelo OCR que pousou e o desfecho normal. */
    static boolean projecaoAprovada(boolean capturaExiste,
            boolean mesmoPacote, boolean aberta,
            String motivoFechamento, long capturaMs,
            long quandoMs, long janelaMs) {
        return projecaoAprovada(capturaExiste, mesmoPacote,
                aberta, motivoFechamento, capturaMs, quandoMs,
                janelaMs, 0, false);
    }

    /** Reauditoria 2 item 12: aberta NAO aprova sozinha.
     *  Exige aceiteMs > 0 (aceite provado da captura) e
     *  exclusiva provada (selo). Sem isso, sem projecao. */
    static boolean projecaoAprovada(boolean capturaExiste,
            boolean mesmoPacote, boolean aberta,
            String motivoFechamento, long capturaMs,
            long quandoMs, long janelaMs, long aceiteMs,
            boolean exclusivaProvada) {
        if (!capturaExiste || !mesmoPacote) return false;
        if (aceiteMs <= 0 || aceiteMs < capturaMs) return false;
        if (!exclusivaProvada) return false;
        if (quandoMs - capturaMs > janelaMs
                || capturaMs - quandoMs > 5000) {
            return false;
        }
        if (aberta) return true;
        String m = motivoFechamento == null
                ? "" : motivoFechamento;
        return "consumida-ocr".equals(m)
                || "graca-pos-aceite".equals(m)
                || "captura-vazia".equals(m)
                || "captura-preta".equals(m)
                || "captura-indisponivel".equals(m)
                || m.startsWith("ocr-")
                || "segundo-plano".equals(m)
                || "overlay-sem-recorte".equals(m);
    }

    /** Decisao do motor Dart consumida pelo nativo: so
     *  posta com captureId + cycleId real + aceiteMs > 0
     *  vindos da decisao Dart (deveAvisarAnotada). */
    static boolean decisaoDartAprovada(String captureId,
            String cycleId, long aceiteMs) {
        return aceiteMs > 0 && cycleIdReal(cycleId, captureId);
    }

    /** cycleId real: presente e diferente do captureId.
     *  Igual ao captureId e disfarce, nao ciclo. */
    static boolean cycleIdReal(String cycleId, String captureId) {
        return cycleId != null && !cycleId.trim().isEmpty()
                && captureId != null && !captureId.isEmpty()
                && !cycleId.equals(captureId);
    }

    /** Prova estrutural da captura alternativa, sem o id
     *  broad_order_container: superficie desenhada grande sem
     *  texto, 99 em primeiro plano, janela de aplicacao ativa,
     *  transicao de espera/oferta/sem-fase, assinatura
     *  estrutural nova, cooldown e assinatura sem-card
     *  vencidos. Isto NAO prova que a superficie e um card —
     *  so autoriza fotografar; quem prova card e o OCR com
     *  discriminador forte (ocrAlternativaAprovada), e so a
     *  rua no aparelho prova o layout real. */
    static boolean alternativaEstruturalAprovada(
            String fase, long nos, long nosComTexto,
            long maiorAreaSemTextoPct, boolean pacoteUber,
            boolean janelaAplicacao, boolean janelaAtiva,
            boolean mesmoPacote, double valorArvore,
            String faseAnterior, boolean assinaturaNova,
            long semCardAteMs, long agoraMs,
            long ultimaAlternativaMs) {
        boolean desenhadaSemTexto = nosComTexto <= 2
                && maiorAreaSemTextoPct >= 35 && nos >= 3;
        return "sem-fase".equals(fase)
                && desenhadaSemTexto
                && !pacoteUber
                && janelaAplicacao
                && janelaAtiva
                && mesmoPacote
                && valorArvore <= 0
                && (faseAnterior == null
                        || "espera".equals(faseAnterior)
                        || "oferta".equals(faseAnterior)
                        || "sem-fase".equals(faseAnterior))
                && assinaturaNova
                && (semCardAteMs <= 0 || agoraMs >= semCardAteMs)
                && agoraMs - ultimaAlternativaMs >= 20000;
    }

    private static final Pattern RE_MIN =
            Pattern.compile("(?i)\\d+\\s*min\\b");
    private static final Pattern RE_KM =
            Pattern.compile("(?i)[\\d]+(?:[.,]\\d+)?\\s*km\\b");
    private static final Pattern RE_MIN_KM = Pattern.compile(
            "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b"
            + "|\\d+(?:[.,]\\d+)?\\s*km\\b.*\\d+\\s*min\\b)");

    private static String norm(String s) {
        return s.toLowerCase(Locale.ROOT)
                .replaceAll("[áàâã]", "a").replaceAll("[éê]", "e")
                .replaceAll("[í]", "i").replaceAll("[óôõ]", "o")
                .replaceAll("[ú]", "u").replace("ç", "c").trim();
    }

    /** Discriminador forte pos-OCR da captura alternativa:
     *  valor + tempo/km + (R$/km, marcador de lista/radar ou
     *  selo Exclusivo). Valor solto, botao Aceitar sozinho e
     *  forma de card sem marcador nao aprovam — e aprovar aqui
     *  prova CARD, nunca exclusiva (o tipo continua o que
     *  tipoOferta classificar com prova positiva). */
    static boolean ocrAlternativaAprovada(List<String> linhas,
            double valor) {
        if (valor <= 0 || linhas == null) return false;
        boolean min = false, km = false, reaisKm = false;
        boolean marcador = false, selo = false;
        for (String l : linhas) {
            if (RE_MIN_KM.matcher(l).find()) {
                min = true;
                km = true;
            }
            if (RE_MIN.matcher(l).find()) min = true;
            if (RE_KM.matcher(l).find()) km = true;
            String n = norm(l);
            if ((n.contains("/km") || n.contains("por km"))
                    && n.contains("r$")) {
                reaisKm = true;
            }
            if (n.equals("escolher") || n.startsWith("escolher ")
                    || n.equals("selecionar")
                    || n.contains("radar de viagens")
                    || n.contains("opcoes de corridas")
                    || n.contains("toque para selecionar")) {
                marcador = true;
            }
            if (n.equals("exclusivo")
                    || n.startsWith("exclusivo ")) {
                selo = true;
            }
        }
        return min && km && (reaisKm || marcador || selo);
    }

    /** Motor novo 31/12 (print diagnostico: OCR disparado 6,
     *  com valor 5, destino ocr-sem-discriminador-descartado):
     *  OCR com valor plausivel + km/tempo NAO e descartado por
     *  falta de discriminador - vira candidato "conferir" com
     *  motivo nomeado, fora do bruto ate o aceite/casamento
     *  provar. Valor implausivel ou sem km/tempo continua
     *  descarte, sempre com motivo nomeado e contado. */
    static boolean ocrCandidatoConferir(double valor,
            boolean temKm, boolean temTempo) {
        return valor >= 3 && valor <= 600 && (temKm || temTempo);
    }

    /** Sufixo de taxa depois do numero ("R$1,83/km",
     *  "R$ 0,69 / min", "R$2,20 por km"): esse numero e taxa,
     *  nunca valor da corrida (A7). Entrada normalizada
     *  (minuscula, sem acento); espacos ignorados porque o
     *  OCR separa "/ km" e "por  km" com frequencia. */
    static boolean ehSufixoTaxa(String depoisNorm) {
        if (depoisNorm == null) return false;
        String d = depoisNorm.replaceAll("\\s+", "");
        return d.startsWith("/km") || d.startsWith("porkm")
                || d.startsWith("/min") || d.startsWith("pormin")
                || d.startsWith("/hora")
                || d.startsWith("porhora");
    }

    /** Linha cujo R$ nao pode ser valor do card nem ancora de
     *  fronteira (A7): taxa de espera, R$/km, total/ganhos do
     *  dia, campanha/banner. Entrada normalizada. A linha do
     *  valor principal nao carrega esses rotulos no card real
     *  (principal, R$/km e espera sao linhas/campos nomeados
     *  separados). */
    static boolean linhaValorExcluida(String norm) {
        if (norm == null) return true;
        return norm.contains("taxa")
                || norm.contains("espera")
                || norm.contains("garantid")
                || norm.contains("campanha")
                || norm.contains("promocao")
                || norm.contains("total do dia")
                || norm.contains("ganhos do dia")
                || norm.contains("ganhos de hoje")
                || norm.contains("total de hoje")
                || norm.contains("ultima viagem")
                || norm.contains("ultima corrida")
                || norm.contains("voce ganhou");
    }
}
