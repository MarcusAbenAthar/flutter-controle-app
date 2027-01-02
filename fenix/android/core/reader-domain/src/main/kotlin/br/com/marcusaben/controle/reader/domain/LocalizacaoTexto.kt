package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern

/**
 * Extração segura de bairro/cidade/UF e papel de localização.
 * Nunca retorna nome de passageiro nem endereço completo (rua/número).
 * Kotlin/JVM puro (zero dependência de Android).
 */
object LocalizacaoTexto {

    @JvmField
    val UFS: Set<String> = setOf(
        "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES",
        "GO", "MA", "MT", "MS", "MG", "PA", "PB", "PR",
        "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC",
        "SP", "SE", "TO",
    )

    @JvmField
    val UF_POR_NOME: Map<String, String> = mapOf(
        "acre" to "AC", "alagoas" to "AL", "amapa" to "AP",
        "amazonas" to "AM", "bahia" to "BA", "ceara" to "CE",
        "distrito federal" to "DF", "espirito santo" to "ES",
        "goias" to "GO", "maranhao" to "MA",
        "mato grosso" to "MT", "mato grosso do sul" to "MS",
        "minas gerais" to "MG", "para" to "PA",
        "paraiba" to "PB", "parana" to "PR",
        "pernambuco" to "PE", "piaui" to "PI",
        "rio de janeiro" to "RJ",
        "rio grande do norte" to "RN",
        "rio grande do sul" to "RS", "rondonia" to "RO",
        "roraima" to "RR", "santa catarina" to "SC",
        "sao paulo" to "SP", "sergipe" to "SE",
        "tocantins" to "TO",
    )

    internal val RE_RUA: Pattern = Pattern.compile(
        "(?i)(\\b(rua|avenida|av\\.|rodovia|estrada|alameda|travessa)\\b" +
            "|^(r\\.|rod\\.|av\\.)\\s" +
            "|^(sa[ií]da|embarque|destino|coleta|entrega)\\s*:\\s*\\S)",
    )

    private val RE_CEP_FIM = Regex("[,\\s-]*\\d{5}-\\d{3}\\s*$")
    private val RE_BRASIL_FIM = Regex("(?i)[,\\s-]+brasil\\s*$")
    private val RE_PREFIXO_SEP = Regex("^.*[-•|]\\s*")
    private val RE_SUFIXO_SEP = Regex("\\s*[-•|].*$")
    private val RE_PREFIXO_VIRGULA = Regex("^.*,\\s*")
    private val RE_WHITESPACE = Regex("\\s+")
    private val RE_DIGITO = Regex(".*\\d.*")
    private val RE_3_DIGITOS: Pattern = Pattern.compile("\\d{3,}")
    private val RE_SEM_UF: Pattern = Pattern.compile("([^,;|]{2,40}),\\s*([^,;|]{2,40})$")
    private val RE_SO_BAIRRO: Pattern = Pattern.compile("\\d\\s*-\\s*([^,;|]{2,40})$")
    private val RE_SEP_HIFEN = Regex("\\s+-\\s+")

    private val PADROES_UF = arrayOf(
        Pattern.compile("([^,;|]{2,60}),\\s*([^,;|]{2,60})\\s*[-/]\\s*([A-Za-z]{2})\\b"),
        Pattern.compile("([^,;|]{2,60})\\s+-\\s+([^,;|]{2,60})/([A-Za-z]{2})\\b"),
    )

    private val PALAVRAS_PARADA = arrayOf(
        "chegou a parada", "chegou na parada",
        "chegou ao local da parada", "confirmar parada",
        "aguardando na parada", "parada concluida",
    )

    private val PALAVRAS_EMBARQUE = arrayOf(
        "cheguei", "aguardando passageiro",
        "aguardando o passageiro", "aguardando usuario",
        "aguardando o usuario", "confirmar embarque",
        "chegou ao local", "embarcando passageiro",
        "encontro com ",
    )

    private val PALAVRAS_DESTINO = arrayOf(
        "voce ganhou", "como foi a viagem",
        "corrida finalizada", "viagem finalizada",
        "corrida concluida", "viagem concluida",
        "corrida encerrada", "viagem encerrada",
        "avalie o passageiro", "obrigado por dirigir",
    )

    @JvmStatic
    @JvmOverloads
    fun extrairLocalTrecho(linha: String, contextoCorrida: Boolean = false): String? {
        val limpa = linha.trim()
            .replace(RE_CEP_FIM, "")
            .replace(RE_BRASIL_FIM, "")
            .trim()
        for (padrao in PADROES_UF) {
            val m = padrao.matcher(limpa)
            var achado: String? = null
            while (m.find()) {
                val bairro = m.group(1).trim().replace(RE_PREFIXO_SEP, "").trim()
                val cidade = m.group(2).trim()
                val uf = m.group(3).uppercase(Locale.ROOT)
                if (uf !in UFS || !localPlausivel(bairro) || !localPlausivel(cidade)) {
                    continue
                }
                achado = "$bairro, $cidade - $uf"
            }
            if (achado != null) return achado
        }
        val caraEndereco = RE_RUA.matcher(limpa).find() ||
            RE_DIGITO.matches(limpa) ||
            limpa.lowercase(Locale.ROOT).contains("s/n")
        if (caraEndereco || contextoCorrida) {
            val semUf = RE_SEM_UF.matcher(limpa)
            if (semUf.find()) {
                val bairro = semUf.group(1).trim().replace(RE_PREFIXO_SEP, "").trim()
                val cidade = semUf.group(2).trim().replace(RE_SUFIXO_SEP, "").trim()
                val linhaSeca = semUf.start() == 0 && limpa.length <= 60
                if ((caraEndereco || linhaSeca) && localPlausivel(bairro) && localPlausivel(cidade)) {
                    return "Local: $bairro, $cidade"
                }
            }
        }
        if (!caraEndereco) return null
        val trechos = limpa.split(RE_SEP_HIFEN)
        if (trechos.size >= 3) {
            val bairro = trechos[trechos.size - 2].trim().replace(RE_PREFIXO_VIRGULA, "").trim()
            val cidade = trechos[trechos.size - 1].trim()
            if (localPlausivel(bairro) && localPlausivel(cidade)) {
                return "Local: $bairro, $cidade"
            }
        }
        val soBairro = RE_SO_BAIRRO.matcher(limpa)
        if (soBairro.find()) {
            val bairro = soBairro.group(1).trim()
            if (localPlausivel(bairro)) return "Local: $bairro"
        }
        return null
    }

    @JvmStatic
    fun localPlausivel(trecho: String): Boolean {
        val t = trecho.trim()
        if (t.isEmpty() || t.split(RE_WHITESPACE).size > 5) return false
        if (!t[0].isLetter()) return false
        if (RE_3_DIGITOS.matcher(t).find()) return false
        if (RE_RUA.matcher(t).find()) return false
        val l = " ${MetricasTexto.norm(t)} "
        return !l.contains(" aceitar ") &&
            !l.contains(" cancelar ") &&
            !l.contains(" corrida ") &&
            !l.contains(" passageiro ") &&
            !l.contains(" parada ") &&
            !l.contains(" destino ") &&
            !l.contains(" embarque ") &&
            !l.contains(" min ") &&
            !l.contains(" km ") &&
            !l.contains(" hoje ") &&
            !l.contains(" amanha ") &&
            !l.contains(" ontem ") &&
            !l.contains(" agora ") &&
            !l.contains(" mais tarde ")
    }

    @JvmStatic
    fun papelLocalizacao(linhas: List<String>, fase: String?): String? {
        val n = linhas.map(MetricasTexto::norm)
        if (MetricasTexto.contem(n, PALAVRAS_PARADA)) return "parada"
        if (MetricasTexto.contem(n, PALAVRAS_EMBARQUE)) return "embarque"
        if (fase == "encerrada" && MetricasTexto.contem(n, PALAVRAS_DESTINO)) {
            return "destino"
        }
        return null
    }
}
