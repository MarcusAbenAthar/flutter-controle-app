package br.com.marcusaben.controle;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.os.PowerManager;

/**
 * v77 (Marcus 28/12 09:07): faltando 6 minutos para o fim
 * previsto da corrida (cronômetro do card: ida + viagem), liga
 * a tela do celular uma vez por corrida. Com a tela acesa, o
 * gatilho ACTION_SCREEN_ON já existente limpa o throttle de
 * andamento e a primeira tela do app de corrida entra na fila:
 * confirma o tempo e se ainda está em corrida, sem depender de
 * tela ligada antes e sem bloquear toque (nenhuma janela nossa;
 * só o WakeLock breve).
 *
 * Plataforma: WAKE_LOCK é permissão normal. Alarme exato no
 * Android 12+ exige concessão do usuário (não pedimos): usa
 * exato só se já concedido; senão setAndAllowWhileIdle, que o
 * sistema pode atrasar alguns minutos em Doze — declarado, não
 * prometido ao segundo. MIUI/HyperOS pode ainda segurar
 * alarme de app em segundo plano; só a rua no aparelho prova.
 */
public class DespertarTelaReceiver extends BroadcastReceiver {
    private static final String PREFS = "leitura_corrida";
    private static final String EXTRA_APP = "app";
    private static final String EXTRA_IDENTIDADE = "identidade";
    static final long ANTECEDENCIA_MS = 6 * 60 * 1000L;

    private static int requestCode(String app) {
        return "Uber".equals(app) ? 7702 : 7701;
    }

    private static PendingIntent pendente(
            Context ctx, String app, String identidade, int flags) {
        Intent i = new Intent(ctx, DespertarTelaReceiver.class);
        i.putExtra(EXTRA_APP, app);
        i.putExtra(EXTRA_IDENTIDADE, identidade);
        return PendingIntent.getBroadcast(
                ctx, requestCode(app), i,
                PendingIntent.FLAG_UPDATE_CURRENT | flags);
    }

    /** Agenda o despertar para fimPrevisto - 6 min. Uma vez por
     *  corrida: identidade repetida não reagenda; aceite novo
     *  substitui o alarme anterior do mesmo app. */
    static void agendar(Context ctx, String app, String identidade,
                        long fimPrevistoMs) {
        try {
            // Desligado de verdade: nem acende a tela.
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelar(ctx, app);
                return;
            }
            long quando = fimPrevistoMs - ANTECEDENCIA_MS;
            if (quando <= System.currentTimeMillis() + 30000L) return;
            SharedPreferences prefs = ctx.getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            if (identidade.equals(prefs.getString(
                    "despertar_id_" + app, ""))) {
                return;
            }
            AlarmManager am = (AlarmManager) ctx.getSystemService(
                    Context.ALARM_SERVICE);
            if (am == null) return;
            PendingIntent pi = pendente(ctx, app, identidade, 0);
            boolean exato = Build.VERSION.SDK_INT < 31
                    || am.canScheduleExactAlarms();
            if (exato) {
                am.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP, quando, pi);
            } else {
                am.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP, quando, pi);
            }
            prefs.edit()
                    .putString("despertar_id_" + app, identidade)
                    .putLong("despertar_quando_ms_" + app, quando)
                    .apply();
        } catch (Throwable ignored) {
            // Despertar é apoio; falha nunca derruba o leitor.
        }
    }

    static void cancelar(Context ctx, String app) {
        try {
            AlarmManager am = (AlarmManager) ctx.getSystemService(
                    Context.ALARM_SERVICE);
            if (am != null) {
                am.cancel(pendente(ctx, app, "",
                        PendingIntent.FLAG_NO_CREATE));
            }
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .remove("despertar_id_" + app)
                    .remove("despertar_quando_ms_" + app)
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    @Override
    public void onReceive(Context ctx, Intent intent) {
        try {
            // Desligou depois de agendar: nao acende a tela.
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                return;
            }
            String app = intent.getStringExtra(EXTRA_APP);
            String identidade = intent.getStringExtra(EXTRA_IDENTIDADE);
            SharedPreferences prefs = ctx.getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            // Só acende se ainda é a corrida agendada (encerrada
            // ou aceite novo já cancelaram/substituíram).
            if (app == null || identidade == null
                    || !identidade.equals(prefs.getString(
                            "despertar_id_" + app, ""))) {
                return;
            }
            prefs.edit()
                    .remove("despertar_id_" + app)
                    .remove("despertar_quando_ms_" + app)
                    .apply();
            PowerManager pm = (PowerManager) ctx.getSystemService(
                    Context.POWER_SERVICE);
            if (pm == null || pm.isInteractive()) return;
            @SuppressWarnings("deprecation")
            PowerManager.WakeLock wl = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK
                            | PowerManager.ACQUIRE_CAUSES_WAKEUP
                            | PowerManager.ON_AFTER_RELEASE,
                    "controle:despertar-corrida");
            wl.setReferenceCounted(false);
            wl.acquire(15000L);
        } catch (Throwable ignored) {
        }
    }
}
