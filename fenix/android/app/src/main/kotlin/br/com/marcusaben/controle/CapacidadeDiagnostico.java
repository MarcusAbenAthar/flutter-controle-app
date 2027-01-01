package br.com.marcusaben.controle;

import android.content.Context;
import android.content.SharedPreferences;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * v71 capacidade do feedback (Marcus 26/12 22:04/22:05):
 * tetos triplicados sobre a base auditada e retencao sob
 * pressao com prioridade. Observabilidade pura: nenhuma
 * regra de leitura muda aqui.
 *
 * - Log mascarado: 12.000 -> 36.000 caracteres.
 * - Linha comum antiga cai primeiro; [FALHA]/[WATCHDOG]
 *   so caem quando nao resta linha comum.
 * - Placar por sigla/versao e contador persistido a parte:
 *   nunca trunca com o anel do log.
 * - Todo truncamento e declarado (quantos itens, periodo).
 * - Escrita: mesmo SharedPreferences.apply() de antes, sem
 *   escrita pesada nova por evento; a poda e O(linhas).
 */
final class CapacidadeDiagnostico {
    private CapacidadeDiagnostico() {}

    static final int LOG_MAX_CARACTERES = 36000;

    private static final String KEY_TRUNC_LOG_LINHAS =
            "leitura_trunc_log_linhas_v71";
    private static final String KEY_TRUNC_LOG_INICIO =
            "leitura_trunc_log_inicio_v71";
    private static final String KEY_TRUNC_LOG_FIM =
            "leitura_trunc_log_fim_v71";
    private static final String KEY_TRUNC_SNAPSHOTS =
            "leitura_trunc_snapshots_v71";
    private static final String KEY_TRUNC_SNAP_INICIO =
            "leitura_trunc_snap_inicio_v71";
    private static final String KEY_TRUNC_SNAP_FIM =
            "leitura_trunc_snap_fim_v71";
    private static final String KEY_TRUNC_WATCHDOG =
            "leitura_trunc_watchdog_v71";
    private static final String KEY_TRUNC_WD_INICIO =
            "leitura_trunc_wd_inicio_v71";
    private static final String KEY_TRUNC_WD_FIM =
            "leitura_trunc_wd_fim_v71";

    private static final Pattern RE_FALHA = Pattern.compile(
            "\\[FALHA\\].*\\bsigla=(CLS|ENT|CAS|FCH)\\b.*\\bv=v(\\d+)\\b");

    private static SharedPreferences prefs(Context ctx) {
        return ctx.getSharedPreferences(
                CorridaAccessibilityService.PREFS,
                Context.MODE_PRIVATE);
    }

    private static boolean prioritaria(String linha) {
        return linha.contains("[FALHA]")
                || linha.contains("[WATCHDOG]");
    }

    /** Anexa uma linha ja etiquetada ao log mascarado com
     *  poda prioritaria e contabilidade de truncamento.
     *  Linha [FALHA] tambem alimenta o placar persistido. */
    static synchronized void anexarLog(Context ctx,
            String linhaCompleta) {
        try {
            SharedPreferences prefs = prefs(ctx);
            SharedPreferences.Editor editor = prefs.edit();
            Matcher mf = RE_FALHA.matcher(linhaCompleta);
            if (mf.find()) {
                String chave = "leitura_falha_placar_v71_"
                        + mf.group(2) + "_" + mf.group(1);
                editor.putLong(chave, prefs.getLong(chave, 0) + 1);
            }
            String atual = prefs.getString(
                    CorridaAccessibilityService.KEY_LOG, "");
            List<String> linhas = new ArrayList<>();
            if (atual != null && !atual.isEmpty()) {
                for (String l : atual.split("\n")) {
                    if (!l.trim().isEmpty()) linhas.add(l);
                }
            }
            linhas.add(linhaCompleta.trim());
            long total = 0;
            for (String l : linhas) total += l.length() + 1;
            int descartadas = 0;
            while (total > LOG_MAX_CARACTERES
                    && linhas.size() > 1) {
                int idx = -1;
                for (int i = 0; i < linhas.size(); i++) {
                    if (!prioritaria(linhas.get(i))) {
                        idx = i;
                        break;
                    }
                }
                if (idx < 0) idx = 0;
                total -= linhas.remove(idx).length() + 1;
                descartadas++;
            }
            if (descartadas > 0) {
                long agora = System.currentTimeMillis();
                long inicio = prefs.getLong(
                        KEY_TRUNC_LOG_INICIO, 0);
                editor.putLong(KEY_TRUNC_LOG_LINHAS,
                        prefs.getLong(KEY_TRUNC_LOG_LINHAS, 0)
                                + descartadas);
                if (inicio <= 0) {
                    editor.putLong(KEY_TRUNC_LOG_INICIO, agora);
                }
                editor.putLong(KEY_TRUNC_LOG_FIM, agora);
            }
            editor.putString(
                    CorridaAccessibilityService.KEY_LOG,
                    String.join("\n", linhas)).apply();
        } catch (Throwable ignored) {
        }
    }

    /** Placar persistido da versao de captura indicada. */
    static String textoPlacar(Context ctx, int versaoCodigo) {
        try {
            SharedPreferences prefs = prefs(ctx);
            String[] siglas = {"CLS", "ENT", "CAS", "FCH"};
            StringBuilder b = new StringBuilder()
                    .append("Falhas por sigla (desde a troca para v")
                    .append(versaoCodigo).append("):");
            for (String sigla : siglas) {
                long n = prefs.getLong(
                        "leitura_falha_placar_v71_"
                                + versaoCodigo + "_" + sigla, 0);
                b.append(' ').append(sigla).append('=').append(n);
            }
            return b.toString();
        } catch (Throwable t) {
            return "";
        }
    }

    static synchronized void registrarSnapshotsDescartados(
            Context ctx, int quantidade, long inicioMs,
            long fimMs) {
        if (quantidade <= 0) return;
        try {
            SharedPreferences prefs = prefs(ctx);
            SharedPreferences.Editor editor = prefs.edit();
            editor.putLong(KEY_TRUNC_SNAPSHOTS,
                    prefs.getLong(KEY_TRUNC_SNAPSHOTS, 0)
                            + quantidade);
            long inicioAtual = prefs.getLong(
                    KEY_TRUNC_SNAP_INICIO, 0);
            if (inicioMs > 0 && (inicioAtual <= 0
                    || inicioMs < inicioAtual)) {
                editor.putLong(KEY_TRUNC_SNAP_INICIO, inicioMs);
            }
            if (fimMs > prefs.getLong(KEY_TRUNC_SNAP_FIM, 0)) {
                editor.putLong(KEY_TRUNC_SNAP_FIM, fimMs);
            }
            editor.apply();
        } catch (Throwable ignored) {
        }
    }

    static synchronized void registrarWatchdogDescartados(
            Context ctx, int quantidade, long inicioMs,
            long fimMs) {
        if (quantidade <= 0) return;
        try {
            SharedPreferences prefs = prefs(ctx);
            SharedPreferences.Editor editor = prefs.edit();
            editor.putLong(KEY_TRUNC_WATCHDOG,
                    prefs.getLong(KEY_TRUNC_WATCHDOG, 0)
                            + quantidade);
            long inicioAtual = prefs.getLong(
                    KEY_TRUNC_WD_INICIO, 0);
            if (inicioMs > 0 && (inicioAtual <= 0
                    || inicioMs < inicioAtual)) {
                editor.putLong(KEY_TRUNC_WD_INICIO, inicioMs);
            }
            if (fimMs > prefs.getLong(KEY_TRUNC_WD_FIM, 0)) {
                editor.putLong(KEY_TRUNC_WD_FIM, fimMs);
            }
            editor.apply();
        } catch (Throwable ignored) {
        }
    }

    private static String data(long ms) {
        return new SimpleDateFormat("dd/MM HH:mm:ss",
                Locale.getDefault()).format(new Date(ms));
    }

    /** Declaracao obrigatoria; vazia se nada truncou. */
    static String textoTruncamento(Context ctx) {
        try {
            SharedPreferences prefs = prefs(ctx);
            long log = prefs.getLong(KEY_TRUNC_LOG_LINHAS, 0);
            long snaps = prefs.getLong(KEY_TRUNC_SNAPSHOTS, 0);
            long wd = prefs.getLong(KEY_TRUNC_WATCHDOG, 0);
            if (log + snaps + wd <= 0) return "";
            long inicio = Long.MAX_VALUE;
            long fim = 0;
            long[] inicios = {
                prefs.getLong(KEY_TRUNC_LOG_INICIO, 0),
                prefs.getLong(KEY_TRUNC_SNAP_INICIO, 0),
                prefs.getLong(KEY_TRUNC_WD_INICIO, 0)};
            long[] fins = {
                prefs.getLong(KEY_TRUNC_LOG_FIM, 0),
                prefs.getLong(KEY_TRUNC_SNAP_FIM, 0),
                prefs.getLong(KEY_TRUNC_WD_FIM, 0)};
            for (long v : inicios) {
                if (v > 0 && v < inicio) inicio = v;
            }
            for (long v : fins) if (v > fim) fim = v;
            String periodo = inicio == Long.MAX_VALUE ? ""
                    : " Periodo afetado: " + data(inicio)
                            + (fim > 0 ? " a " + data(fim) : "")
                            + ".";
            return "TRUNCAMENTO DECLARADO: " + log
                    + " linha(s) do log mascarado, " + snaps
                    + " snapshot(s) do depurador e " + wd
                    + " episodio(s) antigo(s) do watchdog"
                    + " cairam pelos tetos (mais antigos"
                    + " primeiro). Placar por sigla e resumo"
                    + " do watchdog vem de contadores"
                    + " persistidos e nao truncam." + periodo;
        } catch (Throwable t) {
            return "";
        }
    }
}
