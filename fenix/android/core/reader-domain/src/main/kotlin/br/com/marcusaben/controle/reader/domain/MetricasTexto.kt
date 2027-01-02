package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern
import kotlin.math.abs

/**
 * Métricas numéricas, formatação BRL e assinatura estável de card.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object MetricasTexto {

    private val RE_MIN: Pattern = Pattern.compile("(?i)\\d+\\s*min\\b")
    private val RE_MIN_CAP: Pattern = Pattern.compile("(?i)(\\d+)\\s*min\\b")
    private val RE_CLOCK = Regex("\\b\\d{1,2}:\\d{2}\\b")
    private val RE_SEGUNDOS = Regex("\\b\\d+\\s*(s|seg|segundos)\\b")
    private val RE_EXPIRA = Regex("\\b(expira|restam?|faltam?)\\s*(em\\s*)?\\d*\\b")
    private val RE_ONLY_DIGITS = Regex("\\d+")

    @JvmStatic
    fun norm(s: String?): String {
        if (s == null) return ""
        return s.lowercase(Locale.ROOT)
            .replace(Regex("[áàâã]"), "a")
            .replace(Regex("[éê]"), "e")
            .replace(Regex("[í]"), "i")
            .replace(Regex("[óôõ]"), "o")
            .replace(Regex("[ú]"), "u")
            .replace("ç", "c")
            .trim()
    }

    @JvmStatic
    fun contem(linhasNorm: List<String>, chaves: Array<String>): Boolean =
        linhasNorm.any { l -> chaves.any { c -> l.contains(c) } }

    @JvmStatic
    fun maiorKm(linhas: List<String>): Double {
        var maior = 0.0
        for (l in linhas) {
            val m = ClassificadorFase.RE_KM.matcher(l)
            while (m.find()) {
                if (l.substring(m.end()).startsWith("/h")) continue
                try {
                    val v = m.group(1).replace(',', '.').toDouble()
                    if (v > 0.0 && v <= 500.0 && v > maior) maior = v
                } catch (_: Exception) {
                }
            }
        }
        return maior
    }

    @JvmStatic
    fun quantidadeLinhasComKm(linhas: List<String>): Int {
        val encontradas = HashSet<String>()
        for (linha in linhas) {
            val m = ClassificadorFase.RE_KM.matcher(linha)
            if (m.find() && !linha.substring(m.end()).startsWith("/h")) {
                encontradas.add(norm(linha))
            }
        }
        return encontradas.size
    }

    @JvmStatic
    fun quantidadeLinhasComTempo(linhas: List<String>): Int {
        val encontradas = HashSet<String>()
        for (linha in linhas) {
            if (RE_MIN.matcher(linha).find()) encontradas.add(norm(linha))
        }
        return encontradas.size
    }

    @JvmStatic
    fun kmDoCard(linhas: List<String>): Double {
        val pernas = ArrayList<Double>()
        for (l in linhas) {
            val m = ClassificadorFase.RE_KM.matcher(l)
            while (m.find()) {
                if (l.substring(m.end()).startsWith("/h")) continue
                try {
                    val v = m.group(1).replace(',', '.').toDouble()
                    if (v <= 0.0 || v > 500.0) continue
                    val repetida = pernas.any { abs(it - v) < 0.05 }
                    if (!repetida && pernas.size < 2) pernas.add(v)
                } catch (_: Exception) {
                }
            }
        }
        return pernas.sum()
    }

    @JvmStatic
    fun tempoTotalDoCard(linhas: List<String>): Int {
        val tempos = ArrayList<Int>()
        for (l in linhas) {
            val m = RE_MIN_CAP.matcher(l)
            while (m.find() && tempos.size < 2) {
                try {
                    val v = m.group(1).toInt()
                    if (v in 1..360) tempos.add(v)
                } catch (_: Exception) {
                }
            }
        }
        return tempos.sum()
    }

    @JvmStatic
    fun brl(v: Double): String =
        String.format(Locale.forLanguageTag("pt-BR"), "R$ %.2f", v).replace(".", ",")

    /**
     * Assinatura estável da aparição (contagem regressiva ignorada).
     * [boundsKey] opcional no formato "left,top,widthxheight".
     */
    @JvmStatic
    @JvmOverloads
    fun assinaturaCard(
        pacote: String,
        linhas: List<String>,
        boundsKey: String? = null,
    ): String {
        val b = StringBuilder(pacote)
        if (!boundsKey.isNullOrEmpty()) {
            b.append("|b=").append(boundsKey)
        }
        for (l in linhas) {
            val n = norm(l)
                .replace(RE_CLOCK, "")
                .replace(RE_SEGUNDOS, "")
                .replace(RE_EXPIRA, "")
                .trim()
            if (n.isEmpty() || RE_ONLY_DIGITS.matches(n)) continue
            b.append('|').append(n)
        }
        val built = b.toString()
        return "${Integer.toHexString(built.hashCode())}-${built.length}"
    }
}
