package br.com.marcusaben.controle.queue

/**
 * Interface fixa de plugin V4 para o módulo :core:queue.
 * Define prioridade de eventos da fila, evicção segura e formatação
 * honesta do aviso de corrida em andamento.
 */
interface QueuePort {
    fun eventPriority(pacote: String, textos: List<String>): Int

    fun noticeText(app: String, categoria: String?, valor: Double, km: Double): String

    fun shouldThrottleEvent(key: String, nowMs: Long, windowMs: Long): Boolean

    fun evictionIndex(priorities: List<Int>, incomingPriority: Int): Int
}
