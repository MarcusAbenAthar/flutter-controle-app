package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import java.util.regex.Pattern

/**
 * Decisões puras do leitor (reauditoria GPT 30/12).
 * Kotlin/JVM puro (zero dependência de Android).
 */
object LeitorDecisoes {

    private val RE_MIN: Pattern = Pattern.compile("(?i)\\d+\\s*min\\b")
    private val RE_KM: Pattern = Pattern.compile("(?i)[\\d]+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b)")
    private val RE_MIN_KM: Pattern = Pattern.compile(
        "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b)" +
            "|\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b).*\\d+\\s*min\\b)",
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

    @JvmStatic
    fun capturaPodeSerReutilizada(
        aberta: Boolean,
        mesmoPacote: Boolean,
        mesmaAssinatura: Boolean,
        idadeMs: Long,
        janelaMs: Long,
        aceiteMs: Long,
        encerradaMs: Long,
        canceladaMs: Long,
    ): Boolean = aberta &&
        mesmoPacote &&
        mesmaAssinatura &&
        idadeMs >= 0L &&
        idadeMs < janelaMs &&
        aceiteMs <= 0L &&
        encerradaMs <= 0L &&
        canceladaMs <= 0L

    @JvmStatic
    fun uberPrecisaComplementoOcr(
        uber: Boolean,
        valorProvadoNaArvore: Boolean,
        temCategoria: Boolean,
        temDuasPernasKm: Boolean,
        temDoisTempos: Boolean,
        temOrigemEDestino: Boolean,
    ): Boolean = uber &&
        valorProvadoNaArvore &&
        (!temCategoria || !temDuasPernasKm || !temDoisTempos || !temOrigemEDestino)

    @JvmStatic
    @JvmOverloads
    fun projecaoAprovada(
        capturaExiste: Boolean,
        mesmoPacote: Boolean,
        aberta: Boolean,
        motivoFechamento: String?,
        capturaMs: Long,
        quandoMs: Long,
        janelaMs: Long,
        aceiteMs: Long = 0L,
        exclusivaProvada: Boolean = false,
    ): Boolean {
        if (!capturaExiste || !mesmoPacote) return false
        if (aceiteMs <= 0L || aceiteMs < capturaMs) return false
        if (!exclusivaProvada) return false
        if (quandoMs - capturaMs > janelaMs || capturaMs - quandoMs > 5000L) return false
        if (aberta) return true
        val m = motivoFechamento ?: ""
        return m == "consumida-ocr" ||
            m == "graca-pos-aceite" ||
            m == "captura-vazia" ||
            m == "captura-preta" ||
            m == "captura-indisponivel" ||
            m.startsWith("ocr-") ||
            m == "segundo-plano" ||
            m == "overlay-sem-recorte"
    }

    @JvmStatic
    fun decisaoDartAprovada(captureId: String?, cycleId: String?, aceiteMs: Long): Boolean =
        aceiteMs > 0L && cycleIdReal(cycleId, captureId)

    @JvmStatic
    fun cycleIdReal(cycleId: String?, captureId: String?): Boolean =
        !cycleId.isNullOrBlank() &&
            !captureId.isNullOrEmpty() &&
            cycleId != captureId

    @JvmStatic
    fun alternativaEstruturalAprovada(
        fase: String?,
        nos: Long,
        nosComTexto: Long,
        maiorAreaSemTextoPct: Long,
        pacoteUber: Boolean,
        janelaAplicacao: Boolean,
        janelaAtiva: Boolean,
        mesmoPacote: Boolean,
        valorArvore: Double,
        faseAnterior: String?,
        assinaturaNova: Boolean,
        semCardAteMs: Long,
        agoraMs: Long,
        ultimaAlternativaMs: Long,
    ): Boolean {
        val desenhadaSemTexto = nosComTexto <= 2L && maiorAreaSemTextoPct >= 35L && nos >= 3L
        return fase == "sem-fase" &&
            desenhadaSemTexto &&
            !pacoteUber &&
            janelaAplicacao &&
            janelaAtiva &&
            mesmoPacote &&
            valorArvore <= 0.0 &&
            (faseAnterior == null ||
                faseAnterior == "espera" ||
                faseAnterior == "oferta" ||
                faseAnterior == "sem-fase") &&
            assinaturaNova &&
            (semCardAteMs <= 0L || agoraMs >= semCardAteMs) &&
            agoraMs - ultimaAlternativaMs >= 20_000L
    }

    @JvmStatic
    fun ocrAlternativaAprovada(linhas: List<String>?, valor: Double): Boolean {
        if (valor <= 0.0 || linhas == null) return false
        var min = false
        var km = false
        var reaisKm = false
        var marcador = false
        var selo = false
        for (l in linhas) {
            if (RE_MIN_KM.matcher(l).find()) {
                min = true
                km = true
            }
            if (RE_MIN.matcher(l).find()) min = true
            if (RE_KM.matcher(l).find()) km = true
            val n = norm(l)
            if ((n.contains("/km") || n.contains("por km")) && n.contains("r$")) {
                reaisKm = true
            }
            if (n == "escolher" ||
                n.startsWith("escolher ") ||
                n == "selecionar" ||
                n.contains("radar de viagens") ||
                n.contains("opcoes de corridas") ||
                n.contains("toque para selecionar")
            ) {
                marcador = true
            }
            if (n == "exclusivo" || n.startsWith("exclusivo ")) {
                selo = true
            }
        }
        return min && km && (reaisKm || marcador || selo)
    }

    @JvmStatic
    fun ocrCandidatoConferir(valor: Double, temKm: Boolean, temTempo: Boolean): Boolean =
        valor in 3.0..600.0 && (temKm || temTempo)

    @JvmStatic
    fun ehSufixoTaxa(depoisNorm: String?): Boolean =
        RegrasV3.ehSufixoTaxaOuParcela(depoisNorm)

    @JvmStatic
    fun linhaValorExcluida(normTexto: String?): Boolean {
        if (normTexto == null) return true
        val n = RegrasV3.norm(normTexto)
        return RegrasV3.linhaExcluidaCardOferta(n) ||
            n.contains("taxa") ||
            n.contains("espera")
    }
}
