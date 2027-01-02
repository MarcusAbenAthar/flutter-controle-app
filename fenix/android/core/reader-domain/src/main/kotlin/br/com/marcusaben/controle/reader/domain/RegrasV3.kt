package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern
import kotlin.math.max

/**
 * Motor V3 — fonte única de regras puras no lado nativo
 * (espelho de config/regras_leitor_v3.json e
 * lib/services/motor_v3_regras.dart).
 * Kotlin/JVM puro (zero dependência de Android).
 */
object RegrasV3 {

    const val MOTOR: String = "V3"
    const val VERSAO_CONTRATO: String = "3.0.0"
    const val STATUS_FILTRO_MISSAO: String = "provisorio_aguardando_foto_missao"

    const val VALOR_MIN: Double = 3.0
    const val VALOR_MAX_CARD: Double = 600.0
    const val VALOR_MAX_ENCERRADA: Double = 2000.0
    const val JANELA_DUPLICIDADE_MS: Long = 30L * 60 * 1000
    const val TOLERANCIA_KM_IDENTIDADE: Double = 0.2
    const val TOLERANCIA_VALOR_CENTAVOS: Double = 0.01
    const val FALHAS_CONSECUTIVAS_DERIVA: Int = 5

    @JvmField
    val BOTOES_ACEITAR: Array<String> = arrayOf("aceitar")

    @JvmField
    val BOTOES_SELECIONAR: Array<String> = arrayOf("selecionar", "escolher")

    @JvmField
    val MISSAO_PALAVRAS_CHAVE: Array<String> = arrayOf(
        "missao", "parabens", "bonus", "ganho garantido",
        "ganhos garantidos", "proxima fase", "taxa de finalizacao",
    )

    @JvmField
    val SUFIXOS_PARCELA_EXCLUIDOS: Array<String> = arrayOf(
        "/km", "por km", "/min", "por min", "/hora",
        "por hora", "por espera", "de espera", "espera",
        "de parada", "por parada", "inclusa", "incluso",
    )

    @JvmField
    val CATEGORIAS_UBER: Array<String> = arrayOf(
        "comfort", "uberx", "uber x", "black", "entrega",
    )

    @JvmField
    val CATEGORIAS_99: Array<String> = arrayOf(
        "99plus", "99 plus", "99pop", "99 pop",
        "tipo de corrida pop", "tipo de corrida plus", "entrega",
    )

    @JvmField
    val FRASES_CANCELADA: Array<String> = arrayOf(
        "corrida cancelada", "viagem cancelada",
        "solicitacao cancelada", "reserva cancelada",
        "agendamento cancelado",
        "corrida agendada cancelada", "voce cancelou",
        "cancelamento confirmado",
        "passageiro cancelou", "cancelada pelo passageiro",
    )

    @JvmField
    val FRASES_ENCERRADA: Array<String> = arrayOf(
        "corrida concluida", "viagem concluida",
        "corrida finalizada", "viagem finalizada",
        "corrida encerrada", "viagem encerrada",
        "voce ganhou", "valor recebido",
        "pagamento recebido", "resumo da corrida",
        "resumo da viagem", "ganhos da viagem",
        "ganhos da corrida", "total da viagem",
        "tarifa da viagem", "obrigado por dirigir",
        "avalie o passageiro", "como foi a viagem",
        "corrida completa", "viagem completa",
        "ultima viagem", "ultima corrida",
        "atualizando ganhos", "detalhes da corrida",
        "detalhes da viagem", "seus ganhos",
    )

    @JvmField
    val FRASES_ACEITA: Array<String> = arrayOf(
        "corrida aceita", "viagem aceita",
        "a caminho do passageiro", "ir ate o passageiro",
        "buscar o passageiro", "buscar passageiro",
        "iniciar corrida", "iniciar viagem",
        "aguardando passageiro", "passageiro aguardando",
        "confirmar embarque", "aguardando usuario",
        "aguardando o passageiro",
        "a caminho do local de embarque",
        "chegou ao local", "embarcando passageiro",
        "chegue antes de", "reserva aceita",
        "agendamento confirmado", "reserva confirmada",
        "solicitacoes pausadas",
        "interromper novas solicitacoes",
    )

    @JvmField
    val FRASES_ANDAMENTO: Array<String> = arrayOf(
        "a caminho do destino", "encerrar corrida",
        "finalizar corrida", "finalizar viagem",
        "encerrar viagem", "confirmar chegada",
        "chegando ao destino", "destino final",
        "passageiro a bordo", "viagem em andamento",
        "corrida em andamento", "em corrida",
    )

    @JvmField
    val RE_VALOR: Pattern = Pattern.compile(
        "(?i)(?<![a-z])r\\s*(?:\\$|§|s|5)\\s*" +
            "(\\d{1,3}(?:\\.\\d{3})+(?:,\\d{2})?|\\d+,\\d{2}|\\d+\\.\\d{2}|\\d+)",
    )

    @JvmField
    val RE_X_DE_Y_VIAGENS: Pattern = Pattern.compile(
        "(?i)\\b\\d{1,2}\\s*/\\s*\\d{1,2}\\s*viagens?\\b",
    )

    @JvmField
    val RE_MIN_KM: Pattern = Pattern.compile(
        "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b" +
            "|\\d+(?:[.,]\\d+)?\\s*km\\b.*\\d+\\s*min\\b)",
    )

    @JvmField
    val RE_SUFIXO_PARCELA: Pattern = Pattern.compile(
        "(?i)^(?:/\\s*(?:km|min|hora)\\b" +
            "|(?:por|de)\\s+(?:km|min|hora|espera|parada)\\b" +
            "|espera\\b|inclus[ao]\\b|dinamic[ao]\\b)",
    )

    @JvmField
    val TELA_IGNORADA_SEM_BOTAO: Array<String> = arrayOf(
        "pico de ganhos",
        "preco dinamico",
    )

    @JvmField
    val PREFIXOS_PARCELA_EXCLUIDOS: Array<String> = arrayOf(
        "dinamica incl", "taxa de parada", "base dinamica",
        "tarifa base", "deslocamento", "dinamico",
        "dinamica", "pedagio", "parada", "espera", "base", "taxa",
    )

    @JvmField
    val LINHAS_EXCLUIDAS_VALOR: Array<String> = arrayOf(
        "desconto", "pedagio", "promocao", "saldo", "meta",
        "dinheiro recebido", "pago pelo passageiro",
        "pago por esta corrida", "descontos passageiro",
        "metodo de pagamento", "taxa99", "tarifa base",
        "dinamica incl", "semanal", "semana", "bonus",
        "indicacao", "tendencia", "adicional de", "ganhe",
        "conclua", "a mais", "pico de ganhos", "garantid",
        "campanha", "banner", "missao", "parabens",
        "ganhos do dia", "total do dia", "ganhos de hoje",
        "total de hoje", "ganhos hoje", "ganho do dia",
        "recebido hoje",
    )

    @JvmField
    val LINHAS_EXCLUIDAS_SOMENTE_CARD: Array<String> = arrayOf(
        "ultima viagem", "ultima corrida", "seus ganhos",
        "atualizando ganhos", "viagens concluidas", "voce ganhou",
    )

    private val RE_A = Regex("[áàâãä]")
    private val RE_E = Regex("[éèêë]")
    private val RE_I = Regex("[íìîï]")
    private val RE_O = Regex("[óòôõö]")
    private val RE_U = Regex("[úùûü]")
    private val RE_TRAILING_SEP = Regex("[:\\-–—•·]+$")
    private val RE_WHITESPACE = Regex("\\s+")

    @JvmStatic
    fun norm(s: String?): String {
        if (s == null) return ""
        return s.lowercase(Locale.ROOT)
            .replace(RE_A, "a")
            .replace(RE_E, "e")
            .replace(RE_I, "i")
            .replace(RE_O, "o")
            .replace(RE_U, "u")
            .replace("ç", "c")
            .trim()
    }

    @JvmStatic
    fun contemQualquer(normTexto: String?, termos: Array<String>): Boolean {
        if (normTexto.isNullOrEmpty()) return false
        return termos.any { normTexto.contains(it) }
    }

    private fun linhasContem(linhas: List<String>?, frases: Array<String>): Boolean =
        linhas?.any { contemQualquer(norm(it), frases) } ?: false

    @JvmStatic
    fun ehTelaCancelada(linhas: List<String>?): Boolean =
        linhasContem(linhas, FRASES_CANCELADA)

    @JvmStatic
    fun ehTelaEncerrada(linhas: List<String>?): Boolean =
        linhasContem(linhas, FRASES_ENCERRADA)

    @JvmStatic
    fun ehTelaAceita(linhas: List<String>?): Boolean {
        if (linhasContem(linhas, FRASES_ACEITA)) return true
        return linhas?.any { l ->
            val n = norm(l)
            n.startsWith("encontro com ") || n == "cheguei" || n.startsWith("cheguei ")
        } ?: false
    }

    @JvmStatic
    fun ehTelaAndamento(linhas: List<String>?): Boolean {
        if (linhasContem(linhas, FRASES_ANDAMENTO)) return true
        return linhas?.any { l ->
            val n = norm(l)
            n.startsWith("destino de ") || n == "finalizar" || n == "encerrar"
        } ?: false
    }

    @JvmStatic
    fun ehTelaMissaoOuPromocao(linhas: List<String>?): Boolean {
        if (linhas.isNullOrEmpty()) return false
        var temBotaoOferta = false
        var temMinKm = false
        var temMissao = false
        var temParabens = false
        var temBonus = false
        var temVoceGanhou = false
        var temGanhou = false
        var temValor = false
        var temXdeYViagens = false
        var temGarantido = false
        var temProximaFase = false
        var temTaxaFinalizacao = false

        for (l in linhas) {
            val n = norm(l)
            if (n.isEmpty()) continue
            if (DetectorOferta.ehBotaoAceitar(n) || DetectorOferta.ehBotaoSelecionar(n)) {
                temBotaoOferta = true
            }
            if (RE_MIN_KM.matcher(l).find()) temMinKm = true
            if (n.contains("missao")) temMissao = true
            if (n.contains("parabens")) temParabens = true
            if (n.contains("bonus")) temBonus = true
            if (n.contains("voce ganhou")) {
                temVoceGanhou = true
                temGanhou = true
            } else if (n.contains("ganhou")) {
                temGanhou = true
            }
            if (n.contains("r$") || RE_VALOR.matcher(l).find()) temValor = true
            if (RE_X_DE_Y_VIAGENS.matcher(n).find()) temXdeYViagens = true
            if (n.contains("ganho garantido") || n.contains("ganhos garantidos")) {
                temGarantido = true
            }
            if (n.contains("proxima fase")) temProximaFase = true
            if (n.contains("taxa de finalizacao")) temTaxaFinalizacao = true
        }

        if (temBotaoOferta && temMinKm) return false
        if (temGarantido && (temProximaFase || temTaxaFinalizacao)) return true
        if (temMissao && (temValor || temGanhou || temParabens || temXdeYViagens || temBonus)) {
            return true
        }
        if (temParabens && (temVoceGanhou || temBonus || temXdeYViagens || temValor)) {
            return true
        }
        return temXdeYViagens && (temVoceGanhou || temGanhou || temBonus || temValor)
    }

    @JvmStatic
    fun ehTelaIgnoradaSemBotao(linhasNorm: List<String>?, temBotaoOferta: Boolean): Boolean {
        if (temBotaoOferta || linhasNorm == null) return false
        return linhasNorm.any { contemQualquer(it, TELA_IGNORADA_SEM_BOTAO) }
    }

    @JvmStatic
    fun ehSufixoTaxaOuParcela(depoisNorm: String?): Boolean {
        if (depoisNorm == null) return false
        val d = norm(depoisNorm)
        if (d.isEmpty()) return false
        val compacto = d.replace(RE_WHITESPACE, "")
        if (compacto.startsWith("/km") || compacto.startsWith("porkm") ||
            compacto.startsWith("/min") || compacto.startsWith("pormin") ||
            compacto.startsWith("/hora") || compacto.startsWith("porhora") ||
            compacto.startsWith("porespera") || compacto.startsWith("deespera") ||
            compacto.startsWith("porparada") || compacto.startsWith("deparada")
        ) {
            return true
        }
        if (SUFIXOS_PARCELA_EXCLUIDOS.any { d.startsWith(it) }) return true
        return RE_SUFIXO_PARCELA.matcher(d).find()
    }

    @JvmStatic
    fun ehPrefixoParcela(antesNorm: String?): Boolean {
        if (antesNorm == null) return false
        var a = norm(antesNorm).replace(RE_TRAILING_SEP, "").trim()
        if (a.isEmpty()) return false
        val sep = max(a.lastIndexOf('•'), max(a.lastIndexOf('·'), a.lastIndexOf('|')))
        if (sep >= 0 && sep + 1 < a.length) {
            a = a.substring(sep + 1).trim()
        }
        return PREFIXOS_PARCELA_EXCLUIDOS.any { p ->
            a == p || a.endsWith(" $p") || a.endsWith("de $p") || a.endsWith("por $p")
        }
    }

    @JvmStatic
    fun tokenValorExcluido(linhaOriginal: String?, matchStart: Int, matchEnd: Int): Boolean {
        if (linhaOriginal == null) return true
        if (matchStart > 0 && linhaOriginal[matchStart - 1] == '+') return true
        val antes = linhaOriginal.substring(0, matchStart)
        val depois = linhaOriginal.substring(matchEnd)
        return ehPrefixoParcela(antes) || ehSufixoTaxaOuParcela(depois)
    }

    @JvmStatic
    fun linhaValorExcluida(linhaNorm: String?): Boolean {
        if (linhaNorm.isNullOrEmpty()) return true
        return contemQualquer(norm(linhaNorm), LINHAS_EXCLUIDAS_VALOR)
    }

    @JvmStatic
    fun linhaExcluidaCardOferta(linhaNorm: String?): Boolean {
        if (linhaValorExcluida(linhaNorm)) return true
        return contemQualquer(norm(linhaNorm), LINHAS_EXCLUIDAS_SOMENTE_CARD)
    }

    @JvmStatic
    fun parseNumeroValor(bruto: String?): Double {
        if (bruto.isNullOrEmpty()) return 0.0
        return try {
            var limpo = bruto.trim()
            limpo = if (limpo.contains(',') && limpo.contains('.')) {
                limpo.replace(".", "").replace(',', '.')
            } else if (limpo.contains(',')) {
                limpo.replace(',', '.')
            } else {
                limpo
            }
            val v = limpo.toDouble()
            if (v.isFinite()) v else 0.0
        } catch (_: Throwable) {
            0.0
        }
    }

    @JvmStatic
    fun maiorValorPrincipal(linhas: List<String>?): Double {
        if (linhas.isNullOrEmpty()) return 0.0
        if (ehTelaMissaoOuPromocao(linhas)) return 0.0
        var maior = 0.0
        for (l in linhas) {
            // Paridade com o Java: elemento null e pulado, nunca NPE
            // (lista vinda da arvore/OCR pode trazer null do Java).
            if (l.isNullOrEmpty() || linhaExcluidaCardOferta(l)) continue
            val m = RE_VALOR.matcher(l)
            while (m.find()) {
                if (tokenValorExcluido(l, m.start(), m.end())) continue
                val v = parseNumeroValor(m.group(1))
                if (v > maior && v <= VALOR_MAX_CARD) {
                    maior = v
                }
            }
        }
        return maior
    }

    @JvmStatic
    fun encerradaLigaCardRecente(
        aceiteMs: Long,
        idadeCardMs: Long,
        valorSecao: Double,
        tipoOferta: String?,
    ): Boolean {
        if (aceiteMs > 0L) return true
        if (tipoOferta == "radar" || tipoOferta == "lista") return false
        return idadeCardMs in 0L..600_000L && valorSecao > 0.0
    }

    @JvmStatic
    fun ehCard99SemBotao(linhas: List<String>?): Boolean {
        if (linhas.isNullOrEmpty()) return false
        if (maiorValorPrincipal(linhas) <= 0.0) return false
        var porKm = false
        var padroes = 0
        for (l in linhas) {
            if (l.isNullOrEmpty()) continue
            val n = norm(l)
            if (n.contains("por km") && n.contains("r$")) porKm = true
            val m = RE_MIN_KM.matcher(l)
            while (m.find()) padroes++
        }
        return porKm && padroes >= 1
    }
}
