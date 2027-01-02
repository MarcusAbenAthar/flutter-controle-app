package br.com.marcusaben.controle.reader.domain

import java.util.Locale

/**
 * Motor V3 — dois olhos explicitamente separados (Uber e 99),
 * sem contaminação cruzada.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object OlhosV3 {

    enum class App {
        UBER,
        NOVENTA_E_NOVE,
        DESCONHECIDO,
    }

    data class LeituraOlho(
        @JvmField val app: App,
        @JvmField val fase: String,
        @JvmField val tipoOferta: String,
        @JvmField val sinalCard: Boolean,
        @JvmField val temBotaoOferta: Boolean,
        @JvmField val precisaOcr: Boolean,
        @JvmField val motivo: String,
    )

    private val RE_ACEITAR_RESERVA = Regex("^aceitar\\s*[•|\\-]\\s*r\\$.*")

    @JvmStatic
    fun avaliarCiclo(app: App, linhas: List<String>?): LeituraOlho? {
        if (RegrasV3.ehTelaCancelada(linhas)) {
            var taxa = false
            var historico = false
            if (linhas != null) {
                for (l in linhas) {
                    val n = RegrasV3.norm(l)
                    if (n.contains("taxa de cancelamento")) taxa = true
                    if (n.contains("historico") ||
                        n.contains("viagens anteriores") ||
                        n.contains("corridas anteriores")
                    ) {
                        historico = true
                    }
                }
            }
            if (taxa) {
                return LeituraOlho(app, "encerrada", "", false, false, false, "encerrada-taxa-cancelamento")
            }
            if (!historico) {
                return LeituraOlho(app, "cancelada", "", false, false, false, "cancelada")
            }
        }
        if (RegrasV3.ehTelaEncerrada(linhas)) {
            return LeituraOlho(app, "encerrada", "", false, false, false, "encerrada")
        }
        if (RegrasV3.ehTelaAndamento(linhas)) {
            return LeituraOlho(app, "andamento", "", false, false, false, "andamento")
        }
        if (RegrasV3.ehTelaAceita(linhas)) {
            return LeituraOlho(app, "aceita", "", false, false, false, "aceita")
        }
        return null
    }

    @JvmStatic
    fun identificarApp(pacote: String?): App {
        if (pacote == null) return App.DESCONHECIDO
        val p = pacote.lowercase(Locale.ROOT)
        if (p.contains("uber")) return App.UBER
        if (p.contains("99") || p.contains("didi") || p.contains("taxis99")) {
            return App.NOVENTA_E_NOVE
        }
        return App.DESCONHECIDO
    }

    @JvmStatic
    fun avaliarUber(
        linhas: List<String>?,
        temMinKm: Boolean,
        temCategoriaUber: Boolean,
        valorPrincipal: Double,
        arvoreSemTexto: Boolean,
    ): LeituraOlho {
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) {
            return LeituraOlho(App.UBER, "ignorada", "", false, false, false, "missao-promocao")
        }
        avaliarCiclo(App.UBER, linhas)?.let { return it }

        var aceitar = false
        var selecionar = false
        var seloExclusivo = false
        var radar = false
        var agendada = false
        var estrutural = false
        var rKm = false
        var dinamico = false

        if (linhas != null) {
            for (l in linhas) {
                val n = RegrasV3.norm(l)
                if (DetectorOferta.ehBotaoAceitar(n)) aceitar = true
                if (n == "selecionar") selecionar = true
                if (n == "exclusivo" || n.startsWith("exclusivo ")) seloExclusivo = true
                if (n.contains("radar de viagens")) radar = true
                if (n.contains("solicitacao de agendamento") ||
                    n.contains("nova solicitacao de agendamento") ||
                    n.contains("solicitacao de reserva") ||
                    n.contains("uber reserve") ||
                    n.contains("fique online ate") ||
                    RE_ACEITAR_RESERVA.matches(n)
                ) {
                    agendada = true
                }
                if (n.contains("card uber sem texto exposto") ||
                    n.contains("card desenhado sem texto exposto")
                ) {
                    estrutural = true
                }
                if ((n.contains("/km") || n.contains("por km")) && n.contains("r$")) rKm = true
                if (n.contains("dinamico") || n.contains("pico de ganhos")) dinamico = true
            }
        }

        val temBotao = aceitar || selecionar
        if (!temBotao && !agendada && !estrutural && !radar && dinamico) {
            return LeituraOlho(App.UBER, "ignorada", "", false, false, false, "dinamico-sem-card")
        }
        val sinal = valorPrincipal > 0 || temMinKm || temCategoriaUber ||
            rKm || seloExclusivo || radar || agendada || estrutural
        if (agendada) {
            return LeituraOlho(App.UBER, "oferta", "agendada", true, temBotao, valorPrincipal <= 0, "uber-agendada")
        }
        if (selecionar || radar) {
            return LeituraOlho(App.UBER, "oferta", "radar", true, selecionar, valorPrincipal <= 0, "uber-radar")
        }
        if (estrutural) {
            return LeituraOlho(App.UBER, "oferta", "estrutural", true, false, true, "uber-estrutural")
        }
        if (aceitar && sinal) {
            val tipo = if (seloExclusivo && valorPrincipal > 0 && temMinKm) "exclusiva" else "desconhecida"
            return LeituraOlho(App.UBER, "oferta", tipo, true, true, valorPrincipal <= 0, "uber-aceitar")
        }
        if (valorPrincipal > 0 && temMinKm && (seloExclusivo || rKm)) {
            return LeituraOlho(
                App.UBER,
                "oferta",
                if (seloExclusivo) "exclusiva" else "desconhecida",
                true,
                false,
                false,
                "uber-sem-botao",
            )
        }
        if (arvoreSemTexto) {
            return LeituraOlho(App.UBER, "sem-fase", "", false, false, true, "uber-arvore-vazia")
        }
        return LeituraOlho(App.UBER, "sem-fase", "", false, temBotao, false, "uber-nao-oferta")
    }

    @JvmStatic
    fun avaliar99(
        linhas: List<String>?,
        temMinKm: Boolean,
        temCategoria99: Boolean,
        valorPrincipal: Double,
        arvoreSemTexto: Boolean,
    ): LeituraOlho {
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) {
            return LeituraOlho(App.NOVENTA_E_NOVE, "ignorada", "", false, false, false, "missao-promocao")
        }
        avaliarCiclo(App.NOVENTA_E_NOVE, linhas)?.let { return it }

        var aceitar = false
        var escolher = false
        var lista = false
        var agendada = false
        var estrutural = false
        var porKm = false
        var dinamico = false

        if (linhas != null) {
            for (l in linhas) {
                val n = RegrasV3.norm(l)
                if (DetectorOferta.ehBotaoAceitar(n)) aceitar = true
                if (n == "escolher" || n.startsWith("escolher ")) escolher = true
                if (n.contains("opcoes de corridas") ||
                    n.contains("toque para selecionar") ||
                    n.contains("lista de corridas")
                ) {
                    lista = true
                }
                if (n.contains("corridas agendadas") ||
                    n.contains("corrida agendada") ||
                    n.contains("solicitacao de agendamento") ||
                    n.contains("nova solicitacao de agendamento")
                ) {
                    agendada = true
                }
                if (n.contains("card desenhado sem texto exposto") ||
                    n.contains("lista de corridas sem texto")
                ) {
                    estrutural = true
                }
                if ((n.contains("por km") || n.contains("/km")) && n.contains("r$")) porKm = true
                if (n.contains("dinamico") || n.contains("pico de ganhos")) dinamico = true
            }
        }

        val temBotao = aceitar || escolher
        if (!temBotao && !agendada && !lista && !estrutural && !porKm && dinamico) {
            return LeituraOlho(App.NOVENTA_E_NOVE, "ignorada", "", false, false, false, "99-dinamico-sem-card")
        }
        if (agendada) {
            return LeituraOlho(
                App.NOVENTA_E_NOVE,
                "oferta",
                "agendada",
                true,
                temBotao,
                valorPrincipal <= 0,
                "99-agendada",
            )
        }
        if (escolher || lista) {
            return LeituraOlho(
                App.NOVENTA_E_NOVE,
                "oferta",
                "lista",
                true,
                escolher,
                valorPrincipal <= 0,
                "99-lista",
            )
        }
        if (estrutural) {
            return LeituraOlho(App.NOVENTA_E_NOVE, "oferta", "estrutural", true, false, true, "99-estrutural")
        }
        if (RegrasV3.ehCard99SemBotao(linhas)) {
            return LeituraOlho(
                App.NOVENTA_E_NOVE,
                "oferta",
                "desconhecida",
                true,
                false,
                false,
                "99-exclusiva-sem-botao-v1",
            )
        }
        if ((aceitar || (porKm && (temMinKm || temCategoria99))) &&
            (valorPrincipal > 0 || temMinKm || temCategoria99)
        ) {
            return LeituraOlho(
                App.NOVENTA_E_NOVE,
                "oferta",
                "desconhecida",
                true,
                aceitar,
                valorPrincipal <= 0,
                "99-card",
            )
        }
        if (arvoreSemTexto) {
            return LeituraOlho(App.NOVENTA_E_NOVE, "sem-fase", "", false, false, true, "99-arvore-vazia")
        }
        return LeituraOlho(App.NOVENTA_E_NOVE, "sem-fase", "", false, temBotao, false, "99-nao-oferta")
    }

    @JvmStatic
    fun avaliar(
        pacote: String?,
        linhas: List<String>?,
        temMinKm: Boolean,
        temCategoriaDoApp: Boolean,
        valorPrincipal: Double,
        arvoreSemTexto: Boolean,
    ): LeituraOlho = when (identificarApp(pacote)) {
        App.UBER -> avaliarUber(linhas, temMinKm, temCategoriaDoApp, valorPrincipal, arvoreSemTexto)
        App.NOVENTA_E_NOVE -> avaliar99(linhas, temMinKm, temCategoriaDoApp, valorPrincipal, arvoreSemTexto)
        App.DESCONHECIDO -> LeituraOlho(App.DESCONHECIDO, "sem-fase", "", false, false, false, "app-desconhecido")
    }
}
