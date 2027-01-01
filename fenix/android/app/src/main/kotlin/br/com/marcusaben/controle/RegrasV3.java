package br.com.marcusaben.controle;

import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Motor V3 — fonte unica de regras puras no lado nativo
 * (espelho de config/regras_leitor_v3.json e
 * lib/services/motor_v3_regras.dart).
 * Zero dependencia de Android: exercitada diretamente em JVM
 * (MotorV3Test) com paridade contra o JSON canonico.
 */
final class RegrasV3 {

    static final String MOTOR = "V3";
    static final String VERSAO_CONTRATO = "3.0.0";
    static final String STATUS_FILTRO_MISSAO =
            "provisorio_aguardando_foto_missao";

    // Paridade executavel Java x Dart x JSON (Imediato 10):
    // teto do card/OCR e teto da encerrada sao constantes
    // nomeadas nos tres lados; nenhum teto solto no caminho.
    static final double VALOR_MIN = 3.0;
    static final double VALOR_MAX_CARD = 600.0;
    static final double VALOR_MAX_ENCERRADA = 2000.0;
    static final long JANELA_DUPLICIDADE_MS = 30L * 60 * 1000;
    static final double TOLERANCIA_KM_IDENTIDADE = 0.2;
    static final double TOLERANCIA_VALOR_CENTAVOS = 0.01;
    static final int FALHAS_CONSECUTIVAS_DERIVA = 5;

    static final String[] BOTOES_ACEITAR = {"aceitar"};
    static final String[] BOTOES_SELECIONAR = {
            "selecionar", "escolher"
    };
    static final String[] MISSAO_PALAVRAS_CHAVE = {
            "missao", "parabens", "bonus", "ganho garantido",
            "ganhos garantidos", "proxima fase",
            "taxa de finalizacao"
    };
    static final String[] SUFIXOS_PARCELA_EXCLUIDOS = {
            "/km", "por km", "/min", "por min", "/hora",
            "por hora", "por espera", "de espera", "espera",
            "de parada", "por parada", "inclusa", "incluso"
    };
    static final String[] CATEGORIAS_UBER = {
            "comfort", "uberx", "uber x", "black", "entrega"
    };
    static final String[] CATEGORIAS_99 = {
            "99plus", "99 plus", "99pop", "99 pop",
            "tipo de corrida pop", "tipo de corrida plus",
            "entrega"
    };
    // Fase cancelada propria (Imediato 5): desfecho, nunca
    // aceite. "cancelar corrida" (botao de acao em andamento)
    // NAO entra; "taxa de cancelamento" sozinha e encerrada
    // com taxa, tratada antes no servico/parser.
    static final String[] FRASES_CANCELADA = {
            "corrida cancelada", "viagem cancelada",
            "solicitacao cancelada", "reserva cancelada",
            "agendamento cancelado",
            "corrida agendada cancelada", "voce cancelou",
            "cancelamento confirmado",
            "passageiro cancelou", "cancelada pelo passageiro"
    };
    static final String[] FRASES_ENCERRADA = {
            "corrida concluida", "viagem concluida",
            "corrida finalizada", "viagem finalizada",
            "corrida encerrada", "viagem encerrada",
            "voce ganhou", "valor recebido",
            "pagamento recebido", "resumo da corrida",
            "resumo da viagem", "ganhos da viagem",
            "ganhos da corrida", "total da viagem",
            "tarifa da viagem", "obrigado por dirigir",
            "avalie o passageiro", "como foi a viagem",
            "corrida completa", "viagem completa",
            "ultima viagem", "ultima corrida",
            "atualizando ganhos", "detalhes da corrida",
            "detalhes da viagem", "seus ganhos"
    };
    static final String[] FRASES_ACEITA = {
            "corrida aceita", "viagem aceita",
            "a caminho do passageiro", "ir ate o passageiro",
            "buscar o passageiro", "buscar passageiro",
            "iniciar corrida", "iniciar viagem",
            "aguardando passageiro", "passageiro aguardando",
            "confirmar embarque", "aguardando usuario",
            "aguardando o passageiro",
            "a caminho do local de embarque",
            "chegou ao local", "embarcando passageiro",
            "chegue antes de", "reserva aceita",
            "agendamento confirmado", "reserva confirmada",
            "solicitacoes pausadas",
            "interromper novas solicitacoes"
    };
    static final String[] FRASES_ANDAMENTO = {
            "a caminho do destino", "encerrar corrida",
            "finalizar corrida", "finalizar viagem",
            "encerrar viagem", "confirmar chegada",
            "chegando ao destino", "destino final",
            "passageiro a bordo", "viagem em andamento",
            "corrida em andamento", "em corrida"
    };

    static final Pattern RE_VALOR = Pattern.compile(
            "(?i)(?<![a-z])r\\s*(?:\\$|§|s|5)\\s*"
            + "(\\d{1,3}(?:\\.\\d{3})+(?:,\\d{2})?|\\d+,\\d{2}"
            + "|\\d+\\.\\d{2}|\\d+)");

    static final Pattern RE_X_DE_Y_VIAGENS = Pattern.compile(
            "(?i)\\b\\d{1,2}\\s*/\\s*\\d{1,2}\\s*viagens?\\b");

    static final Pattern RE_MIN_KM = Pattern.compile(
            "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b"
            + "|\\d+(?:[.,]\\d+)?\\s*km\\b.*\\d+\\s*min\\b)");

    static final Pattern RE_SUFIXO_PARCELA = Pattern.compile(
            "(?i)^(?:/\\s*(?:km|min|hora)\\b"
            + "|(?:por|de)\\s+(?:km|min|hora|espera|parada)\\b"
            + "|espera\\b|inclus[ao]\\b|dinamic[ao]\\b)");

    static final String[] TELA_IGNORADA_SEM_BOTAO = {
            "pico de ganhos",
            "preco dinamico"
    };

    static final String[] PREFIXOS_PARCELA_EXCLUIDOS = {
            "dinamica incl",
            "taxa de parada",
            "base dinamica",
            "tarifa base",
            "deslocamento",
            "dinamico",
            "dinamica",
            "pedagio",
            "parada",
            "espera",
            "base",
            "taxa"
    };

    static final String[] LINHAS_EXCLUIDAS_VALOR = {
            "desconto",
            "pedagio",
            "promocao",
            "saldo",
            "meta",
            "dinheiro recebido",
            "pago pelo passageiro",
            "pago por esta corrida",
            "descontos passageiro",
            "metodo de pagamento",
            "taxa99",
            "tarifa base",
            "dinamica incl",
            "semanal",
            "semana",
            "bonus",
            "indicacao",
            "tendencia",
            "adicional de",
            "ganhe",
            "conclua",
            "a mais",
            "pico de ganhos",
            "garantid",
            "campanha",
            "banner",
            "missao",
            "parabens",
            "ganhos do dia",
            "total do dia",
            "ganhos de hoje",
            "total de hoje",
            "ganhos hoje",
            "ganho do dia",
            "recebido hoje"
    };

    static final String[] LINHAS_EXCLUIDAS_SOMENTE_CARD = {
            "ultima viagem",
            "ultima corrida",
            "seus ganhos",
            "atualizando ganhos",
            "viagens concluidas",
            "voce ganhou"
    };

    private RegrasV3() {
    }

    static String norm(String s) {
        if (s == null) return "";
        return s.toLowerCase(Locale.ROOT)
                .replaceAll("[áàâãä]", "a")
                .replaceAll("[éèêë]", "e")
                .replaceAll("[íìîï]", "i")
                .replaceAll("[óòôõö]", "o")
                .replaceAll("[úùûü]", "u")
                .replace("ç", "c")
                .trim();
    }

    static boolean contemQualquer(String normTexto, String[] termos) {
        if (normTexto == null || normTexto.isEmpty()) return false;
        for (String t : termos) {
            if (normTexto.contains(t)) return true;
        }
        return false;
    }

    private static boolean linhasContem(List<String> linhas,
            String[] frases) {
        if (linhas == null) return false;
        for (String l : linhas) {
            if (contemQualquer(norm(l), frases)) return true;
        }
        return false;
    }

    static boolean ehTelaCancelada(List<String> linhas) {
        return linhasContem(linhas, FRASES_CANCELADA);
    }

    static boolean ehTelaEncerrada(List<String> linhas) {
        return linhasContem(linhas, FRASES_ENCERRADA);
    }

    static boolean ehTelaAceita(List<String> linhas) {
        if (linhasContem(linhas, FRASES_ACEITA)) return true;
        if (linhas == null) return false;
        for (String l : linhas) {
            String n = norm(l);
            if (n.startsWith("encontro com ")
                    || n.equals("cheguei")
                    || n.startsWith("cheguei ")) {
                return true;
            }
        }
        return false;
    }

    static boolean ehTelaAndamento(List<String> linhas) {
        if (linhasContem(linhas, FRASES_ANDAMENTO)) return true;
        if (linhas == null) return false;
        for (String l : linhas) {
            String n = norm(l);
            if (n.startsWith("destino de ")
                    || n.equals("finalizar")
                    || n.equals("encerrar")) {
                return true;
            }
        }
        return false;
    }

    /**
     * Filtro de missao/bonus/campanha por conjuncao
     * (PROVISORIO — aguardando foto/arvore real da tela de
     * missao como fixture de regressao).
     * Nunca bloqueia card real de oferta (Aceitar/Selecionar/
     * Escolher + tempo/km), como "+15% Uber Pro".
     */
    static boolean ehTelaMissaoOuPromocao(List<String> linhas) {
        if (linhas == null || linhas.isEmpty()) return false;
        boolean temBotaoOferta = false;
        boolean temMinKm = false;
        boolean temMissao = false;
        boolean temParabens = false;
        boolean temBonus = false;
        boolean temVoceGanhou = false;
        boolean temGanhou = false;
        boolean temValor = false;
        boolean temXdeYViagens = false;
        boolean temGarantido = false;
        boolean temProximaFase = false;
        boolean temTaxaFinalizacao = false;

        for (String l : linhas) {
            String n = norm(l);
            if (n.isEmpty()) continue;
            if (DetectorOferta.ehBotaoAceitar(n)
                    || DetectorOferta.ehBotaoSelecionar(n)) {
                temBotaoOferta = true;
            }
            if (RE_MIN_KM.matcher(l).find()) {
                temMinKm = true;
            }
            if (n.contains("missao")) temMissao = true;
            if (n.contains("parabens")) temParabens = true;
            if (n.contains("bonus")) temBonus = true;
            if (n.contains("voce ganhou")) {
                temVoceGanhou = true;
                temGanhou = true;
            } else if (n.contains("ganhou")) {
                temGanhou = true;
            }
            if (n.contains("r$") || RE_VALOR.matcher(l).find()) {
                temValor = true;
            }
            if (RE_X_DE_Y_VIAGENS.matcher(n).find()) {
                temXdeYViagens = true;
            }
            if (n.contains("ganho garantido")
                    || n.contains("ganhos garantidos")) {
                temGarantido = true;
            }
            if (n.contains("proxima fase")) temProximaFase = true;
            if (n.contains("taxa de finalizacao")) {
                temTaxaFinalizacao = true;
            }
        }

        // Card de oferta real com botao e tempo/km nunca vira missao.
        if (temBotaoOferta && temMinKm) {
            return false;
        }
        if (temGarantido && (temProximaFase || temTaxaFinalizacao)) {
            return true;
        }
        if (temMissao && (temValor || temGanhou || temParabens
                || temXdeYViagens || temBonus)) {
            return true;
        }
        if (temParabens && (temVoceGanhou || temBonus
                || temXdeYViagens || temValor)) {
            return true;
        }
        return temXdeYViagens && (temVoceGanhou || temGanhou
                || temBonus || temValor);
    }

    /** "pico de ganhos" / "preco dinamico" SO ignoram tela sem botao. */
    static boolean ehTelaIgnoradaSemBotao(List<String> linhasNorm,
            boolean temBotaoOferta) {
        if (temBotaoOferta || linhasNorm == null) return false;
        for (String n : linhasNorm) {
            if (contemQualquer(n, TELA_IGNORADA_SEM_BOTAO)) {
                return true;
            }
        }
        return false;
    }

    /** Sufixo de taxa/parcela apos o valor (token-level). */
    static boolean ehSufixoTaxaOuParcela(String depoisNorm) {
        if (depoisNorm == null) return false;
        String d = norm(depoisNorm);
        if (d.isEmpty()) return false;
        String compacto = d.replaceAll("\\s+", "");
        if (compacto.startsWith("/km") || compacto.startsWith("porkm")
                || compacto.startsWith("/min")
                || compacto.startsWith("pormin")
                || compacto.startsWith("/hora")
                || compacto.startsWith("porhora")
                || compacto.startsWith("porespera")
                || compacto.startsWith("deespera")
                || compacto.startsWith("porparada")
                || compacto.startsWith("deparada")) {
            return true;
        }
        for (String s : SUFIXOS_PARCELA_EXCLUIDOS) {
            if (d.startsWith(s)) return true;
        }
        return RE_SUFIXO_PARCELA.matcher(d).find();
    }

    /** Prefixo de parcela imediatamente antes do R$ (token-level). */
    static boolean ehPrefixoParcela(String antesNorm) {
        if (antesNorm == null) return false;
        String a = norm(antesNorm)
                .replaceAll("[:\\-–—•·]+$", "")
                .trim();
        if (a.isEmpty()) return false;
        // Se houver separador de segmento antes, avalia so o trecho local.
        int sep = Math.max(a.lastIndexOf('•'),
                Math.max(a.lastIndexOf('·'), a.lastIndexOf('|')));
        if (sep >= 0 && sep + 1 < a.length()) {
            a = a.substring(sep + 1).trim();
        }
        for (String p : PREFIXOS_PARCELA_EXCLUIDOS) {
            if (a.equals(p) || a.endsWith(" " + p)
                    || a.endsWith("de " + p)
                    || a.endsWith("por " + p)) {
                return true;
            }
        }
        return false;
    }

    /**
     * Avaliacao de token: exclui R$/km, espera, tarifa base,
     * parada, dinamica inclusa e "+R$", sem matar valor
     * principal quando divide linha com "Dinamico 1,5x" ou
     * "+15%".
     */
    static boolean tokenValorExcluido(String linhaOriginal,
            int matchStart, int matchEnd) {
        if (linhaOriginal == null) return true;
        if (matchStart > 0 && linhaOriginal.charAt(matchStart - 1) == '+') {
            return true;
        }
        String antes = linhaOriginal.substring(0, matchStart);
        String depois = linhaOriginal.substring(matchEnd);
        return ehPrefixoParcela(antes)
                || ehSufixoTaxaOuParcela(depois);
    }

    /** Linha inteira excluida como fonte de valor (sem matar dinamico). */
    static boolean linhaValorExcluida(String linhaNorm) {
        if (linhaNorm == null || linhaNorm.isEmpty()) return true;
        String n = norm(linhaNorm);
        return contemQualquer(n, LINHAS_EXCLUIDAS_VALOR);
    }

    /** Exclusao extra somente para card de oferta (nao encerrada). */
    static boolean linhaExcluidaCardOferta(String linhaNorm) {
        if (linhaValorExcluida(linhaNorm)) return true;
        String n = norm(linhaNorm);
        return contemQualquer(n, LINHAS_EXCLUIDAS_SOMENTE_CARD);
    }

    static double parseNumeroValor(String bruto) {
        if (bruto == null || bruto.isEmpty()) return 0;
        try {
            String limpo = bruto.trim();
            if (limpo.contains(",") && limpo.contains(".")) {
                limpo = limpo.replace(".", "").replace(",", ".");
            } else if (limpo.contains(",")) {
                limpo = limpo.replace(",", ".");
            }
            double v = Double.parseDouble(limpo);
            return Double.isFinite(v) ? v : 0;
        } catch (Throwable ignored) {
            return 0;
        }
    }

    /**
     * Extrai o maior valor principal valido de uma lista de
     * linhas, respeitando exclusoes de linha E de token.
     */
    static double maiorValorPrincipal(List<String> linhas) {
        if (linhas == null || linhas.isEmpty()) return 0;
        if (ehTelaMissaoOuPromocao(linhas)) return 0;
        double maior = 0;
        for (String l : linhas) {
            if (l == null || l.isEmpty()) continue;
            if (linhaExcluidaCardOferta(l)) continue;
            Matcher m = RE_VALOR.matcher(l);
            while (m.find()) {
                if (tokenValorExcluido(l, m.start(), m.end())) {
                    continue;
                }
                double v = parseNumeroValor(m.group(1));
                if (v > maior && v <= VALOR_MAX_CARD) {
                    maior = v;
                }
            }
        }
        return maior;
    }

    /**
     * Encerrada so liga em card recente com valor de secao
     * provado (reauditoria, parcial 4): aceite provado liga
     * sempre; card sem aceite so com idade <= 10 min, valor
     * da secao ultima-viagem/voce-ganhou > 0 e tipo que nao
     * e vitrine (radar/lista nunca sao aceite). Sem isso a
     * identidade cunhada e encerrada-sem-card declarada.
     */
    static boolean encerradaLigaCardRecente(long aceiteMs,
            long idadeCardMs, double valorSecao,
            String tipoOferta) {
        if (aceiteMs > 0) return true;
        if ("radar".equals(tipoOferta)
                || "lista".equals(tipoOferta)) {
            return false;
        }
        return idadeCardMs >= 0 && idadeCardMs <= 600000
                && valorSecao > 0;
    }

    /**
     * Card 99 exclusivo sem botao (preservado do V1 — tocar no
     * cartao aceita, recusar e o X).
     */
    static boolean ehCard99SemBotao(List<String> linhas) {
        if (linhas == null || linhas.isEmpty()) return false;
        if (maiorValorPrincipal(linhas) <= 0) return false;
        boolean porKm = false;
        int padroes = 0;
        for (String l : linhas) {
            String n = norm(l);
            if (n.contains("por km") && n.contains("r$")) {
                porKm = true;
            }
            Matcher m = RE_MIN_KM.matcher(l);
            while (m.find()) padroes++;
        }
        return porKm && padroes >= 1;
    }
}
