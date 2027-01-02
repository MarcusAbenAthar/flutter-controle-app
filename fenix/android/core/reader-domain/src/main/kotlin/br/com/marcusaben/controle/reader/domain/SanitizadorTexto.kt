package br.com.marcusaben.controle.reader.domain

import java.util.regex.Pattern
import kotlin.math.max
import kotlin.math.min

/**
 * Filtro de interesse e máscara de privacidade de saída.
 * Nome e endereço completo nunca atravessam para fila/log/registro.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object SanitizadorTexto {

    private val RE_NUMERO_ENDERECO: Pattern = Pattern.compile(",\\s+\\d{1,6}\\b|,\\d{3,6}\\b")
    private val RE_NUMERO_FIM: Pattern = Pattern.compile(",\\s+\\d{1,6}\\s*$")
    private val RE_SN_VIRGULA: Pattern = Pattern.compile("(?i),\\s*s/n\\b")
    private val RE_NOME: Pattern = Pattern.compile("^[A-ZÀ-Ú][a-zà-ú]+( [A-ZÀ-Ú][a-zà-ú]+){1,2}$")
    private val RE_MIN: Pattern = Pattern.compile("(?i)\\d+\\s*min\\b")
    private val RE_SINAL_CORRIDA: Pattern =
        Pattern.compile("(?i)(r\\s*(?:\\$|§|s|5)\\s*\\d|\\d+(?:[.,]\\d+)?\\s*(?:km|min)\\b)")
    private val RE_SINAL_CORRIDA_RESTO: Pattern =
        Pattern.compile("(?i)(r\\s*(?:\\$|§|s|5)\\s*\\d.*|\\d+(?:[.,]\\d+)?\\s*(?:km|min)\\b.*)")
    private val RE_RUA_DEPOIS: Pattern =
        Pattern.compile("(?i)\\b(rua|avenida|av\\.|rodovia|estrada|alameda|travessa)\\b")
    private val RE_ROTULO_ENDERECO: Pattern =
        Pattern.compile("(?i)^(saida|embarque|destino|coleta|entrega)\\s*:")
    private val RE_DECIMAL_SOLTO: Pattern = Pattern.compile("^\\+?(\\d{1,3})[.,](\\d{2})$")
    private val RE_SIMBOLO_SOLTO: Pattern = Pattern.compile("(?i)^r\\s*(?:\\$|§|s|5)?$")
    private val RE_LOCAL_VALIDADO = Regex("^[^,]+,\\s*[^,]+ - [A-Z]{2}$")
    private val RE_WHITESPACE = Regex("\\s+")
    private val RE_TRAIL_SEP = Regex("[\\s,•|\\-]+$")

    private val RE_MASK_DESTINO =
        Regex("(?i)^(destino|embarque|coleta|entrega)\\s+de\\s+.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)")
    private val RE_MASK_ENCONTRO =
        Regex("(?i)^(encontro)\\s+com\\s+.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)")
    private val RE_MASK_COMPARTILHADO =
        Regex("(?i)(compartilhad[oa] com)\\s+.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)")
    private val RE_MASK_PASSAGEIRO =
        Regex("(?i)^passageiro\\s*:\\s*.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)")

    private val RE_INTERESSE: Pattern = Pattern.compile(
        "(?i)(r\\$|\\br[§s5]\\s*\\d|\\bkm\\b|\\bmin\\b|parada|aceitar|recusar|" +
            "a caminho|embarque|destino|passageiro|corrida|viagem|" +
            "conclu[ií]da|finaliz|encerrar|iniciar|cheguei|chegando|" +
            "ganho|recebid|coleta|entrega|solicita|tarifa|pre[çc]o|" +
            "total|aguardando|confirmar|resumo|avalie|obrigado|" +
            "solicita[çc][õo]es pausadas|interromper|comfort|uberx|" +
            "99pop|99plus|[úu]ltima viagem|atualizando ganhos|" +
            "como foi a viagem|destino de|" +
            "corrida aceita|viagem aceita|km/h|grava|encontro com|" +
            "selecionar|escolher|radar de viagens|" +
            "embarcando passageiro|chegue antes de|" +
            "detalhes da corrida|seus ganhos|duracao|distancia|" +
            "op[çc][õo]es de corridas|definir meu destino|" +
            "prefer[êe]ncias de solicita[çc][õo]es|status da solicita[çc][ãa]o|" +
            "pico de ganhos|pre[çc]o din[âa]mico|conclua|ganhe|" +
            "reserva|agendada|agendamento|fique online|cancelad|" +
            "verificado|★)",
    )

    @JvmStatic
    fun adicionarBruta(texto: CharSequence?, linhas: MutableList<String>) {
        if (texto == null) return
        val linha = texto.toString().trim().replace(RE_WHITESPACE, " ")
        if (linha.isEmpty() || linha.length > 500) return
        if (linha !in linhas) linhas.add(linha)
    }

    @JvmStatic
    fun linhaComSinalCorrida(linha: String): Boolean =
        ClassificadorFase.RE_VALOR.matcher(linha).find() ||
            ClassificadorFase.RE_KM.matcher(linha).find() ||
            RE_MIN.matcher(linha).find()

    @JvmStatic
    fun sanitizarComposta(linha: String): String {
        var saida = linha
        val sinal = RE_SINAL_CORRIDA.matcher(saida)
        if (LocalizacaoTexto.RE_RUA.matcher(saida).find() && sinal.find() && sinal.start() > 0) {
            saida = saida.substring(sinal.start()).trim()
        }
        val rua = RE_RUA_DEPOIS.matcher(saida)
        if (rua.find() && rua.start() > 0 && linhaComSinalCorrida(saida.substring(0, rua.start()))) {
            saida = saida.substring(0, rua.start()).replace(RE_TRAIL_SEP, "").trim()
        }
        if (RE_ROTULO_ENDERECO.matcher(saida).find()) {
            val s2 = RE_SINAL_CORRIDA_RESTO.matcher(saida)
            if (s2.find()) saida = s2.group(1).trim()
        }
        return saida
    }

    @JvmStatic
    @JvmOverloads
    fun adicionarSaida(
        texto: CharSequence?,
        linhas: MutableList<String>,
        ocr: Boolean = false,
    ) {
        if (texto == null) return
        var linha = texto.toString().trim().replace(RE_WHITESPACE, " ")
        if (linha.isEmpty()) return
        var sinalCorrida = linhaComSinalCorrida(linha)
        if (linha.length > 140) {
            if (!sinalCorrida) return
            val sinal = RE_SINAL_CORRIDA.matcher(linha)
            if (!sinal.find()) return
            val ini = max(0, sinal.start() - 40)
            val fim = min(linha.length, sinal.start() + 100)
            linha = linha.substring(ini, fim).trim()
            sinalCorrida = linhaComSinalCorrida(linha)
        }
        linha = linha.replace(RE_MASK_DESTINO, "$1 de [nome]")
        linha = linha.replace(RE_MASK_ENCONTRO, "$1 com [nome]")
        linha = linha.replace(RE_MASK_COMPARTILHADO, "$1 [nome]")
        linha = linha.replace(RE_MASK_PASSAGEIRO, "Passageiro: [nome]")
        sinalCorrida = linhaComSinalCorrida(linha)

        var localValidado = RE_LOCAL_VALIDADO.matches(linha)
        val virgulas = linha.count { it == ',' }
        val ln = MetricasTexto.norm(linha)
        val pareceEndereco = LocalizacaoTexto.RE_RUA.matcher(linha).find() ||
            RE_NUMERO_ENDERECO.matcher(linha).find() ||
            RE_SN_VIRGULA.matcher(linha).find() ||
            (virgulas >= 2 && !ln.contains("r$") && !ln.contains("km") && !ln.contains("min"))
        if (!localValidado && pareceEndereco) {
            if (!sinalCorrida) return
            linha = sanitizarComposta(linha)
            if (linha.isEmpty() || !linhaComSinalCorrida(linha)) return
            if (LocalizacaoTexto.RE_RUA.matcher(linha).find() ||
                RE_NUMERO_FIM.matcher(linha).find()
            ) {
                return
            }
            localValidado = RE_LOCAL_VALIDADO.matches(linha)
        }
        if (!RE_INTERESSE.matcher(linha).find()) {
            val parcialMonetario = ocr && (
                RE_SIMBOLO_SOLTO.matcher(linha).matches() ||
                    RE_DECIMAL_SOLTO.matcher(linha).matches()
                )
            if (!localValidado && !parcialMonetario) return
        }
        if (RE_NOME.matcher(linha).matches() && !RE_INTERESSE.matcher(linha).find()) return
        if (linha !in linhas) linhas.add(linha)
    }

    @JvmStatic
    @JvmOverloads
    fun linhasParaSaida(brutas: List<String>, fase: String? = null): List<String> {
        val saida = ArrayList<String>()
        val ocr = "Valor lido da tela" in brutas
        if (ocr) saida.add("Valor lido da tela")
        val contextoCorrida = fase != null &&
            fase != "sem-fase" &&
            fase != "ignorada" &&
            fase != "espera" &&
            fase != "andamento-fraco"
        for (l in brutas) {
            if (l == "Valor lido da tela") continue
            if (l == ClassificadorFase.MARCADOR_OCR_CONFERIR ||
                l == "Lista de corridas sem texto exposto" ||
                l == "Card Uber sem texto exposto" ||
                l == "Card desenhado sem texto exposto"
            ) {
                if (l !in saida) saida.add(l)
                continue
            }
            adicionarSaida(l, saida, ocr)
            val local = LocalizacaoTexto.extrairLocalTrecho(l, contextoCorrida)
            if (local != null && local !in saida) {
                saida.add(local)
            }
        }
        return saida
    }
}
