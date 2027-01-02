package br.com.marcusaben.controle.capture.state

/**
 * Relógio injetável para testes determinísticos da máquina de captura.
 */
fun interface CaptureClock {
    fun nowMs(): Long
}

/**
 * Estado mutável de uma sessão/aparição de captura.
 * Mantém compatibilidade direta com os chamadores existentes no :app (incluindo OCR do GPT).
 */
class Captura(
    @JvmField val id: String,
    @JvmField val appearanceId: String,
    @JvmField val pacote: String,
    @JvmField val assinatura: String,
    @JvmField val quandoMs: Long,
    @JvmField val tipoOferta: String,
    @JvmField val alternativa: Boolean,
) {
    @JvmField @Volatile var aberta: Boolean = true
    @JvmField @Volatile var motivoFechamento: String = ""
    @JvmField @Volatile var aceiteMs: Long = 0L
    @JvmField @Volatile var consumidaOcr: Boolean = false
    @JvmField @Volatile var encerradaMs: Long = 0L
    @JvmField @Volatile var canceladaMs: Long = 0L
    @JvmField @Volatile var origemIdentidade: String = "card"
    @JvmField @Volatile var chaveAlternativa: String = ""
    @JvmField @Volatile var disparos: Int = 0
    @JvmField @Volatile var fotos: Int = 0
    @JvmField @Volatile var ocrs: Int = 0
    @JvmField @Volatile var pouso: String = ""
}

/**
 * Interface fixa de plugin V4 para o módulo :core:capture-state.
 * O ReaderCoordinator orquestra o ciclo exclusivamente através desta porta.
 */
interface CaptureStatePort {
    fun open(
        pacote: String,
        assinatura: String,
        quandoMs: Long,
        tipoOferta: String?,
        alternativa: Boolean,
        silencioNovaAparicaoMs: Long,
    ): Captura

    fun resolveCycleIdentity(
        pacote: String,
        fase: String?,
        quandoMs: Long,
        valorSecaoUltimaViagem: Double,
    ): String?

    fun onStrongPhase(
        pacote: String,
        fase: String?,
        quandoMs: Long,
        captureIdResolvido: String?,
    ): List<Captura>

    fun close(captureId: String?, motivo: String)

    fun closeAll(motivo: String)

    fun discardReason(captureId: String?, pacote: String?): String?

    fun byId(captureId: String?): Captura?

    fun activeId(pacote: String?): String?

    fun isSnapshotApproved(
        captureId: String?,
        pacote: String?,
        quandoMs: Long,
        janelaCardAvisoMs: Long,
    ): Boolean

    fun hasStrongPhaseSinceCapture(pacote: String?): Boolean

    fun markStrongPhaseSinceCapture(pacote: String?)

    fun clearStrongPhaseSinceCapture(pacote: String?)

    fun markOcrConsumed(pacote: String, captura: Captura)

    fun formatSummaryLine(captura: Captura, appCurto: String): String
}
