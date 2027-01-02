package br.com.marcusaben.controle.reader.domain

/**
 * Motor V3 — contadores com escopo de versão/motor, sempre >= 0.
 * Kotlin/JVM puro (zero dependência de Android).
 */
object ContadoresVersaoV3 {

    /** Delta seguro: nunca retorna negativo (clamp >= 0). */
    @JvmStatic
    fun deltaSeguro(atual: Long, base: Long): Long {
        val d = atual - base
        return if (d < 0L) 0L else d
    }

    /**
     * Monta nova base zerada para todas as chaves monitoradas
     * quando zerarContadores é acionado (pós-feedback).
     */
    @JvmStatic
    fun baseZerada(chaves: Array<String>?): Map<String, Long> {
        val mapa = LinkedHashMap<String, Long>()
        if (chaves == null) return mapa
        for (k in chaves) {
            mapa[k] = 0L
        }
        return mapa
    }

    /** Detecta se alguma chave ficou menor que a base (reset antigo). */
    @JvmStatic
    fun houveInversaoDeBase(
        atuais: Map<String, Long>?,
        base: Map<String, Long>?,
    ): Boolean {
        if (atuais == null || base == null) return false
        for ((key, baseVal) in base) {
            val atual = atuais[key] ?: 0L
            if (atual < baseVal) return true
        }
        return false
    }

    /**
     * Formata linha de delta mantendo compatibilidade textual
     * com os testes existentes ("total acumulado atravessa
     * versoes; desde a troca para v...").
     */
    @JvmStatic
    fun formatarDelta(
        versaoBase: Int,
        motor: String?,
        rotulos: Map<String, String>?,
        atuais: Map<String, Long>?,
        base: Map<String, Long>?,
    ): String {
        if (versaoBase <= 0 || rotulos.isNullOrEmpty()) return ""
        return buildString {
            append("total acumulado atravessa versoes; desde a troca para v")
            append(versaoBase)
            if (!motor.isNullOrEmpty()) {
                append(" (motor ")
                append(motor)
                append(')')
            }
            append(": ")
            var primeiro = true
            var clamped = false
            for ((chave, rotulo) in rotulos) {
                val atual = atuais?.get(chave) ?: 0L
                val bVal = base?.get(chave) ?: 0L
                if (atual < bVal) clamped = true
                val d = deltaSeguro(atual, bVal)
                if (!primeiro) append(", ")
                primeiro = false
                append(rotulo)
                append(' ')
                append(d)
            }
            append('.')
            if (clamped) {
                append(" [base-recongelada-clamp-zero]")
            }
        }
    }
}
