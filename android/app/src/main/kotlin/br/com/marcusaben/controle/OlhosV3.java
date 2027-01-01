package br.com.marcusaben.controle;

import java.util.List;

/**
 * Motor V3 — dois olhos explicitamente separados (Uber e 99)
 * preservando a deteccao da 99 do V1 e a da Uber (incluindo
 * dinamico, Reserve e formatos reais R$36,18 / R$ 8.63 /
 * 21.12 km) sem contaminacao cruzada.
 * Zero dependencia de Android: testavel em JVM.
 */
final class OlhosV3 {

    enum App {
        UBER,
        NOVENTA_E_NOVE,
        DESCONHECIDO
    }

    static final class LeituraOlho {
        final App app;
        final String fase;
        final String tipoOferta;
        final boolean sinalCard;
        final boolean temBotaoOferta;
        final boolean precisaOcr;
        final String motivo;

        LeituraOlho(App app, String fase, String tipoOferta,
                boolean sinalCard, boolean temBotaoOferta,
                boolean precisaOcr, String motivo) {
            this.app = app;
            this.fase = fase;
            this.tipoOferta = tipoOferta;
            this.sinalCard = sinalCard;
            this.temBotaoOferta = temBotaoOferta;
            this.precisaOcr = precisaOcr;
            this.motivo = motivo;
        }
    }

    private OlhosV3() {
    }

    /**
     * Fases de ciclo decididas pelo olho do app dono
     * (Imediato 1+5): cancelada e desfecho proprio, nunca
     * aceite; encerrada/aceita/andamento vencem oferta
     * (total do dia + navegacao nao vira card). Null =
     * sem fase de ciclo, segue a avaliacao de oferta.
     * Missao e checada antes pelo chamador de cada olho.
     */
    static LeituraOlho avaliarCiclo(App app,
            List<String> linhas) {
        if (RegrasV3.ehTelaCancelada(linhas)) {
            boolean taxa = false;
            boolean historico = false;
            if (linhas != null) {
                for (String l : linhas) {
                    String n = RegrasV3.norm(l);
                    if (n.contains("taxa de cancelamento")) {
                        taxa = true;
                    }
                    if (n.contains("historico")
                            || n.contains("viagens anteriores")
                            || n.contains("corridas anteriores")) {
                        historico = true;
                    }
                }
            }
            if (taxa) {
                return new LeituraOlho(app, "encerrada", "",
                        false, false, false,
                        "encerrada-taxa-cancelamento");
            }
            if (!historico) {
                return new LeituraOlho(app, "cancelada", "",
                        false, false, false, "cancelada");
            }
        }
        if (RegrasV3.ehTelaEncerrada(linhas)) {
            return new LeituraOlho(app, "encerrada", "",
                    false, false, false, "encerrada");
        }
        if (RegrasV3.ehTelaAndamento(linhas)) {
            return new LeituraOlho(app, "andamento", "",
                    false, false, false, "andamento");
        }
        if (RegrasV3.ehTelaAceita(linhas)) {
            return new LeituraOlho(app, "aceita", "",
                    false, false, false, "aceita");
        }
        return null;
    }

    static App identificarApp(String pacote) {
        if (pacote == null) return App.DESCONHECIDO;
        String p = pacote.toLowerCase(java.util.Locale.ROOT);
        if (p.contains("uber")) return App.UBER;
        if (p.contains("99") || p.contains("didi")
                || p.contains("taxis99")) {
            return App.NOVENTA_E_NOVE;
        }
        return App.DESCONHECIDO;
    }

    /**
     * Classificacao especifica do Olho Uber:
     * - Exclusiva (Exclusivo + Aceitar, inclusive com dinamico /
     *   +15% / taxa de espera / R$/km / R$ 8.63 / R$36,18)
     * - Radar ("Selecionar" — nunca registra sozinho)
     * - Reserva / agendada ("Aceitar • R$ X" / solicitacao de
     *   agendamento — "Ver viagem" nunca e aceite)
     * - Card desenhado sem texto -> precisa OCR.
     */
    static LeituraOlho avaliarUber(List<String> linhas,
            boolean temMinKm, boolean temCategoriaUber,
            double valorPrincipal, boolean arvoreSemTexto) {
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) {
            return new LeituraOlho(App.UBER, "ignorada", "",
                    false, false, false, "missao-promocao");
        }
        LeituraOlho cicloUber = avaliarCiclo(App.UBER, linhas);
        if (cicloUber != null) return cicloUber;
        boolean aceitar = false;
        boolean selecionar = false;
        boolean seloExclusivo = false;
        boolean radar = false;
        boolean agendada = false;
        boolean estrutural = false;
        boolean rKm = false;
        boolean dinamico = false;
        if (linhas != null) {
            for (String l : linhas) {
                String n = RegrasV3.norm(l);
                if (DetectorOferta.ehBotaoAceitar(n)) {
                    aceitar = true;
                }
                if (n.equals("selecionar")) {
                    selecionar = true;
                }
                if (n.equals("exclusivo")
                        || n.startsWith("exclusivo ")) {
                    seloExclusivo = true;
                }
                if (n.contains("radar de viagens")) {
                    radar = true;
                }
                if (n.contains("solicitacao de agendamento")
                        || n.contains("nova solicitacao de agendamento")
                        || n.contains("solicitacao de reserva")
                        || n.contains("uber reserve")
                        || n.contains("fique online ate")
                        || n.matches("^aceitar\\s*[•|\\-]\\s*r\\$.*")) {
                    agendada = true;
                }
                if (n.contains("card uber sem texto exposto")
                        || n.contains("card desenhado sem texto exposto")) {
                    estrutural = true;
                }
                if ((n.contains("/km") || n.contains("por km"))
                        && n.contains("r$")) {
                    rKm = true;
                }
                if (n.contains("dinamico")
                        || n.contains("pico de ganhos")) {
                    dinamico = true;
                }
            }
        }
        boolean temBotao = aceitar || selecionar;
        if (!temBotao && !agendada && !estrutural
                && !radar && dinamico) {
            return new LeituraOlho(App.UBER, "ignorada", "",
                    false, false, false, "dinamico-sem-card");
        }
        boolean sinal = valorPrincipal > 0 || temMinKm
                || temCategoriaUber || rKm || seloExclusivo
                || radar || agendada || estrutural;
        if (agendada) {
            return new LeituraOlho(App.UBER, "oferta", "agendada",
                    true, temBotao, valorPrincipal <= 0,
                    "uber-agendada");
        }
        if (selecionar || radar) {
            return new LeituraOlho(App.UBER, "oferta", "radar",
                    true, selecionar, valorPrincipal <= 0,
                    "uber-radar");
        }
        if (estrutural) {
            return new LeituraOlho(App.UBER, "oferta", "estrutural",
                    true, false, true, "uber-estrutural");
        }
        if (aceitar && sinal) {
            String tipo = (seloExclusivo && valorPrincipal > 0
                    && temMinKm) ? "exclusiva" : "desconhecida";
            return new LeituraOlho(App.UBER, "oferta", tipo,
                    true, true, valorPrincipal <= 0,
                    "uber-aceitar");
        }
        if (valorPrincipal > 0 && temMinKm
                && (seloExclusivo || rKm)) {
            return new LeituraOlho(App.UBER, "oferta",
                    seloExclusivo ? "exclusiva" : "desconhecida",
                    true, false, false, "uber-sem-botao");
        }
        if (arvoreSemTexto) {
            return new LeituraOlho(App.UBER, "sem-fase", "",
                    false, false, true, "uber-arvore-vazia");
        }
        return new LeituraOlho(App.UBER, "sem-fase", "",
                false, temBotao, false, "uber-nao-oferta");
    }

    /**
     * Classificacao especifica do Olho 99 (transplante dos
     * sinais comprovados do V1 + isolamento do V2):
     * - Exclusiva 99 SEM botao Aceitar (valor + "por km" +
     *   tempo/km colado ex. "5Min (2,5km)")
     * - Lista 99 ("Escolher" / "Opcoes de corridas" / "Toque
     *   para selecionar" — nunca registra sozinho)
     * - Card com dinamico (1,5x) e base/parada inclusos
     * - Card desenhado sem texto -> precisa OCR obrigatorio.
     */
    static LeituraOlho avaliar99(List<String> linhas,
            boolean temMinKm, boolean temCategoria99,
            double valorPrincipal, boolean arvoreSemTexto) {
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "ignorada",
                    "", false, false, false, "missao-promocao");
        }
        LeituraOlho ciclo99 = avaliarCiclo(
                App.NOVENTA_E_NOVE, linhas);
        if (ciclo99 != null) return ciclo99;
        boolean aceitar = false;
        boolean escolher = false;
        boolean lista = false;
        boolean agendada = false;
        boolean estrutural = false;
        boolean porKm = false;
        boolean dinamico = false;
        if (linhas != null) {
            for (String l : linhas) {
                String n = RegrasV3.norm(l);
                if (DetectorOferta.ehBotaoAceitar(n)) {
                    aceitar = true;
                }
                if (n.equals("escolher")
                        || n.startsWith("escolher ")) {
                    escolher = true;
                }
                if (n.contains("opcoes de corridas")
                        || n.contains("toque para selecionar")
                        || n.contains("lista de corridas")) {
                    lista = true;
                }
                if (n.contains("corridas agendadas")
                        || n.contains("corrida agendada")
                        || n.contains("solicitacao de agendamento")
                        || n.contains("nova solicitacao de agendamento")) {
                    agendada = true;
                }
                if (n.contains("card desenhado sem texto exposto")
                        || n.contains("lista de corridas sem texto")) {
                    estrutural = true;
                }
                if ((n.contains("por km") || n.contains("/km"))
                        && n.contains("r$")) {
                    porKm = true;
                }
                if (n.contains("dinamico")
                        || n.contains("pico de ganhos")) {
                    dinamico = true;
                }
            }
        }
        boolean temBotao = aceitar || escolher;
        if (!temBotao && !agendada && !lista && !estrutural
                && !porKm && dinamico) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "ignorada",
                    "", false, false, false, "99-dinamico-sem-card");
        }
        if (agendada) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "oferta",
                    "agendada", true, temBotao,
                    valorPrincipal <= 0, "99-agendada");
        }
        if (escolher || lista) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "oferta",
                    "lista", true, escolher, valorPrincipal <= 0,
                    "99-lista");
        }
        if (estrutural) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "oferta",
                    "estrutural", true, false, true,
                    "99-estrutural");
        }
        // Transplante V1: exclusiva 99 sem botao (toque no card aceita).
        if (RegrasV3.ehCard99SemBotao(linhas)) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "oferta",
                    "desconhecida", true, false, false,
                    "99-exclusiva-sem-botao-v1");
        }
        // V1 fallback: valor principal + "por km" + categoria 99
        // ou padrao de tempo/km ainda pede oferta/OCR.
        if ((aceitar || (porKm && (temMinKm || temCategoria99)))
                && (valorPrincipal > 0 || temMinKm
                        || temCategoria99)) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "oferta",
                    "desconhecida", true, aceitar,
                    valorPrincipal <= 0, "99-card");
        }
        if (arvoreSemTexto) {
            return new LeituraOlho(App.NOVENTA_E_NOVE, "sem-fase",
                    "", false, false, true, "99-arvore-vazia");
        }
        return new LeituraOlho(App.NOVENTA_E_NOVE, "sem-fase", "",
                false, temBotao, false, "99-nao-oferta");
    }

    /**
     * Avalia usando estritamente o olho do pacote dono; nunca
     * mistura vocabulario Uber com 99.
     */
    static LeituraOlho avaliar(String pacote, List<String> linhas,
            boolean temMinKm, boolean temCategoriaDoApp,
            double valorPrincipal, boolean arvoreSemTexto) {
        App app = identificarApp(pacote);
        if (app == App.UBER) {
            return avaliarUber(linhas, temMinKm, temCategoriaDoApp,
                    valorPrincipal, arvoreSemTexto);
        }
        if (app == App.NOVENTA_E_NOVE) {
            return avaliar99(linhas, temMinKm, temCategoriaDoApp,
                    valorPrincipal, arvoreSemTexto);
        }
        return new LeituraOlho(App.DESCONHECIDO, "sem-fase", "",
                false, false, false, "app-desconhecido");
    }
}
