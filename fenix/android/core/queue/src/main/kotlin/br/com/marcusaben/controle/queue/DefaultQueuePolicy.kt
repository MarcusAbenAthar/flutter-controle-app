package br.com.marcusaben.controle.queue

import br.com.marcusaben.controle.reader.domain.ClassificadorFase
import br.com.marcusaben.controle.reader.domain.MetricasTexto
import java.util.Locale

/**
 * Implementação Kotlin/JVM pura de [QueuePort].
 */
class DefaultQueuePolicy : QueuePort {

    private val lock = Any()
    private val lastByKey = HashMap<String, Long>()

    override fun eventPriority(pacote: String, textos: List<String>): Int {
        val fase = ClassificadorFase.classificarFaseComOlho(pacote, textos)
        if (fase == "andamento") return PRIORITY_MEDIUM
        if (fase == "oferta" ||
            fase == "aceita" ||
            fase == "embarque" ||
            fase == "encerrada" ||
            fase == "cancelada" ||
            fase == "espera"
        ) {
            return PRIORITY_HIGH
        }
        return PRIORITY_LOW
    }

    override fun noticeText(app: String, categoria: String?, valor: Double, km: Double): String =
        buildString {
            append(app)
            if (!categoria.isNullOrEmpty()) {
                append(' ').append(categoria)
            }
            if (valor > 0.0) {
                append(" \u2022 ").append(MetricasTexto.brl(valor))
            } else {
                append(" \u2022 valor do card n\u00e3o capturado \u2014 conferir")
            }
            if (km > 0.0) {
                append(" \u2022 ")
                append(String.format(Locale.forLanguageTag("pt-BR"), "%.1f km", km).replace(".", ","))
                if (valor > 0.0) {
                    append(" \u2022 ").append(MetricasTexto.brl(valor / km)).append("/km")
                }
            }
            append(" \u2022 em andamento")
        }

    override fun shouldThrottleEvent(key: String, nowMs: Long, windowMs: Long): Boolean =
        synchronized(lock) {
            val prev = lastByKey[key]
            if (prev != null && nowMs - prev < windowMs) {
                true
            } else {
                lastByKey[key] = nowMs
                false
            }
        }

    override fun evictionIndex(priorities: List<Int>, incomingPriority: Int): Int {
        for (target in PRIORITY_LOW..PRIORITY_MEDIUM) {
            if (target >= incomingPriority) break
            val idx = priorities.indexOf(target)
            if (idx >= 0) return idx
        }
        return if (priorities.isNotEmpty() && incomingPriority > PRIORITY_LOW) 0 else -1
    }

    companion object {
        const val PRIORITY_LOW: Int = 0
        const val PRIORITY_MEDIUM: Int = 1
        const val PRIORITY_HIGH: Int = 2
    }
}
