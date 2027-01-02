package br.com.marcusaben.controle.accessibility.control

import br.com.marcusaben.controle.reader.domain.PortaoColetaV3

/**
 * Interface fixa de plugin V4 para o módulo :feature:accessibility-control.
 * Controla o portão anti-throttle por janela/pacote e a cota de retries.
 */
interface ControlPort {
    fun evaluateGate(
        pacote: String,
        chaveJanela: String,
        mudancaJanela: Boolean,
        sinalForteEvento: Boolean,
        arvoreMinimaEvento: Boolean,
        agoraMs: Long,
    ): PortaoColetaV3.Decisao

    fun markRetryScheduled(pacote: String)

    fun recordCollected(pacote: String, chaveJanela: String, agoraMs: Long)

    fun lastWindowKey(pacote: String): String?

    fun trackedWindowCount(): Int
}
