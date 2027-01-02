package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern

/**
 * Classificação pura de fase, tipo de oferta e sinais de card.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object ClassificadorFase {

    const val MARCADOR_OCR_CONFERIR: String = "OCR sem discriminador - conferir"

    @JvmField
    val FASE_ENCERRADA: Array<String> = RegrasV3.FRASES_ENCERRADA

    @JvmField
    val FASE_ANDAMENTO: Array<String> = arrayOf(
        "a caminho do destino", "encerrar corrida",
        "finalizar corrida", "finalizar viagem",
        "encerrar viagem", "confirmar chegada",
        "chegando ao destino", "destino final",
        "passageiro a bordo", "viagem em andamento",
        "corrida em andamento", "em corrida",
    )

    @JvmField
    val FASE_ACEITA: Array<String> = arrayOf(
        "corrida aceita", "viagem aceita",
        "a caminho do passageiro", "ir ate o passageiro",
        "buscar o passageiro", "buscar passageiro",
        "iniciar corrida", "iniciar viagem",
        "aguardando passageiro", "passageiro aguardando",
        "confirmar embarque", "aguardando usuario",
        "aguardando o passageiro",
        "a caminho do local de embarque", "chegou ao local",
        "embarcando passageiro", "chegue antes de",
        "encontro com [nome]",
        "reserva aceita", "agendamento confirmado",
        "reserva confirmada",
        "solicitacoes pausadas",
        "interromper novas solicitacoes",
    )

    @JvmField
    val FASE_CANCELADA: Array<String> = RegrasV3.FRASES_CANCELADA

    @JvmField
    val TELA_IGNORADA: Array<String> = arrayOf(
        "leitor de corridas ativo",
        "monitoramento desligado",
        "esperando a proxima corrida", "corrida anotada",
        "tendencias de ganhos",
        "status da viagem compartilhado", "compartilhado com",
        "compartilhar status", "compartilhar viagem",
        "definir meu destino",
    )

    @JvmField
    val RE_VALOR: Pattern = Pattern.compile(
        "(?i)(?<![a-z])r\\s*(?:\\$|§|s|5)\\s*" +
            "(\\d{1,3}(?:\\.\\d{3})+,\\d{2}|\\d+,\\d{2}|\\d+\\.\\d{2}|\\d+)",
    )

    @JvmField
    val RE_MIN: Pattern = Pattern.compile("(?i)\\d+\\s*min\\b")

    @JvmField
    val RE_KM: Pattern = Pattern.compile("(?i)([\\d]+(?:[.,]\\d+)?)\\s*km\\b(?!\\s*/\\s*h\\b)")

    @JvmField
    val RE_MIN_KM: Pattern = Pattern.compile(
        "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b)" +
            "|\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b).*\\d+\\s*min\\b)",
    )

    private val RE_ACEITAR_RESERVA = Regex("^aceitar\\s*[•|\\-]\\s*r\\$.*")

    private val MAPA_CATEGORIAS = arrayOf(
        "99plus" to "99Plus",
        "99 plus" to "99Plus",
        "tipo de corrida plus" to "99Plus",
        "99pop" to "99Pop",
        "99 pop" to "99Pop",
        "tipo de corrida pop" to "99Pop",
        "comfort" to "Comfort",
        "uberx" to "UberX",
        "uber x" to "UberX",
        "black" to "Black",
        "entrega" to "Entrega",
    )

    private fun norm(s: String): String =
        s.lowercase(Locale.ROOT)
            .replace(Regex("[áàâã]"), "a")
            .replace(Regex("[éê]"), "e")
            .replace(Regex("[í]"), "i")
            .replace(Regex("[óôõ]"), "o")
            .replace(Regex("[ú]"), "u")
            .replace("ç", "c")
            .trim()

    private fun contem(linhasNorm: List<String>, chaves: Array<String>): Boolean =
        linhasNorm.any { l -> chaves.any { c -> l.contains(c) } }

    @JvmStatic
    fun temAceitar(linhas: List<String>?): Boolean =
        DetectorOferta.temBotaoAceitar(linhas)

    @JvmStatic
    fun sinalDeCard(linhas: List<String>): Boolean {
        if (maiorValor(linhas) > 0.0) return true
        var temMin = false
        var temKm = false
        for (l in linhas) {
            val n = norm(l)
            if ((n.contains("/km") || n.contains("por km")) && n.contains("r$")) return true
            if (RE_MIN_KM.matcher(l).find()) return true
            if (RE_MIN.matcher(l).find()) temMin = true
            if (RE_KM.matcher(l).find()) temKm = true
        }
        if (temMin && temKm) return true
        return categoriaDaTela(linhas).isNotEmpty()
    }

    @JvmStatic
    fun temMinKm(linhas: List<String>): Boolean {
        var min = false
        var km = false
        for (l in linhas) {
            if (RE_MIN_KM.matcher(l).find()) return true
            if (RE_MIN.matcher(l).find()) min = true
            if (RE_KM.matcher(l).find()) km = true
        }
        return min && km
    }

    @JvmStatic
    fun card99SemBotao(linhas: List<String>?): Boolean =
        RegrasV3.ehCard99SemBotao(linhas)

    @JvmStatic
    fun discriminadorCard(linhas: List<String>): Boolean {
        for (l in linhas) {
            val n = norm(l)
            if ((n.contains("/km") || n.contains("por km")) && n.contains("r$")) return true
            if (RE_MIN_KM.matcher(l).find()) return true
            if (n.contains("exclusivo") ||
                n.contains("radar de viagens") ||
                n.contains("opcoes de corridas") ||
                n.contains("toque para selecionar") ||
                n.contains("lista de corridas sem texto") ||
                n.contains("valor lido da tela") ||
                n.contains("nova solicitacao") ||
                n.contains("solicitacao de corrida") ||
                n.contains("viagem encontrada") ||
                n.contains("corrida encontrada") ||
                n.contains("solicitacao de agendamento") ||
                n.contains("solicitacao de reserva") ||
                n.contains("corridas agendadas") ||
                n.contains("fique online ate") ||
                n.contains("uber reserve")
            ) {
                return true
            }
        }
        return false
    }

    @JvmStatic
    fun valorSecaoUltimaViagem(linhas: List<String>): Double {
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) return 0.0
        var secao = false
        for (l in linhas) {
            val n = norm(l)
            if (n.contains("ultima viagem") ||
                n.contains("ultima corrida") ||
                n.contains("voce ganhou") ||
                n.contains("ganhos da viagem") ||
                n.contains("ganhos da corrida") ||
                n.contains("total da viagem")
            ) {
                secao = true
            } else if (n.contains("ganhos do dia") ||
                n.contains("total do dia") ||
                n.contains("ganhos de hoje") ||
                n.contains("total de hoje") ||
                n.contains("atualizando ganhos") ||
                n.contains("viagens concluidas")
            ) {
                secao = false
            }
            if (!secao) continue
            val m = RE_VALOR.matcher(l)
            while (m.find()) {
                val depois = l.substring(m.end()).trim().lowercase(Locale.ROOT)
                if (LeitorDecisoes.ehSufixoTaxa(depois)) continue
                if (RegrasV3.tokenValorExcluido(l, m.start(), m.end())) continue
                val v = parseValor(m.group(1))
                if (v > 0.0 && v <= RegrasV3.VALOR_MAX_ENCERRADA) return v
            }
        }
        return 0.0
    }

    @JvmStatic
    fun tipoOferta(linhas: List<String>): String {
        val n = linhas.map(::norm)
        for (l in n) {
            if (l.contains("solicitacao de agendamento") ||
                l.contains("nova solicitacao de agendamento") ||
                l.contains("solicitacao de reserva") ||
                l.contains("corridas agendadas") ||
                l.contains("corrida agendada") ||
                l.contains("fique online ate") ||
                l.contains("uber reserve") ||
                RE_ACEITAR_RESERVA.matches(l)
            ) {
                return "agendada"
            }
        }
        for (l in n) {
            if (l.contains("card uber sem texto exposto") ||
                l.contains("card desenhado sem texto exposto")
            ) {
                return "estrutural"
            }
        }
        for (l in n) {
            if (l == "selecionar" || l.contains("radar de viagens")) {
                return "radar"
            }
        }
        for (l in n) {
            if (l == "escolher" ||
                l.startsWith("escolher ") ||
                l.contains("opcoes de corridas") ||
                l.contains("toque para selecionar") ||
                l.contains("lista de corridas sem texto")
            ) {
                return "lista"
            }
        }
        for (l in n) {
            if ((l == "exclusivo" || l.startsWith("exclusivo ")) &&
                maiorValor(linhas) > 0.0 &&
                temMinKm(linhas)
            ) {
                return "exclusiva"
            }
        }
        return "desconhecida"
    }

    @JvmStatic
    fun classificarFaseComOlho(pacote: String?, linhas: List<String>): String {
        val fase = faseDaTela(linhas)
        val olho = OlhosV3.avaliar(
            pacote,
            linhas,
            temMinKm(linhas),
            categoriaDaTela(linhas).isNotEmpty(),
            maiorValor(linhas),
            linhas.isEmpty(),
        )
        if (olho.fase == "ignorada" && (fase == "oferta" || fase == "encerrada")) {
            return "ignorada"
        }
        if ((olho.fase == "cancelada" ||
                olho.fase == "encerrada" ||
                olho.fase == "aceita" ||
                olho.fase == "andamento") &&
            fase != "espera" &&
            fase != "embarque"
        ) {
            return olho.fase
        }
        if (olho.fase == "oferta" &&
            olho.sinalCard &&
            (fase == "sem-fase" || fase == "andamento-fraco")
        ) {
            return "oferta"
        }
        return fase
    }

    @JvmStatic
    fun faseDaTela(linhas: List<String>): String {
        val n = linhas.map(::norm)
        var aceitar = false
        var recusar = false
        var selecionar = false
        for (l in n) {
            if (DetectorOferta.ehBotaoAceitar(l)) aceitar = true
            if (l == "recusar" || l.startsWith("recusar ")) recusar = true
            if (DetectorOferta.ehBotaoSelecionar(l)) selecionar = true
        }
        if (linhas.contains(MARCADOR_OCR_CONFERIR)) return "oferta"
        if (contem(n, arrayOf("preferencias de solicitacoes")) &&
            contem(n, arrayOf("definir meu destino")) &&
            contem(n, arrayOf("status da solicitacao"))
        ) {
            return "espera"
        }
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) return "ignorada"
        if (contem(n, FASE_CANCELADA) &&
            !contem(n, arrayOf("taxa de cancelamento")) &&
            !contem(n, arrayOf("historico", "viagens anteriores", "corridas anteriores"))
        ) {
            return "cancelada"
        }
        if (contem(n, arrayOf("taxa de cancelamento")) && contem(n, FASE_CANCELADA)) {
            return "encerrada"
        }
        if (contem(n, arrayOf("ultima viagem", "ultima corrida", "voce ganhou", "como foi a viagem"))) {
            return "encerrada"
        }
        if (contem(n, arrayOf("ganho garantido", "proxima fase", "taxa de finalizacao"))) {
            return "ignorada"
        }
        if (contem(n, TELA_IGNORADA)) return "ignorada"
        if (RegrasV3.ehTelaIgnoradaSemBotao(n, aceitar || selecionar)) return "ignorada"
        if (contem(n, arrayOf("filtros de viagem")) ||
            (contem(n, arrayOf("preferencias")) && contem(n, arrayOf("aceitar dinheiro")))
        ) {
            return "sem-fase"
        }
        if (!aceitar && !selecionar) {
            for (l in n) {
                if (l.startsWith("encontro com ") ||
                    l.contains("aguardando o usuario") ||
                    l.contains("aguardando usuario") ||
                    l.contains("solicitacoes pausadas") ||
                    l.contains("interromper novas solicitacoes")
                ) {
                    return "aceita"
                }
                if (l.startsWith("destino de ")) return "andamento"
            }
        }
        if ((aceitar && recusar) ||
            (aceitar && sinalDeCard(linhas)) ||
            (maiorValor(linhas) > 0.0 &&
                sinalDeCard(linhas) &&
                temMinKm(linhas) &&
                discriminadorCard(linhas) &&
                !contem(n, FASE_ACEITA) &&
                !contem(n, FASE_ANDAMENTO) &&
                !contem(n, FASE_ENCERRADA)) ||
            card99SemBotao(linhas) ||
            selecionar ||
            contem(
                n,
                arrayOf(
                    "nova solicitacao",
                    "solicitacao de corrida",
                    "viagem encontrada",
                    "corrida encontrada",
                    "radar de viagens",
                    "opcoes de corridas",
                    "toque para selecionar",
                    "lista de corridas sem texto",
                    "card uber sem texto exposto",
                    "card desenhado sem texto exposto",
                    "valor lido da tela",
                    "solicitacao de agendamento",
                    "nova solicitacao de agendamento",
                    "solicitacao de reserva",
                    "corridas agendadas",
                    "fique online ate",
                    "uber reserve",
                ),
            )
        ) {
            return "oferta"
        }
        if (contem(n, FASE_ENCERRADA)) return "encerrada"
        if (contem(n, FASE_ANDAMENTO)) return "andamento"
        if (n.any { it.startsWith("destino de ") }) return "andamento"
        if (n.any { it == "finalizar" || it == "encerrar" }) return "andamento"
        if (contem(n, FASE_ACEITA)) return "aceita"
        if (contem(n, arrayOf("km/h", "a gravacao inicia", "pode gravar por seguranca", "gravacao por seguranca"))) {
            return "andamento-fraco"
        }
        if (n.any {
                it == "cheguei" ||
                    it.startsWith("cheguei ") ||
                    it.contains("embarcando passageiro") ||
                    it.startsWith("encontro com ") ||
                    it.contains("chegue antes de")
            }
        ) {
            return "embarque"
        }
        if (n.any {
                it == "iniciar" ||
                    it.startsWith("iniciar uber") ||
                    it.startsWith("iniciar comfort") ||
                    it.startsWith("iniciar 99")
            }
        ) {
            return "aceita"
        }
        return "sem-fase"
    }

    @JvmStatic
    fun maiorValor(linhas: List<String>?): Double =
        RegrasV3.maiorValorPrincipal(linhas)

    @JvmStatic
    fun parseValor(bruto: String): Double = try {
        var t = bruto.trim()
        if (t.contains(",")) {
            t = t.replace(".", "").replace(",", ".")
        }
        t.toDouble()
    } catch (_: Exception) {
        0.0
    }

    @JvmStatic
    fun categoriaDaTela(linhas: List<String>): String {
        for (l in linhas) {
            val n = norm(l)
            for ((chave, nome) in MAPA_CATEGORIAS) {
                val conhecida = RegrasV3.contemQualquer(n, RegrasV3.CATEGORIAS_UBER) ||
                    RegrasV3.contemQualquer(n, RegrasV3.CATEGORIAS_99)
                if (conhecida && n.contains(chave)) return nome
            }
        }
        return ""
    }
}
