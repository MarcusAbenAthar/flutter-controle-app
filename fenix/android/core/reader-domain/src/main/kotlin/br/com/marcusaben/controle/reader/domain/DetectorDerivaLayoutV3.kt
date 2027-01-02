package br.com.marcusaben.controle.reader.domain

import java.util.Locale

/**
 * Motor V3 — detector de deriva de layout por app (Uber/99).
 * Kotlin/JVM puro (zero dependência de Android).
 */
class DetectorDerivaLayoutV3 {

    private val falhasPorApp = mutableMapOf<String, Int>()

    @Synchronized
    fun registrarTentativaCard(app: String?, extraiuValor: Boolean) {
        val chave = normalizarApp(app)
        if (extraiuValor) {
            falhasPorApp[chave] = 0
            return
        }
        falhasPorApp[chave] = (falhasPorApp[chave] ?: 0) + 1
    }

    @Synchronized
    fun falhasConsecutivas(app: String?): Int =
        falhasPorApp[normalizarApp(app)] ?: 0

    @Synchronized
    fun alertaAtivo(app: String?): Boolean =
        falhasConsecutivas(app) >= FALHAS_CONSECUTIVAS_ALERTA

    @Synchronized
    fun resumoFlags(): String = buildString {
        if (alertaAtivo("uber")) {
            append("deriva-layout-uber(")
            append(falhasConsecutivas("uber"))
            append(')')
        }
        if (alertaAtivo("99")) {
            if (isNotEmpty()) append(", ")
            append("deriva-layout-99(")
            append(falhasConsecutivas("99"))
            append(')')
        }
    }

    @Synchronized
    fun limpar() {
        falhasPorApp.clear()
    }

    companion object {
        const val FALHAS_CONSECUTIVAS_ALERTA: Int = 5

        private fun normalizarApp(app: String?): String {
            if (app == null) return "outro"
            val n = app.lowercase(Locale.ROOT)
            if (n.contains("uber")) return "uber"
            if (n.contains("99")) return "99"
            return n
        }
    }
}
