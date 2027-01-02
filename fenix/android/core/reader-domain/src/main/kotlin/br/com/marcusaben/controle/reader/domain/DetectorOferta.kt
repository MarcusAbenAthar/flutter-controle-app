package br.com.marcusaben.controle.reader.domain

import java.text.Normalizer
import java.util.Locale
import kotlin.math.min

/**
 * v70: detector barato e isolado. Só FAREJA — não classifica fase,
 * não extrai valor, não decide registro.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object DetectorOferta {

    enum class Farejo {
        OFERTA_PROVAVEL,
        CICLO_FORTE,
        SEM_FAREJO,
    }

    private const val MAX_LINHAS = 120
    private val RE_COMBINING = Regex("\\p{M}")
    private val RE_ACEITAR_VALOR = Regex("^aceitar\\s*[\u2022|\\-]\\s*r\\$.*")
    private val RE_VALOR = Regex(".*r\\$\\s*\\d.*")
    private val RE_MIN = Regex(".*\\d+\\s*min\\b.*")
    private val RE_KM = Regex(".*\\d+([.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b).*")

    private val CICLO = arrayOf(
        "corrida aceita", "viagem aceita", "aguardando usuario",
        "aguardando o usuario", "aguardando passageiro",
        "aguardando o passageiro", "embarcando passageiro",
        "encontro com", "a caminho do passageiro",
        "a caminho do destino", "passageiro a bordo",
        "ultima viagem", "ultima corrida", "voce ganhou",
        "como foi a viagem", "solicitacoes pausadas",
        "interromper novas solicitacoes", "cheguei",
        "chegue antes de", "corrida encerrada",
        "viagem encerrada", "corrida finalizada",
        "viagem finalizada", "reserva aceita",
        "agendamento confirmado", "reserva confirmada",
        "corrida agendada aceita", "voce aceitou a reserva",
        "reserva cancelada", "agendamento cancelado",
        "corrida agendada cancelada", "passageiro nao apareceu",
        "passageiro nao compareceu", "corrida cancelada",
        "viagem cancelada", "taxa de cancelamento",
        "a gravacao inicia",
        "gravacao por seguranca", "preferencias de solicitacoes",
        "definir meu destino", "status da solicitacao",
        "ganho garantido", "tendencias de ganhos",
        "corrida concluida", "viagem concluida",
        "corrida completa", "viagem completa",
        "ganhos da viagem", "ganhos da corrida",
        "dinheiro recebido", "pago pelo passageiro",
    )

    private val OFERTA = arrayOf(
        "exclusivo", "radar de viagens", "opcoes de corridas",
        "toque para selecionar", "lista de corridas sem texto",
        "valor lido da tela", "card uber sem texto exposto",
        "nova solicitacao",
        "solicitacao de corrida", "viagem encontrada",
        "corrida encontrada", "solicitacao de agendamento",
        "nova solicitacao de agendamento",
        "solicitacao de reserva", "corridas agendadas",
        "corrida agendada", "fique online ate", "uber reserve",
        "corrida longa", "por km", "/km",
    )

    private val CATEGORIAS = arrayOf(
        "comfort", "uberx", "uber x", "99pop", "99 pop",
        "99plus", "99 plus", "black", "entrega",
    )

    @JvmStatic
    fun devePularMesmaAparicao(
        assinaturaIgual: Boolean,
        gapMs: Long,
        ultimaCapturaRendeuValor: Boolean,
        houveFaseForteEntreCapturas: Boolean,
    ): Boolean = assinaturaIgual &&
        gapMs < 10_000L &&
        ultimaCapturaRendeuValor &&
        !houveFaseForteEntreCapturas

    @JvmStatic
    fun norm(s: String?): String {
        if (s == null) return ""
        return Normalizer.normalize(s, Normalizer.Form.NFD)
            .replace(RE_COMBINING, "")
            .lowercase(Locale.ROOT)
            .trim()
    }

    /** Fonte única do vocabulário de botão de oferta (entrada já normalizada). */
    @JvmStatic
    fun ehBotaoAceitar(l: String?): Boolean {
        if (l == null) return false
        if (l == "aceitar") return true
        if (l.startsWith("aceitar ") && !l.startsWith("aceitar dinheiro")) {
            return true
        }
        return RE_ACEITAR_VALOR.matches(l)
    }

    /** Radar ("Selecionar") e lista 99 ("Escolher"): botão de oferta, nunca aceite. */
    @JvmStatic
    fun ehBotaoSelecionar(l: String?): Boolean {
        if (l == null) return false
        return l == "selecionar" || l == "escolher" || l.startsWith("escolher ")
    }

    @JvmStatic
    fun temBotaoAceitar(textos: List<String>?): Boolean =
        textos?.any { ehBotaoAceitar(norm(it)) } ?: false

    @JvmStatic
    fun temBotaoOferta(textos: List<String>?): Boolean =
        textos?.any { t ->
            val l = norm(t)
            ehBotaoAceitar(l) || ehBotaoSelecionar(l)
        } ?: false

    @JvmStatic
    fun farejar(textos: List<String>?): Farejo {
        if (textos.isNullOrEmpty()) return Farejo.SEM_FAREJO
        var temValor = false
        var temMin = false
        var temKm = false
        var temCategoria = false
        var temCiclo = false
        var temOferta = false
        val limite = min(textos.size, MAX_LINHAS)
        for (i in 0 until limite) {
            val l = norm(textos[i])
            if (l.isEmpty()) continue
            if (ehBotaoAceitar(l) || ehBotaoSelecionar(l)) {
                temOferta = true
            }
            if (l.startsWith("destino de ") ||
                l == "finalizar" ||
                l == "encerrar" ||
                l == "iniciar" ||
                l.startsWith("iniciar uber") ||
                l.startsWith("iniciar comfort") ||
                l.startsWith("iniciar 99")
            ) {
                temCiclo = true
            }
            for (c in CICLO) {
                if (l.contains(c)) {
                    temCiclo = true
                    break
                }
            }
            for (o in OFERTA) {
                if (l.contains(o)) {
                    temOferta = true
                    break
                }
            }
            if (!temValor && RE_VALOR.matches(l)) temValor = true
            if (!temMin && RE_MIN.matches(l)) temMin = true
            if (!temKm && RE_KM.matches(l)) temKm = true
            if (!temCategoria) {
                for (c in CATEGORIAS) {
                    if (l.contains(c)) {
                        temCategoria = true
                        break
                    }
                }
            }
        }
        val temMinKm = temMin || temKm
        if (temOferta ||
            (temValor && temMinKm) ||
            (temCategoria && temMinKm) ||
            (temValor && temCategoria)
        ) {
            return Farejo.OFERTA_PROVAVEL
        }
        if (temCiclo) return Farejo.CICLO_FORTE
        if (temMin && temKm) return Farejo.CICLO_FORTE
        return Farejo.SEM_FAREJO
    }

    @JvmStatic
    fun furaThrottle(textos: List<String>?): Boolean =
        farejar(textos) != Farejo.SEM_FAREJO
}
