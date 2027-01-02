package br.com.marcusaben.controle.capture.state

import br.com.marcusaben.controle.reader.domain.LeitorDecisoes
import br.com.marcusaben.controle.reader.domain.RegrasV3
import java.security.SecureRandom
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap

/**
 * Implementação thread-safe padrão da porta [CaptureStatePort].
 * Kotlin/JVM puro (zero dependência Android).
 */
class DefaultCaptureStateStore @JvmOverloads constructor(
    private val clock: CaptureClock = CaptureClock { System.currentTimeMillis() },
    private val idGenerator: () -> String = { generateSecureId() },
    private val validadeCapturaMs: Long = VALIDADE_CAPTURA_MS,
    private val gracaOcrPosAceiteMs: Long = GRACA_OCR_POS_ACEITE_MS,
) : CaptureStatePort {

    private val lock = Any()
    private val capturas = HashMap<String, Captura>()
    private val capturaAtivaPorPacote = HashMap<String, String>()
    private val ultimaIdentidadePorPacote = HashMap<String, String>()
    private val faseForteDesdeCapturaPorPacote = ConcurrentHashMap<String, Boolean>()

    override fun open(
        pacote: String,
        assinatura: String,
        quandoMs: Long,
        tipoOferta: String?,
        alternativa: Boolean,
        silencioNovaAparicaoMs: Long,
    ): Captura = synchronized(lock) {
        for (c in capturas.values) {
            if (LeitorDecisoes.capturaPodeSerReutilizada(
                    c.aberta,
                    c.pacote == pacote,
                    c.assinatura == assinatura,
                    quandoMs - c.quandoMs,
                    silencioNovaAparicaoMs,
                    c.aceiteMs,
                    c.encerradaMs,
                    c.canceladaMs,
                )
            ) {
                capturaAtivaPorPacote[pacote] = c.id
                ultimaIdentidadePorPacote[pacote] = c.id
                return c
            }
        }
        val captureId = idGenerator()
        val appearanceId = newAppearanceId(captureId)
        val nova = Captura(
            id = captureId,
            appearanceId = appearanceId,
            pacote = pacote,
            assinatura = assinatura,
            quandoMs = quandoMs,
            tipoOferta = tipoOferta ?: "desconhecida",
            alternativa = alternativa,
        )
        capturas[nova.id] = nova
        capturaAtivaPorPacote[pacote] = nova.id
        ultimaIdentidadePorPacote[pacote] = nova.id
        capturas.values.removeIf { !it.aberta && quandoMs - it.quandoMs > validadeCapturaMs * 4L }
        nova
    }

    override fun resolveCycleIdentity(
        pacote: String,
        fase: String?,
        quandoMs: Long,
        valorSecaoUltimaViagem: Double,
    ): String? {
        if (fase == null ||
            fase == "sem-fase" ||
            fase == "ignorada" ||
            fase == "andamento-fraco" ||
            fase == "oferta"
        ) {
            return null
        }
        return synchronized(lock) {
            val activeId = capturaAtivaPorPacote[pacote]
            var c = if (activeId == null) null else capturas[activeId]
            if (c == null) {
                val lastId = ultimaIdentidadePorPacote[pacote]
                c = if (lastId == null) null else capturas[lastId]
            }
            val mesmaJanelaDesfecho = c != null && (
                (c.encerradaMs > 0L && quandoMs - c.encerradaMs <= JANELA_DESFECHO_REPETIDO_MS) ||
                    (c.canceladaMs > 0L && quandoMs - c.canceladaMs <= JANELA_DESFECHO_REPETIDO_MS)
                )
            if (c != null && c.pacote != pacote) c = null

            when (fase) {
                "aceita", "embarque" -> {
                    if (c != null &&
                        c.encerradaMs == 0L &&
                        c.canceladaMs == 0L &&
                        c.tipoOferta != "radar" &&
                        c.tipoOferta != "lista" &&
                        (c.aceiteMs > 0L ||
                            quandoMs - c.quandoMs <= if (c.tipoOferta == "agendada") JANELA_AGENDADA_MS else JANELA_CARD_MS)
                    ) {
                        return@synchronized c.id
                    }
                    val intencao = Captura(
                        id = idGenerator(),
                        appearanceId = "",
                        pacote = pacote,
                        assinatura = "intencao-aceite",
                        quandoMs = quandoMs,
                        tipoOferta = "desconhecida",
                        alternativa = false,
                    )
                    intencao.origemIdentidade = "intencao-aceite"
                    intencao.aceiteMs = quandoMs
                    capturas[intencao.id] = intencao
                    capturaAtivaPorPacote[pacote] = intencao.id
                    ultimaIdentidadePorPacote[pacote] = intencao.id
                    intencao.id
                }

                "andamento" -> if (c != null && c.aceiteMs > 0L && c.encerradaMs == 0L && c.canceladaMs == 0L) c.id else null

                "espera" -> if (c != null && c.aceiteMs > 0L && c.encerradaMs == 0L) c.id else null

                "cancelada" -> {
                    if (c == null) return@synchronized null
                    if (c.canceladaMs > 0L) return@synchronized if (mesmaJanelaDesfecho) c.id else null
                    if (c.encerradaMs > 0L) return@synchronized null
                    val ligavel = c.aceiteMs > 0L ||
                        c.tipoOferta == "agendada" ||
                        quandoMs - c.quandoMs <= JANELA_CARD_MS
                    if (ligavel) c.id else null
                }

                "encerrada" -> {
                    if (c != null && c.canceladaMs > 0L) return@synchronized null
                    if (c != null && c.encerradaMs > 0L) {
                        return@synchronized if (mesmaJanelaDesfecho) c.id else null
                    }
                    if (c != null && RegrasV3.encerradaLigaCardRecente(
                            c.aceiteMs,
                            quandoMs - c.quandoMs,
                            valorSecaoUltimaViagem,
                            c.tipoOferta,
                        )
                    ) {
                        return@synchronized c.id
                    }
                    val semCard = Captura(
                        id = idGenerator(),
                        appearanceId = "",
                        pacote = pacote,
                        assinatura = "encerrada-sem-card",
                        quandoMs = quandoMs,
                        tipoOferta = "desconhecida",
                        alternativa = false,
                    )
                    semCard.origemIdentidade = "encerrada-sem-card"
                    capturas[semCard.id] = semCard
                    capturaAtivaPorPacote[pacote] = semCard.id
                    ultimaIdentidadePorPacote[pacote] = semCard.id
                    semCard.id
                }

                else -> null
            }
        }
    }

    override fun onStrongPhase(
        pacote: String,
        fase: String?,
        quandoMs: Long,
        captureIdResolvido: String?,
    ): List<Captura> {
        val fechadas = ArrayList<Captura>()
        synchronized(lock) {
            val c = if (captureIdResolvido == null) null else capturas[captureIdResolvido]
            if (c == null || c.pacote != pacote) return emptyList()
            if (fase == "aceita" || fase == "embarque") {
                if (c.aceiteMs == 0L && quandoMs >= c.quandoMs) {
                    c.aceiteMs = quandoMs
                }
                capturaAtivaPorPacote[pacote] = c.id
                ultimaIdentidadePorPacote[pacote] = c.id
            } else if (fase == "encerrada" || fase == "cancelada" || fase == "espera") {
                if (fase == "encerrada" && c.encerradaMs == 0L) c.encerradaMs = quandoMs
                if (fase == "cancelada" && c.canceladaMs == 0L) c.canceladaMs = quandoMs
                if (c.aberta) {
                    closeInternal(c, if (fase == "cancelada") "ciclo-cancelado" else "ciclo-encerrado")
                    if (c.pouso.isEmpty()) c.pouso = "descartado:${c.motivoFechamento}"
                    fechadas.add(c)
                }
            }
        }
        return fechadas
    }

    override fun close(captureId: String?, motivo: String) {
        if (captureId == null) return
        synchronized(lock) {
            closeInternal(capturas[captureId], motivo)
        }
    }

    override fun closeAll(motivo: String) {
        synchronized(lock) {
            for (c in capturas.values) {
                closeInternal(c, motivo)
            }
        }
    }

    override fun discardReason(captureId: String?, pacote: String?): String? {
        if (captureId.isNullOrEmpty()) return "ocr-sem-capture-id"
        return synchronized(lock) {
            val c = capturas[captureId] ?: return@synchronized "ocr-captura-desconhecida"
            if (c.pacote != pacote) return@synchronized "ocr-captura-outro-pacote"
            if (c.consumidaOcr) return@synchronized "ocr-ja-consumido"
            if (c.encerradaMs > 0L || c.canceladaMs > 0L) return@synchronized "ocr-captura-encerrada"
            val agora = clock.nowMs()
            if (!c.aberta) {
                return@synchronized if (c.motivoFechamento == "captura-substituida") {
                    "ocr-captura-substituida"
                } else {
                    "ocr-captura-encerrada"
                }
            }
            if (agora - c.quandoMs > validadeCapturaMs &&
                (c.aceiteMs == 0L || agora - c.aceiteMs > gracaOcrPosAceiteMs)
            ) {
                closeInternal(c, "captura-expirada")
                return@synchronized "ocr-captura-expirada"
            }
            if (c.aceiteMs > 0L &&
                agora - c.aceiteMs > gracaOcrPosAceiteMs &&
                agora - c.quandoMs > validadeCapturaMs
            ) {
                closeInternal(c, "graca-pos-aceite")
                return@synchronized "ocr-captura-encerrada"
            }
            null
        }
    }

    override fun byId(captureId: String?): Captura? {
        if (captureId == null) return null
        return synchronized(lock) { capturas[captureId] }
    }

    override fun activeId(pacote: String?): String? {
        if (pacote == null) return null
        return synchronized(lock) { capturaAtivaPorPacote[pacote] }
    }

    override fun isSnapshotApproved(
        captureId: String?,
        pacote: String?,
        quandoMs: Long,
        janelaCardAvisoMs: Long,
    ): Boolean {
        if (captureId.isNullOrEmpty() || pacote == null) return false
        val c = byId(captureId) ?: return false
        return LeitorDecisoes.projecaoAprovada(
            true,
            c.pacote == pacote,
            c.aberta,
            c.motivoFechamento,
            c.quandoMs,
            quandoMs,
            janelaCardAvisoMs,
            c.aceiteMs,
            c.tipoOferta == "exclusiva",
        )
    }

    override fun hasStrongPhaseSinceCapture(pacote: String?): Boolean =
        pacote != null && faseForteDesdeCapturaPorPacote[pacote] == true

    override fun markStrongPhaseSinceCapture(pacote: String?) {
        if (pacote != null) faseForteDesdeCapturaPorPacote[pacote] = true
    }

    override fun clearStrongPhaseSinceCapture(pacote: String?) {
        if (pacote != null) faseForteDesdeCapturaPorPacote[pacote] = false
    }

    override fun markOcrConsumed(pacote: String, captura: Captura) {
        synchronized(lock) {
            captura.consumidaOcr = true
            capturaAtivaPorPacote[pacote] = captura.id
            ultimaIdentidadePorPacote[pacote] = captura.id
        }
    }

    override fun formatSummaryLine(captura: Captura, appCurto: String): String {
        val prefix = if (captura.id.length >= 8) captura.id.substring(0, 8) else captura.id
        val pouso = captura.pouso.ifEmpty {
            if (captura.aberta) "aberta" else captura.motivoFechamento
        }
        return "captura capture=$prefix pkg=$appCurto quando=${captura.quandoMs}" +
            " tipo=${captura.tipoOferta} disparos=${captura.disparos}" +
            " fotos=${captura.fotos} ocr=${captura.ocrs} pouso=$pouso"
    }

    private fun closeInternal(c: Captura?, motivo: String) {
        if (c == null || !c.aberta) return
        c.aberta = false
        c.motivoFechamento = motivo
        if (c.id == capturaAtivaPorPacote[c.pacote]) {
            capturaAtivaPorPacote.remove(c.pacote)
        }
        ultimaIdentidadePorPacote[c.pacote] = c.id
    }

    private fun newAppearanceId(captureId: String): String {
        var appearanceId: String
        do {
            appearanceId = idGenerator()
        } while (appearanceId == captureId)
        return appearanceId
    }

    companion object {
        const val VALIDADE_CAPTURA_MS: Long = 30_000L
        const val GRACA_OCR_POS_ACEITE_MS: Long = 15_000L
        const val JANELA_CARD_MS: Long = 600_000L
        const val JANELA_AGENDADA_MS: Long = 24L * 3_600_000L
        const val JANELA_DESFECHO_REPETIDO_MS: Long = 120_000L

        private val RANDOM = SecureRandom()

        @JvmStatic
        fun generateSecureId(): String {
            val bytes = ByteArray(16)
            RANDOM.nextBytes(bytes)
            return buildString(32) {
                for (b in bytes) append(String.format(Locale.ROOT, "%02x", b))
            }
        }
    }
}
