package br.com.marcusaben.controle.window.reader

import br.com.marcusaben.controle.reader.domain.DetectorOferta
import br.com.marcusaben.controle.reader.domain.MetricasTexto

/**
 * Implementação Kotlin/JVM pura de [WindowReaderPort].
 */
class DefaultWindowReaderPolicy : WindowReaderPort {

    override fun eventName(eventType: Int): String = when (eventType) {
        TYPE_WINDOW_STATE_CHANGED -> "window-state"
        TYPE_WINDOW_CONTENT_CHANGED -> "window-content"
        TYPE_WINDOWS_CHANGED -> "windows-changed"
        else -> "evento-$eventType"
    }

    override fun searchTopFraction(pacote: String, linhas: List<String>): Double {
        val sb = StringBuilder()
        for (l in linhas) sb.append(' ').append(MetricasTexto.norm(l))
        val t = sb.toString()
        val uber = pacote.contains("uber")
        if (uber) {
            if (t.contains("radar") || t.contains("selecionar")) return 0.30
            if (t.contains("reserva") || t.contains("agendad")) return 0.35
            return 0.38
        }
        if (t.contains("opcoes de corridas") ||
            t.contains("lista de corridas") ||
            t.contains("escolher") ||
            t.contains("agendad")
        ) {
            return 0.10
        }
        return 0.32
    }

    override fun isTargetPackage(pacote: String?, targets: Set<String>): Boolean =
        pacote != null && pacote in targets

    override fun isStrongWindowText(linhas: List<String>): Boolean =
        DetectorOferta.furaThrottle(linhas)

    companion object {
        // Espelhos exatos dos inteiros de android.view.accessibility.AccessibilityEvent.
        const val TYPE_WINDOW_STATE_CHANGED: Int = 32
        const val TYPE_WINDOW_CONTENT_CHANGED: Int = 2048
        const val TYPE_WINDOWS_CHANGED: Int = 4194304
    }
}
