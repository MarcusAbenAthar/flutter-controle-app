package br.com.marcusaben.controle;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Motor V3 — contadores com escopo de versao/motor, sempre
 * >= 0 (corrige feedback 17: delta negativo -1.040 porque
 * zerarContadores zerava os acumulados sem recongelar a base).
 * Zero dependencia de Android: testavel em JVM.
 */
final class ContadoresVersaoV3 {

    private ContadoresVersaoV3() {
    }

    /** Delta seguro: nunca retorna negativo (clamp >= 0). */
    static long deltaSeguro(long atual, long base) {
        long d = atual - base;
        return d < 0 ? 0L : d;
    }

    /**
     * Monta nova base zerada para todas as chaves monitoradas
     * quando zerarContadores e acionado (pos-feedback).
     */
    static Map<String, Long> baseZerada(String[] chaves) {
        Map<String, Long> mapa = new LinkedHashMap<>();
        if (chaves == null) return mapa;
        for (String k : chaves) {
            mapa.put(k, 0L);
        }
        return mapa;
    }

    /** Detecta se alguma chave ficou menor que a base (reset antigo). */
    static boolean houveInversaoDeBase(Map<String, Long> atuais,
            Map<String, Long> base) {
        if (atuais == null || base == null) return false;
        for (Map.Entry<String, Long> e : base.entrySet()) {
            long atual = atuais.getOrDefault(e.getKey(), 0L);
            if (atual < e.getValue()) return true;
        }
        return false;
    }

    /**
     * Formata linha de delta mantendo compatibilidade textual
     * com os testes existentes ("total acumulado atravessa
     * versoes; desde a troca para v...").
     */
    static String formatarDelta(int versaoBase, String motor,
            Map<String, String> rotulos,
            Map<String, Long> atuais,
            Map<String, Long> base) {
        if (versaoBase <= 0 || rotulos == null
                || rotulos.isEmpty()) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        b.append("total acumulado atravessa versoes; desde a "
                + "troca para v").append(versaoBase);
        if (motor != null && !motor.isEmpty()) {
            b.append(" (motor ").append(motor).append(')');
        }
        b.append(": ");
        boolean primeiro = true;
        boolean clamped = false;
        for (Map.Entry<String, String> e : rotulos.entrySet()) {
            long atual = atuais == null ? 0L
                    : atuais.getOrDefault(e.getKey(), 0L);
            long bVal = base == null ? 0L
                    : base.getOrDefault(e.getKey(), 0L);
            if (atual < bVal) clamped = true;
            long d = deltaSeguro(atual, bVal);
            if (!primeiro) b.append(", ");
            primeiro = false;
            b.append(e.getValue()).append(' ').append(d);
        }
        b.append('.');
        if (clamped) {
            b.append(" [base-recongelada-clamp-zero]");
        }
        return b.toString();
    }
}
