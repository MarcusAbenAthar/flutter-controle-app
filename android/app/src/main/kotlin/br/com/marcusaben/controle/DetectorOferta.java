package br.com.marcusaben.controle;

import java.text.Normalizer;
import java.util.List;
import java.util.Locale;

/**
 * v70 (separacao aprovada por Marcus 26/12 20:10): detector
 * barato e isolado. So FAREJA — nao classifica fase, nao
 * extrai valor, nao decide registro. Diz se vale acordar a
 * leitura pesada (arvore completa / foto+OCR):
 *
 * OFERTA_PROVAVEL: provavel card; leitura pesada pode acordar.
 * CICLO_FORTE: aceite/embarque/andamento/fechamento/espera;
 *   sempre processa e fura throttle (licoes v65/v66: sinal
 *   forte nunca cai em portao barato).
 * SEM_FAREJO: nenhum sinal conhecido; leitura pesada dorme.
 *   Layout novo com valor+tempo/km ou categoria+tempo/km
 *   fareja pelo sinal generico, entao frase nova nao esconde
 *   card.
 *
 * Somente leitura: nunca toca Uber/99, sem overlay, sem
 * permissao nova. Padrao/arquitetura apenas.
 * Espelho do DetectorOferta Dart (mesmo vocabulario).
 */
final class DetectorOferta {
    enum Farejo { OFERTA_PROVAVEL, CICLO_FORTE, SEM_FAREJO }

    private static final int MAX_LINHAS = 120;

    /**
     * v72 (log 27/12, item B): mesma-aparicao so pula a foto
     * quando e o MESMO card continuo e a captura anterior ja
     * rendeu valor. Lista 99 sem texto tem assinatura identica
     * entre cards diferentes: pular por assinatura+gap<10s
     * engolia card novo, principalmente depois de aceite/fase
     * forte ou quando a foto anterior nao rendeu valor.
     * Espelho de DetectorOferta.devePularMesmaAparicao (Dart).
     */
    static boolean devePularMesmaAparicao(boolean assinaturaIgual,
            long gapMs, boolean ultimaCapturaRendeuValor,
            boolean houveFaseForteEntreCapturas) {
        return assinaturaIgual && gapMs < 10000
                && ultimaCapturaRendeuValor
                && !houveFaseForteEntreCapturas;
    }

    private static final String[] CICLO = {
        "corrida aceita", "viagem aceita", "aguardando usuario",
        "aguardando o usuario", "aguardando passageiro",
        "aguardando o passageiro", "embarcando passageiro",
        "encontro com", "a caminho do passageiro",
        "a caminho do destino", "passageiro a bordo",
        "ultima viagem", "ultima corrida", "voce ganhou",
        "como foi a viagem", "solicitacoes pausadas",
        "interromper novas solicitacoes", "cheguei",
        "chegue antes de", "corrida encerrada",
        "viagem encerrada", "corrida finalizada",
        "viagem finalizada", "reserva aceita",
        "agendamento confirmado", "reserva confirmada",
        "corrida agendada aceita", "voce aceitou a reserva",
        "reserva cancelada", "agendamento cancelado",
        "corrida agendada cancelada", "passageiro nao apareceu",
        "passageiro nao compareceu", "corrida cancelada",
        "viagem cancelada", "taxa de cancelamento", "km/h",
        "a gravacao inicia",
        "gravacao por seguranca", "preferencias de solicitacoes",
        "definir meu destino", "status da solicitacao",
        "ganho garantido", "tendencias de ganhos",
        "corrida concluida", "viagem concluida",
        "corrida completa", "viagem completa",
        "ganhos da viagem", "ganhos da corrida",
        "dinheiro recebido", "pago pelo passageiro",
    };

    private static final String[] OFERTA = {
        "exclusivo", "radar de viagens", "opcoes de corridas",
        "toque para selecionar", "lista de corridas sem texto",
        "valor lido da tela", "card uber sem texto exposto",
        "nova solicitacao",
        "solicitacao de corrida", "viagem encontrada",
        "corrida encontrada", "solicitacao de agendamento",
        "nova solicitacao de agendamento",
        "solicitacao de reserva", "corridas agendadas",
        "corrida agendada", "fique online ate", "uber reserve",
        "corrida longa", "por km", "/km",
    };

    private static final String[] CATEGORIAS = {
        "comfort", "uberx", "uber x", "99pop", "99 pop",
        "99plus", "99 plus", "black", "entrega",
    };

    private DetectorOferta() {}

    static String norm(String s) {
        if (s == null) return "";
        String n = Normalizer.normalize(s, Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "")
                .toLowerCase(Locale.ROOT)
                .trim();
        return n;
    }

    static Farejo farejar(List<String> textos) {
        if (textos == null || textos.isEmpty()) {
            return Farejo.SEM_FAREJO;
        }
        boolean temValor = false;
        boolean temMin = false;
        boolean temKm = false;
        boolean temCategoria = false;
        int limite = Math.min(textos.size(), MAX_LINHAS);
        for (int i = 0; i < limite; i++) {
            String l = norm(textos.get(i));
            if (l.isEmpty()) continue;
            // "Aceitar dinheiro" (preferencias) nao e aceite.
            if (l.equals("aceitar")
                    // v82 (feedback id2): "Aceitar Comfort"/
                    // "Aceitar - R$" nao furava o throttle Uber.
                    || (l.startsWith("aceitar ")
                            && !l.contains("dinheiro"))
                    || l.equals("selecionar")
                    || l.equals("escolher")
                    || l.startsWith("escolher ")) {
                return Farejo.OFERTA_PROVAVEL;
            }
            if (l.startsWith("destino de ")
                    || l.equals("finalizar")
                    || l.equals("encerrar")
                    || l.equals("iniciar")
                    || l.startsWith("iniciar uber")
                    || l.startsWith("iniciar comfort")
                    || l.startsWith("iniciar 99")) {
                return Farejo.CICLO_FORTE;
            }
            for (String c : CICLO) {
                if (l.contains(c)) return Farejo.CICLO_FORTE;
            }
            for (String o : OFERTA) {
                if (l.contains(o)) return Farejo.OFERTA_PROVAVEL;
            }
            if (!temValor && l.matches(".*r\\$\\s*\\d.*")) {
                temValor = true;
            }
            if (!temMin && l.matches(".*\\d+\\s*min\\b.*")) {
                temMin = true;
            }
            if (!temKm
                    && l.matches(".*\\d+([.,]\\d+)?\\s*km\\b.*")) {
                temKm = true;
            }
            if (!temCategoria) {
                for (String c : CATEGORIAS) {
                    if (l.contains(c)) {
                        temCategoria = true;
                        break;
                    }
                }
            }
        }
        boolean temMinKm = temMin || temKm;
        // v82: valor + categoria = card com valor potencial;
        // throttle nao segura. Valor solto nao acorda.
        if ((temValor && temMinKm) || (temCategoria && temMinKm)
                || (temValor && temCategoria)) {
            return Farejo.OFERTA_PROVAVEL;
        }
        if (temMin && temKm) return Farejo.CICLO_FORTE;
        return Farejo.SEM_FAREJO;
    }

    /** Sinal forte o bastante para furar throttle: oferta
     *  provavel OU ciclo forte. Sem farejo nao fura. */
    static boolean furaThrottle(List<String> textos) {
        return farejar(textos) != Farejo.SEM_FAREJO;
    }
}
