package br.com.marcusaben.controle.reader.domain

/**
 * Motor V3 — portão de coleta anti-throttle por pacote.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object PortaoColetaV3 {

    const val RETRY_ARVORE_VAZIA_MS: Long = 350L
    const val MAX_RETRIES_ARVORE_VAZIA: Int = 1

    enum class Acao {
        COLETAR_DIRETO,
        THROTTLE_COM_RETRY,
        THROTTLE_IGNORAR,
    }

    data class Decisao(
        @JvmField val acao: Acao,
        @JvmField val motivo: String,
        @JvmField val delayMs: Long,
    )

    /**
     * Card desenhado sem texto (99 lista/exclusiva ou Radar),
     * sinal forte ou mudança de janela sempre furam ou ganham
     * 1 retry garantido — Uber e 99 isolados por pacote.
     */
    @JvmStatic
    fun avaliar(
        mudancaJanela: Boolean,
        sinalForteEvento: Boolean,
        arvoreVaziaOuMinima: Boolean,
        deltaUltimaColetaMs: Long,
        coletasNoSegundo: Int,
        retriesJaFeitosNaJanela: Int,
    ): Decisao {
        if (mudancaJanela) {
            return Decisao(Acao.COLETAR_DIRETO, "mudanca-janela", 0L)
        }
        if (sinalForteEvento) {
            return Decisao(Acao.COLETAR_DIRETO, "furo-sinal-forte", 0L)
        }
        val emThrottle = deltaUltimaColetaMs < 1000L
        val emTeto = coletasNoSegundo >= 3
        if (!emThrottle && !emTeto) {
            return Decisao(Acao.COLETAR_DIRETO, "dentro-da-cota", 0L)
        }
        // Card desenhado sem texto (caso real 99/Radar) não pode
        // morrer em silêncio no throttle: ganha 1 retry garantido.
        if (arvoreVaziaOuMinima && retriesJaFeitosNaJanela < MAX_RETRIES_ARVORE_VAZIA) {
            return Decisao(
                Acao.THROTTLE_COM_RETRY,
                "arvore-vazia-retry-agendado",
                RETRY_ARVORE_VAZIA_MS,
            )
        }
        val motivo = if (emTeto) "teto-de-coletas" else "throttle-sem-sinal-forte"
        if (retriesJaFeitosNaJanela < MAX_RETRIES_ARVORE_VAZIA) {
            return Decisao(
                Acao.THROTTLE_COM_RETRY,
                "$motivo:retry",
                RETRY_ARVORE_VAZIA_MS,
            )
        }
        return Decisao(Acao.THROTTLE_IGNORAR, motivo, 0L)
    }
}
