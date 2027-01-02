package br.com.marcusaben.controle.window.reader

/**
 * Interface fixa de plugin V4 para o módulo :feature:window-reader.
 * Políticas puras de leitura de janela, nomeação de eventos e fração de topo.
 */
interface WindowReaderPort {
    fun eventName(eventType: Int): String

    fun searchTopFraction(pacote: String, linhas: List<String>): Double

    fun isTargetPackage(pacote: String?, targets: Set<String>): Boolean

    fun isStrongWindowText(linhas: List<String>): Boolean
}
