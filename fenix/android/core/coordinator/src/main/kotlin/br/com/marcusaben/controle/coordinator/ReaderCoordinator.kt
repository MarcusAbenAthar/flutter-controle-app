package br.com.marcusaben.controle.coordinator

import br.com.marcusaben.controle.accessibility.control.ControlPort
import br.com.marcusaben.controle.accessibility.control.DefaultControlEngine
import br.com.marcusaben.controle.capture.state.CaptureStatePort
import br.com.marcusaben.controle.capture.state.DefaultCaptureStateStore
import br.com.marcusaben.controle.diagnostics.store.DiagnosticsStorePort
import br.com.marcusaben.controle.diagnostics.store.FileDiagnosticsStore
import br.com.marcusaben.controle.photo.vault.DefaultPhotoVault
import br.com.marcusaben.controle.photo.vault.PhotoVaultPort
import br.com.marcusaben.controle.queue.DefaultQueuePolicy
import br.com.marcusaben.controle.queue.QueuePort
import br.com.marcusaben.controle.reader.domain.ClassificadorFase
import br.com.marcusaben.controle.reader.domain.MetricasTexto
import br.com.marcusaben.controle.reader.domain.PortaoColetaV3
import br.com.marcusaben.controle.reader.domain.SanitizadorTexto
import br.com.marcusaben.controle.telemetry.DefaultTelemetryEngine
import br.com.marcusaben.controle.telemetry.TelemetryPort
import br.com.marcusaben.controle.window.reader.DefaultWindowReaderPolicy
import br.com.marcusaben.controle.window.reader.WindowReaderPort

/**
 * Fronteira reservada ao plugin OCR do GPT (não implementada neste módulo).
 * Permite ao [ReaderCoordinator] plugar o motor OCR quando entregue pelo GPT
 * sem alterar nenhum outro módulo.
 */
interface OcrPort {
    val available: Boolean
}

/**
 * Evento normalizado vindo da casca fina Android (`CorridaAccessibilityService`).
 */
data class ReaderEvent(
    @JvmField val pacote: String,
    @JvmField val chaveJanela: String,
    @JvmField val mudancaJanela: Boolean,
    @JvmField val sinalForteEvento: Boolean,
    @JvmField val arvoreMinimaEvento: Boolean,
    @JvmField val linhasBrutas: List<String>,
    @JvmField val agoraMs: Long,
    @JvmField val boundsKey: String? = null,
)

/**
 * Decisão determinística devolvida pelo [ReaderCoordinator] à casca fina.
 */
sealed class CoordinatorOutcome {
    data class Throttled(
        @JvmField val acao: PortaoColetaV3.Acao,
        @JvmField val motivo: String,
        @JvmField val delayMs: Long,
    ) : CoordinatorOutcome()

    data class Processed(
        @JvmField val fase: String,
        @JvmField val tipoOferta: String,
        @JvmField val captureId: String?,
        @JvmField val linhasSanitizadas: List<String>,
        @JvmField val prioridadeFila: Int,
        @JvmField val assinatura: String,
    ) : CoordinatorOutcome()

    data class Failed(
        @JvmField val etapa: String,
        @JvmField val detalhe: String,
    ) : CoordinatorOutcome()
}

/**
 * Gestor / coordenador central do Motor V4 Fênix — dono único do ciclo.
 * Orquestra todas as portas de plugin compiladas sem permitir que um módulo
 * chame outro diretamente fora daqui. Erros em qualquer etapa viram
 * [CoordinatorOutcome.Failed] explícito (falha contida).
 */
class ReaderCoordinator @JvmOverloads constructor(
    @JvmField val captureState: CaptureStatePort = DefaultCaptureStateStore(),
    @JvmField val telemetry: TelemetryPort = DefaultTelemetryEngine(),
    @JvmField val diagnosticsStore: DiagnosticsStorePort = FileDiagnosticsStore(),
    @JvmField val photoVault: PhotoVaultPort = DefaultPhotoVault(),
    @JvmField val queuePolicy: QueuePort = DefaultQueuePolicy(),
    @JvmField val accessControl: ControlPort = DefaultControlEngine(),
    @JvmField val windowReader: WindowReaderPort = DefaultWindowReaderPolicy(),
    @JvmField val ocrPort: OcrPort? = null,
) {

    fun processEvent(event: ReaderEvent): CoordinatorOutcome {
        return try {
            val gate = accessControl.evaluateGate(
                event.pacote,
                event.chaveJanela,
                event.mudancaJanela,
                event.sinalForteEvento,
                event.arvoreMinimaEvento,
                event.agoraMs,
            )
            if (gate.acao != PortaoColetaV3.Acao.COLETAR_DIRETO) {
                return CoordinatorOutcome.Throttled(gate.acao, gate.motivo, gate.delayMs)
            }
            accessControl.recordCollected(event.pacote, event.chaveJanela, event.agoraMs)

            val fase = ClassificadorFase.classificarFaseComOlho(event.pacote, event.linhasBrutas)
            val tipoOferta = ClassificadorFase.tipoOferta(event.linhasBrutas)
            val assinatura = MetricasTexto.assinaturaCard(
                event.pacote,
                event.linhasBrutas,
                event.boundsKey,
            )
            val saida = SanitizadorTexto.linhasParaSaida(event.linhasBrutas, fase)
            val prioridade = queuePolicy.eventPriority(event.pacote, saida)

            val captureId = when {
                fase == "oferta" -> {
                    val c = captureState.open(
                        event.pacote,
                        assinatura,
                        event.agoraMs,
                        tipoOferta,
                        false,
                        SILENCIO_NOVA_APARICAO_MS,
                    )
                    telemetry.recordOfferSeen(
                        event.pacote,
                        assinatura,
                        tipoOferta,
                        event.agoraMs,
                        SILENCIO_NOVA_APARICAO_MS,
                    )
                    c.id
                }

                fase == "aceita" ||
                    fase == "embarque" ||
                    fase == "andamento" ||
                    fase == "encerrada" ||
                    fase == "cancelada" ||
                    fase == "espera" -> {
                    captureState.markStrongPhaseSinceCapture(event.pacote)
                    val valorSecao = if (fase == "encerrada") {
                        ClassificadorFase.valorSecaoUltimaViagem(event.linhasBrutas)
                    } else {
                        0.0
                    }
                    val resolved = captureState.resolveCycleIdentity(
                        event.pacote,
                        fase,
                        event.agoraMs,
                        valorSecao,
                    )
                    captureState.onStrongPhase(event.pacote, fase, event.agoraMs, resolved)
                    resolved
                }

                else -> null
            }

            CoordinatorOutcome.Processed(
                fase = fase,
                tipoOferta = tipoOferta,
                captureId = captureId,
                linhasSanitizadas = saida,
                prioridadeFila = prioridade,
                assinatura = assinatura,
            )
        } catch (t: Throwable) {
            CoordinatorOutcome.Failed("processEvent", telemetry.formatError(t))
        }
    }

    companion object {
        const val SILENCIO_NOVA_APARICAO_MS: Long = 10_000L

        @JvmStatic
        fun createDefault(): ReaderCoordinator = ReaderCoordinator()
    }
}
