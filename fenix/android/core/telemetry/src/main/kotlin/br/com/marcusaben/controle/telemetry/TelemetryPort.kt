package br.com.marcusaben.controle.telemetry

/**
 * Evento de taxonomia de falha sem PII (CLS/ENT/CAS/FCH).
 */
data class TaxonomyEvent(
    @JvmField val classe: String,
    @JvmField val codigo: String,
    @JvmField val ocr: Boolean,
)

/**
 * Resultado de [TelemetryPort.recordOfferSeen].
 */
data class OfferSeenResult(
    @JvmField val gapAnteriorMs: Long,
    @JvmField val nova: Boolean,
)

/**
 * Interface fixa de plugin V4 para o módulo :core:telemetry.
 * O ReaderCoordinator orquestra contadores, deriva, taxonomia e dedupe
 * exclusivamente através desta porta (zero PII).
 */
interface TelemetryPort {
    fun appShort(pacote: String?): String

    fun shouldRecordDiscard(motivo: String, pacote: String?, nowMs: Long): Boolean

    fun taxonomyForDiscard(motivo: String?): TaxonomyEvent?

    fun taxonomyForOfferReason(motivo: String?): TaxonomyEvent?

    fun formatError(throwable: Throwable): String

    fun recordOfferSeen(
        pacote: String,
        assinatura: String,
        tipoOferta: String,
        nowMs: Long,
        silencioNovaAparicaoMs: Long,
    ): OfferSeenResult

    fun shouldLogOfferReason(pacote: String, motivo: String): Boolean

    fun shouldLogOfferGate(pacote: String, portao: String, assinatura: String): Boolean

    fun signatureSeen(pacote: String): String

    fun offerTypeSeen(pacote: String): String

    fun recordDriftAttempt(app: String?, extraiuValor: Boolean)

    fun driftSummary(): String

    fun resetDrift()

    fun hasCounterBaseInversion(atuais: Map<String, Long>?, base: Map<String, Long>?): Boolean

    fun formatCounterDelta(
        versaoBase: Int,
        motor: String?,
        rotulos: Map<String, String>?,
        atuais: Map<String, Long>?,
        base: Map<String, Long>?,
    ): String

    fun zeroedCounterBase(chaves: Array<String>?): Map<String, Long>
}
