package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern

/**
 * Allowlist técnica e mascaramento estrito do depurador.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object DepuradorTecnico {

    private val VOCABULARIO_DEPURADOR = arrayOf(
        "aceitar", "recusar", "selecionar", "escolher",
        "radar de viagens", "opcoes de corridas",
        "toque para selecionar", "nova solicitacao",
        "solicitacao de corrida", "viagem encontrada",
        "corrida encontrada", "corrida aceita",
        "viagem aceita", "embarcando passageiro",
        "chegue antes de", "cheguei", "iniciar",
        "finalizar", "encerrar", "a caminho do passageiro",
        "a caminho do destino", "aguardando passageiro",
        "aguardando o passageiro", "aguardando usuario",
        "aguardando o usuario", "passageiro a bordo",
        "solicitacoes pausadas",
        "interromper novas solicitacoes",
        "corrida concluida", "viagem concluida",
        "corrida finalizada", "viagem finalizada",
        "corrida encerrada", "viagem encerrada",
        "voce ganhou", "ultima viagem", "ultima corrida",
        "ganhos da viagem", "ganhos da corrida",
        "total da viagem", "seus ganhos",
        "atualizando ganhos", "como foi a viagem",
        "detalhes da corrida", "detalhes da viagem",
        "solicitacao de agendamento",
        "solicitacao de reserva", "corridas agendadas",
        "corrida agendada", "reserva aceita",
        "agendamento confirmado", "fique online ate",
        "uber reserve", "exclusivo",
        "comfort", "uberx", "uber x", "99pop", "99 pop",
        "99plus", "99 plus", "black", "entrega",
        "lista de corridas sem texto exposto",
        "card uber sem texto exposto",
        "card desenhado sem texto exposto",
        "valor lido da tela", "km/h",
    )

    private val RE_RUA: Pattern = Pattern.compile(
        "(?i)(\\b(rua|avenida|av\\.|rodovia|estrada|alameda|travessa)\\b" +
            "|^(r\\.|rod\\.|av\\.)\\s" +
            "|^(sa[ií]da|embarque|destino|coleta|entrega)\\s*:\\s*\\S)",
    )

    private val RE_NUMERO_ENDERECO: Pattern =
        Pattern.compile(",\\s+\\d{1,6}\\b|,\\d{3,6}\\b")

    private val RE_NOME: Pattern =
        Pattern.compile("^[A-ZÀ-Ú][a-zà-ú]+( [A-ZÀ-Ú][a-zà-ú]+){1,2}$")

    private val RE_FRAGMENTO_ENDERECO: Pattern = Pattern.compile(
        "^\\d{1,6}\\s*[-,/]" +
            "|\\b(apto|apartamento|bloco|casa|lote|quadra|sala|andar|numero)\\s*\\w+" +
            "|\\bs/n\\b",
    )

    private val RE_TELEFONE_CEP: Pattern = Pattern.compile(
        "\\d{5}-\\d{3}" +
            "|(?:\\+?55\\s*)?(?:\\(?\\d{2}\\)?\\s*)?9\\d{4}[-\\s]\\d{4}" +
            "|\\d{8,}",
    )

    private val RE_NOTA_VIAGENS = Regex(".*\\b\\d[.,]\\d{1,2}\\s*\\(.*viagens.*")
    private val RE_WHITESPACE = Regex("\\s+")
    private val RE_LEADING_SEP = Regex("^[•\\-|:]+\\s*")
    private val RE_RESTO_TECNICO = run {
        val valor = "[+\\-]?r\\$\\s*" +
            "(?:\\d{1,3}(?:\\.\\d{3})+,\\d{2}|\\d{1,4},\\d{2}|\\d{1,4}\\.\\d{2}|\\d{1,4})" +
            "(?:\\s*(?:/km|por km|/min|por min))?"
        val unidade = "\\d{1,4}(?:[.,]\\d{1,3})?\\s*(?:km|min|h|s|%)"
        val minKm = "\\d{1,3}\\s*min\\s*\\(\\d{1,4}(?:[.,]\\d{1,3})?\\s*km\\)"
        val relogio = "\\d{1,2}:\\d{2}"
        val token = "(?:$valor|$minKm|$unidade|$relogio)"
        Regex("$token(?:\\s+$token)*")
    }

    private fun norm(s: String): String =
        s.lowercase(Locale.ROOT)
            .replace(Regex("[áàâã]"), "a")
            .replace(Regex("[éê]"), "e")
            .replace(Regex("[í]"), "i")
            .replace(Regex("[óôõ]"), "o")
            .replace(Regex("[ú]"), "u")
            .replace("ç", "c")
            .trim()

    @JvmStatic
    fun restoTecnicoDepurador(resto: String): Boolean =
        RE_RESTO_TECNICO.matches(resto)

    @JvmStatic
    fun textoTecnicoDepurador(bruto: String?): String {
        if (bruto == null) return ""
        val t = bruto.trim().replace(RE_WHITESPACE, " ")
        if (t.isEmpty()) return ""
        val n = norm(t)
        if (n.startsWith("encontro com ")) return "Encontro com [nome]"
        if (n.startsWith("destino de ")) return "Destino de [nome]"
        if (t.contains("★") || n.contains("avaliacao") || RE_NOTA_VIAGENS.matches(n)) {
            return "[nota omitida]"
        }
        if (RE_RUA.matcher(t).find() ||
            RE_NUMERO_ENDERECO.matcher(t).find() ||
            RE_FRAGMENTO_ENDERECO.matcher(n).find() ||
            RE_TELEFONE_CEP.matcher(t).find()
        ) {
            return "[endereco omitido len=${t.length}]"
        }
        for (v in VOCABULARIO_DEPURADOR) {
            if (n == v || n.startsWith("$v ") || n.startsWith("$v •") || n.startsWith("$v -")) {
                val resto = n.substring(v.length).trim().replace(RE_LEADING_SEP, "")
                if (resto.isEmpty() || restoTecnicoDepurador(resto)) {
                    return if (t.length <= 80) t else t.substring(0, 80)
                }
                return v
            }
        }
        if (t.length <= 40 && restoTecnicoDepurador(n)) return t
        if (ClassificadorFase.RE_VALOR.matcher(t).find() &&
            ClassificadorFase.temMinKm(listOf(t)) &&
            t.length <= 60 &&
            !RE_NOME.matcher(t).matches()
        ) {
            return buildString {
                val mv = ClassificadorFase.RE_VALOR.matcher(t)
                while (mv.find()) append("R$ ").append(mv.group(1)).append(' ')
                val mk = ClassificadorFase.RE_KM.matcher(t)
                while (mk.find()) append(mk.group(1)).append(" km ")
                val mm = ClassificadorFase.RE_MIN.matcher(t)
                while (mm.find()) append(mm.group()).append(' ')
            }.trim()
        }
        var digitos = 0
        for (c in t) {
            if (c.isDigit()) digitos++
        }
        return "[texto omitido len=${t.length} digitos=$digitos]"
    }
}
