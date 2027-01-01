package br.com.marcusaben.controle;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * Motor V3 — detector de deriva de layout por app (Uber/99).
 * Como o leitor e 100% deterministico (sem IA), detecta na
 * primeira hora se um dos apps mudou o visual do card e
 * acende a flag diagnostica deriva-layout-<app> no pacote.
 */
final class DetectorDerivaLayoutV3 {

    static final int FALHAS_CONSECUTIVAS_ALERTA = 5;

    private final Map<String, Integer> falhasPorApp =
            new HashMap<>();

    synchronized void registrarTentativaCard(String app,
            boolean extraiuValor) {
        String chave = normalizarApp(app);
        if (extraiuValor) {
            falhasPorApp.put(chave, 0);
            return;
        }
        int atual = falhasPorApp.getOrDefault(chave, 0) + 1;
        falhasPorApp.put(chave, atual);
    }

    synchronized int falhasConsecutivas(String app) {
        return falhasPorApp.getOrDefault(normalizarApp(app), 0);
    }

    synchronized boolean alertaAtivo(String app) {
        return falhasConsecutivas(app)
                >= FALHAS_CONSECUTIVAS_ALERTA;
    }

    synchronized String resumoFlags() {
        StringBuilder b = new StringBuilder();
        if (alertaAtivo("uber")) {
            b.append("deriva-layout-uber(")
                    .append(falhasConsecutivas("uber"))
                    .append(')');
        }
        if (alertaAtivo("99")) {
            if (b.length() > 0) b.append(", ");
            b.append("deriva-layout-99(")
                    .append(falhasConsecutivas("99"))
                    .append(')');
        }
        return b.toString();
    }

    synchronized void limpar() {
        falhasPorApp.clear();
    }

    private static String normalizarApp(String app) {
        if (app == null) return "outro";
        String n = app.toLowerCase(Locale.ROOT);
        if (n.contains("uber")) return "uber";
        if (n.contains("99")) return "99";
        return n;
    }
}
