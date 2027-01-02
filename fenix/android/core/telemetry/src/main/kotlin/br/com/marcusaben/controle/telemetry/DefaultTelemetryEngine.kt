package br.com.marcusaben.controle.telemetry

import br.com.marcusaben.controle.reader.domain.ContadoresVersaoV3
import br.com.marcusaben.controle.reader.domain.DetectorDerivaLayoutV3

/**
 * Implementação padrão thread-safe de [TelemetryPort].
 * Kotlin/JVM puro (zero dependência Android, zero PII).
 */
class DefaultTelemetryEngine : TelemetryPort {

    private val lock = Any()
    private val derivaLayout = DetectorDerivaLayoutV3()
    private var ultimoDescarteChave = ""
    private var ultimoDescarteMs = 0L
    private val ultimaOfertaVistaMsPorPacote = HashMap<String, Long>()
    private val ultimaAssinaturaVistaPorPacote = HashMap<String, String>()
    private val ultimoTipoOfertaPorPacote = HashMap<String, String>()
    private val ultimaChaveMotivoPorPacote = HashMap<String, String>()
    private val ultimaChavePortaoOfertaPorPacote = HashMap<String, String>()

    override fun appShort(pacote: String?): String =
        if (pacote != null && pacote.contains("uber")) "Uber" else "99"

    override fun shouldRecordDiscard(motivo: String, pacote: String?, nowMs: Long): Boolean =
        synchronized(lock) {
            val chave = "$motivo|${pacote ?: ""}"
            if (chave == ultimoDescarteChave && nowMs - ultimoDescarteMs < THROTTLE_DESCARTE_MS) {
                false
            } else {
                ultimoDescarteChave = chave
                ultimoDescarteMs = nowMs
                true
            }
        }

    override fun taxonomyForDiscard(motivo: String?): TaxonomyEvent? = when (motivo) {
        "janela-de-outro-app",
        "arvore-vazia",
        "sem-pacote",
        "erro-interno",
        -> TaxonomyEvent("ENT", motivo, ocr = false)

        "erro-ao-gravar" -> TaxonomyEvent("ENT", "erro-interno", ocr = false)

        else -> null
    }

    override fun taxonomyForOfferReason(motivo: String?): TaxonomyEvent? = when (motivo) {
        "captura-vazia-valor-pendente" -> TaxonomyEvent("ENT", "captura-vazia", ocr = true)
        "captura-preta-valor-pendente" -> TaxonomyEvent("ENT", "captura-preta", ocr = true)
        "captura-indisponivel-valor-pendente" -> TaxonomyEvent("ENT", "captura-indisponivel", ocr = true)
        "ocr-sem-valor-reconhecido" -> TaxonomyEvent("ENT", "ocr-sem-valor-reconhecido", ocr = true)
        "mesma-aparicao-ja-capturada" -> TaxonomyEvent("ENT", "mesma-aparicao", ocr = true)
        "ocr-sem-discriminador-descartado" -> TaxonomyEvent("CLS", "ocr-sem-discriminador", ocr = true)
        "ocr-conferir-sem-discriminador" -> TaxonomyEvent("CLS", "ocr-conferir-sem-discriminador", ocr = true)
        else -> null
    }

    override fun formatError(throwable: Throwable): String {
        val msg = throwable.message
        val detalhe = throwable.javaClass.simpleName + if (msg == null) "" else ": $msg"
        return if (detalhe.length > MAX_ERROR_CHARS) detalhe.substring(0, MAX_ERROR_CHARS) else detalhe
    }

    override fun recordOfferSeen(
        pacote: String,
        assinatura: String,
        tipoOferta: String,
        nowMs: Long,
        silencioNovaAparicaoMs: Long,
    ): OfferSeenResult = synchronized(lock) {
        val ultimaVista = ultimaOfertaVistaMsPorPacote[pacote] ?: 0L
        val gapAnterior = if (ultimaVista == 0L) Long.MAX_VALUE else nowMs - ultimaVista
        val nova = assinatura != ultimaAssinaturaVistaPorPacote[pacote] ||
            nowMs - ultimaVista >= silencioNovaAparicaoMs
        if (nova) {
            ultimoTipoOfertaPorPacote[pacote] = tipoOferta
            ultimaAssinaturaVistaPorPacote[pacote] = assinatura
            ultimaOfertaVistaMsPorPacote[pacote] = nowMs
        }
        OfferSeenResult(gapAnterior, nova)
    }

    override fun shouldLogOfferReason(pacote: String, motivo: String): Boolean = synchronized(lock) {
        val chave = "$pacote|$motivo|${ultimaAssinaturaVistaPorPacote[pacote] ?: ""}"
        if (chave == ultimaChaveMotivoPorPacote[pacote]) {
            false
        } else {
            ultimaChaveMotivoPorPacote[pacote] = chave
            true
        }
    }

    override fun shouldLogOfferGate(pacote: String, portao: String, assinatura: String): Boolean =
        synchronized(lock) {
            val chave = "$pacote|$portao|$assinatura"
            if (chave == ultimaChavePortaoOfertaPorPacote[pacote]) {
                false
            } else {
                ultimaChavePortaoOfertaPorPacote[pacote] = chave
                true
            }
        }

    override fun signatureSeen(pacote: String): String = synchronized(lock) {
        ultimaAssinaturaVistaPorPacote[pacote] ?: ""
    }

    override fun offerTypeSeen(pacote: String): String = synchronized(lock) {
        ultimoTipoOfertaPorPacote[pacote] ?: ""
    }

    override fun recordDriftAttempt(app: String?, extraiuValor: Boolean) {
        derivaLayout.registrarTentativaCard(app, extraiuValor)
    }

    override fun driftSummary(): String = derivaLayout.resumoFlags()

    override fun resetDrift() {
        derivaLayout.limpar()
    }

    override fun hasCounterBaseInversion(
        atuais: Map<String, Long>?,
        base: Map<String, Long>?,
    ): Boolean = ContadoresVersaoV3.houveInversaoDeBase(atuais, base)

    override fun formatCounterDelta(
        versaoBase: Int,
        motor: String?,
        rotulos: Map<String, String>?,
        atuais: Map<String, Long>?,
        base: Map<String, Long>?,
    ): String = ContadoresVersaoV3.formatarDelta(versaoBase, motor, rotulos, atuais, base)

    override fun zeroedCounterBase(chaves: Array<String>?): Map<String, Long> =
        ContadoresVersaoV3.baseZerada(chaves)

    companion object {
        const val THROTTLE_DESCARTE_MS: Long = 5_000L
        const val MAX_ERROR_CHARS: Int = 200
    }
}
