package br.com.marcusaben.controle;

/**
 * Motor V3 — portao de coleta anti-throttle por pacote
 * (corrige feedback 17: 90 falhas throttle-sem-sinal-forte
 * em 290 falhas totais).
 * Zero dependencia de Android: testavel em JVM.
 */
final class PortaoColetaV3 {

    static final long RETRY_ARVORE_VAZIA_MS = 350L;
    static final int MAX_RETRIES_ARVORE_VAZIA = 1;

    enum Acao {
        COLETAR_DIRETO,
        THROTTLE_COM_RETRY,
        THROTTLE_IGNORAR
    }

    static final class Decisao {
        final Acao acao;
        final String motivo;
        final long delayMs;

        Decisao(Acao acao, String motivo, long delayMs) {
            this.acao = acao;
            this.motivo = motivo;
            this.delayMs = delayMs;
        }
    }

    private PortaoColetaV3() {
    }

    /**
     * Card desenhado sem texto (99 lista/exclusiva ou Radar),
     * sinal forte ou mudanca de janela sempre furam ou ganham
     * 1 retry garantido — Uber e 99 isolados por pacote.
     */
    static Decisao avaliar(boolean mudancaJanela,
            boolean sinalForteEvento,
            boolean arvoreVaziaOuMinima,
            long deltaUltimaColetaMs,
            int coletasNoSegundo,
            int retriesJaFeitosNaJanela) {
        if (mudancaJanela) {
            return new Decisao(Acao.COLETAR_DIRETO,
                    "mudanca-janela", 0);
        }
        if (sinalForteEvento) {
            return new Decisao(Acao.COLETAR_DIRETO,
                    "furo-sinal-forte", 0);
        }
        boolean emThrottle = deltaUltimaColetaMs < 1000L;
        boolean emTeto = coletasNoSegundo >= 3;
        if (!emThrottle && !emTeto) {
            return new Decisao(Acao.COLETAR_DIRETO,
                    "dentro-da-cota", 0);
        }
        // Card desenhado sem texto (caso real 99/Radar) nao pode
        // morrer em silencio no throttle: ganha 1 retry garantido.
        if (arvoreVaziaOuMinima
                && retriesJaFeitosNaJanela
                        < MAX_RETRIES_ARVORE_VAZIA) {
            return new Decisao(Acao.THROTTLE_COM_RETRY,
                    "arvore-vazia-retry-agendado",
                    RETRY_ARVORE_VAZIA_MS);
        }
        String motivo = emTeto
                ? "teto-de-coletas"
                : "throttle-sem-sinal-forte";
        if (retriesJaFeitosNaJanela < MAX_RETRIES_ARVORE_VAZIA) {
            return new Decisao(Acao.THROTTLE_COM_RETRY,
                    motivo + ":retry",
                    RETRY_ARVORE_VAZIA_MS);
        }
        return new Decisao(Acao.THROTTLE_IGNORAR, motivo, 0);
    }
}
