package br.com.marcusaben.controle.accessibility.control

import br.com.marcusaben.controle.reader.domain.PortaoColetaV3

/**
 * Implementação thread-safe Kotlin/JVM pura de [ControlPort].
 */
class DefaultControlEngine @JvmOverloads constructor(
    private val maxTrackedWindows: Int = MAX_TRACKED_WINDOWS,
    private val windowRetentionMs: Long = WINDOW_RETENTION_MS,
) : ControlPort {

    private val lock = Any()
    private val ultimaColetaPacote = HashMap<String, Long>()
    private val ultimaChaveJanela = HashMap<String, String>()
    private val janelaTetoInicioMs = HashMap<String, Long>()
    private val coletasNaJanela = HashMap<String, Int>()
    private val retriesThrottlePorPacote = HashMap<String, Int>()

    override fun evaluateGate(
        pacote: String,
        chaveJanela: String,
        mudancaJanela: Boolean,
        sinalForteEvento: Boolean,
        arvoreMinimaEvento: Boolean,
        agoraMs: Long,
    ): PortaoColetaV3.Decisao = synchronized(lock) {
        val ultimaColeta = ultimaColetaPacote[chaveJanela]
        val deltaColeta = if (ultimaColeta == null) Long.MAX_VALUE else agoraMs - ultimaColeta
        val tetoInicio = janelaTetoInicioMs[pacote] ?: 0L
        var coletasPacote = coletasNaJanela[pacote] ?: 0
        if (agoraMs - tetoInicio >= 1_000L) {
            janelaTetoInicioMs[pacote] = agoraMs
            coletasPacote = 0
            coletasNaJanela[pacote] = 0
        }
        val retriesFeitos = retriesThrottlePorPacote[pacote] ?: 0
        PortaoColetaV3.avaliar(
            mudancaJanela,
            sinalForteEvento,
            arvoreMinimaEvento,
            deltaColeta,
            coletasPacote,
            retriesFeitos,
        )
    }

    override fun markRetryScheduled(pacote: String) {
        synchronized(lock) {
            retriesThrottlePorPacote[pacote] = (retriesThrottlePorPacote[pacote] ?: 0) + 1
        }
    }

    override fun recordCollected(pacote: String, chaveJanela: String, agoraMs: Long) {
        synchronized(lock) {
            retriesThrottlePorPacote[pacote] = 0
            coletasNaJanela[pacote] = (coletasNaJanela[pacote] ?: 0) + 1
            ultimaColetaPacote.entries.removeIf { agoraMs - it.value >= windowRetentionMs }
            if (ultimaColetaPacote.size >= maxTrackedWindows && chaveJanela !in ultimaColetaPacote) {
                val oldest = ultimaColetaPacote.entries.minByOrNull { it.value }?.key
                if (oldest != null) ultimaColetaPacote.remove(oldest)
            }
            ultimaColetaPacote[chaveJanela] = agoraMs
            ultimaChaveJanela[pacote] = chaveJanela
        }
    }

    override fun lastWindowKey(pacote: String): String? = synchronized(lock) {
        ultimaChaveJanela[pacote]
    }

    override fun trackedWindowCount(): Int = synchronized(lock) {
        ultimaColetaPacote.size
    }

    companion object {
        const val MAX_TRACKED_WINDOWS: Int = 128
        const val WINDOW_RETENTION_MS: Long = 60_000L
    }
}
