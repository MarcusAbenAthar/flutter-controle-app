package br.com.marcusaben.controle;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/**
 * v71 (Marcus 26/12 22:02): linha do tempo do vigia do
 * leitor — anel circular persistido das ultimas 90
 * transicoes do servico de acessibilidade (down_at, up_at,
 * gap_s, causa fechada, versao da captura). Observabilidade
 * pura: registrar a queda/volta nao muda quando o aviso sai
 * nem nenhuma regra de leitura.
 *
 * Episodio ainda aberto na exportacao: up=pendente, gap
 * parcial ate agora marcado parcial=1 — nunca inventa
 * up=now no registro definitivo. Assim um buraco de 40 min
 * aparece como gap de servico, nao como "card que o app de
 * corrida nao entregou".
 */
final class LinhaTempoWatchdog {
    private LinhaTempoWatchdog() {}

    static final String KEY_ANEL = "leitura_watchdog_anel_v71";
    // v71 capacidade triplicada: anel 30 -> 90 episodios.
    // Total e maior gap tem contadores persistidos a parte
    // e nunca truncam com o anel.
    static final int TETO = 90;
    private static final String KEY_TOTAL =
            "leitura_watchdog_total_v71";
    private static final String KEY_MAIOR_GAP =
            "leitura_watchdog_maior_gap_v71";

    private static String causaFechada(String causa) {
        if (causa == null) return "desconhecida";
        switch (causa) {
            case "onUnbind":
            case "onDestroy":
            case "sem-sinal-hyperos":
            case "atualizacao-ou-boot":
                return causa;
            default:
                return "desconhecida";
        }
    }

    private static JSONArray ler(Context ctx) {
        try {
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            String bruto = prefs.getString(KEY_ANEL, "[]");
            return new JSONArray(bruto == null ? "[]" : bruto);
        } catch (Throwable t) {
            return new JSONArray();
        }
    }

    private static void gravar(Context ctx, JSONArray anel) {
        try {
            int descartados = 0;
            long inicioDesc = 0;
            long fimDesc = 0;
            while (anel.length() > TETO) {
                JSONObject velho = anel.optJSONObject(0);
                long down = velho == null ? 0
                        : velho.optLong("downMs", 0);
                if (down > 0 && (inicioDesc == 0
                        || down < inicioDesc)) {
                    inicioDesc = down;
                }
                if (down > fimDesc) fimDesc = down;
                anel.remove(0);
                descartados++;
            }
            if (descartados > 0) {
                CapacidadeDiagnostico
                        .registrarWatchdogDescartados(
                                ctx, descartados,
                                inicioDesc, fimDesc);
            }
            ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE)
                    .edit().putString(KEY_ANEL, anel.toString())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    /** Servico caiu: abre episodio (se ja ha um aberto, ele
     *  continua — queda repetida nao reinicia o relogio do
     *  gap). Nunca lanca. */
    static synchronized void registrarQueda(Context ctx,
            String causa) {
        try {
            JSONArray anel = ler(ctx);
            if (anel.length() > 0) {
                JSONObject ultimo = anel.optJSONObject(
                        anel.length() - 1);
                if (ultimo != null
                        && ultimo.optLong("upMs", 0) <= 0) {
                    return;
                }
            }
            JSONObject ep = new JSONObject();
            ep.put("downMs", System.currentTimeMillis());
            ep.put("upMs", 0);
            ep.put("causa", causaFechada(causa));
            ep.put("v", MarcaVersao.codigo(ctx));
            anel.put(ep);
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            prefs.edit().putLong(KEY_TOTAL,
                    prefs.getLong(KEY_TOTAL, 0) + 1).apply();
            gravar(ctx, anel);
        } catch (Throwable ignored) {
        }
    }

    /** Servico voltou (vinculo real): fecha o episodio
     *  aberto, se houver. Sem episodio aberto, nada nasce —
     *  volta sem queda registrada nao inventa gap. */
    static synchronized void registrarVolta(Context ctx) {
        try {
            JSONArray anel = ler(ctx);
            if (anel.length() == 0) return;
            JSONObject ultimo = anel.optJSONObject(
                    anel.length() - 1);
            if (ultimo == null || ultimo.optLong("upMs", 0) > 0) {
                return;
            }
            long agora = System.currentTimeMillis();
            ultimo.put("upMs", agora);
            long gap = Math.max(0,
                    (agora - ultimo.optLong("downMs", agora))
                            / 1000);
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            if (gap > prefs.getLong(KEY_MAIOR_GAP, 0)) {
                prefs.edit().putLong(KEY_MAIOR_GAP, gap).apply();
            }
            gravar(ctx, anel);
        } catch (Throwable ignored) {
        }
    }

    static boolean temEpisodioAberto(Context ctx) {
        JSONArray anel = ler(ctx);
        if (anel.length() == 0) return false;
        JSONObject ultimo = anel.optJSONObject(anel.length() - 1);
        return ultimo != null && ultimo.optLong("upMs", 0) <= 0;
    }

    private static String hora(long ms) {
        return new SimpleDateFormat("HH:mm:ss",
                Locale.getDefault()).format(new Date(ms));
    }

    /** Linhas [WATCHDOG] + resumo, para diagnostico/feedback.
     *  Episodio aberto sai up=pendente com gap parcial. */
    static String texto(Context ctx) {
        try {
            JSONArray anel = ler(ctx);
            if (anel.length() == 0) {
                return "Watchdog: nenhum episodio de queda "
                        + "registrado.";
            }
            long agora = System.currentTimeMillis();
            List<String> linhas = new ArrayList<>();
            long maiorGap = 0;
            int abertos = 0;
            for (int i = 0; i < anel.length(); i++) {
                JSONObject ep = anel.optJSONObject(i);
                if (ep == null) continue;
                long down = ep.optLong("downMs", 0);
                long up = ep.optLong("upMs", 0);
                if (down <= 0) continue;
                boolean aberto = up <= 0;
                if (aberto) abertos++;
                long gap = Math.max(0,
                        ((aberto ? agora : up) - down) / 1000);
                if (gap > maiorGap) maiorGap = gap;
                linhas.add("[WATCHDOG] down=" + hora(down)
                        + (aberto
                                ? " up=pendente gap_s=" + gap
                                        + " parcial=1"
                                : " up=" + hora(up)
                                        + " gap_s=" + gap)
                        + " causa=" + causaFechada(
                                ep.optString("causa", ""))
                        + " v=v" + ep.optInt("v", 0));
            }
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            long totalEpisodios = Math.max(linhas.size(),
                    prefs.getLong(KEY_TOTAL, 0));
            maiorGap = Math.max(maiorGap,
                    prefs.getLong(KEY_MAIOR_GAP, 0));
            String resumo = "Watchdog: " + totalEpisodios
                    + " episodio(s), maior gap "
                    + (maiorGap / 60) + "min"
                    + String.format(Locale.ROOT, "%02ds",
                            maiorGap % 60)
                    + (abertos > 0
                            ? " (" + abertos
                                    + " ainda aberto, gap parcial)"
                            : "");
            return resumo + "\n" + String.join("\n", linhas);
        } catch (Throwable t) {
            return "";
        }
    }
}
