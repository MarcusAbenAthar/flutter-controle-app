package br.com.marcusaben.controle;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.BitmapFactory;
import android.os.Build;

import java.util.Calendar;

/**
 * Lembrete diário de encerramento: notificação local lembrando de
 * fechar o dia / lançar o km final. Alarme inexato diário
 * (setInexactRepeating), sem permissão de alarme exato — pode
 * atrasar alguns minutos pela janela do sistema.
 */
public class LembreteReceiver extends BroadcastReceiver {
    static final String CANAL = "lembrete_encerramento";
    private static final int CODIGO = 1301;

    @Override
    public void onReceive(Context context, Intent intent) {
        // v75 guardas de nulo/formato (auditoria 28/12, baixo 9):
        // boot com pref corrompida nao pode derrubar o receiver.
        if (context == null || intent == null) return;
        if (Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction())) {
            // Reagenda depois de reiniciar, se estava ligado.
            SharedPreferences prefs =
                    context.getSharedPreferences("controle", Context.MODE_PRIVATE);
            if ("1".equals(prefs.getString("lembrete_ativo_v1", "0"))) {
                String hora = prefs.getString("lembrete_hora_v1", "21:00");
                int h = 21, m = 0;
                try {
                    String[] partes = (hora == null ? "" : hora)
                            .split(":");
                    if (partes.length == 2) {
                        h = Integer.parseInt(partes[0].trim());
                        m = Integer.parseInt(partes[1].trim());
                    }
                } catch (NumberFormatException ignored) {
                    h = 21;
                    m = 0;
                }
                agendar(context, true, h, m);
            }
            return;
        }
        NotificationManager nm = (NotificationManager)
                context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(new NotificationChannel(
                    CANAL, "Lembrete de encerramento",
                    NotificationManager.IMPORTANCE_DEFAULT));
        }
        Intent abrir = new Intent(context, MainActivity.class);
        abrir.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                | Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        // v78: toque em notificacao abre a pagina inicial.
        abrir.putExtra(NotificacoesLeitor.EXTRA_ABRIR_LEITOR, true);
        PendingIntent toque = PendingIntent.getActivity(context, CODIGO, abrir,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder builder = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                ? new Notification.Builder(context, CANAL)
                : new Notification.Builder(context);
        Notification notificacao = builder
                // v36: icone proprio da marca (silhueta por
                // densidade), nao o mipmap do launcher.
                .setSmallIcon(R.drawable.ic_notificacao)
                .setLargeIcon(BitmapFactory.decodeResource(
                        context.getResources(),
                        R.drawable.ic_notificacao_grande))
                .setColor(0xFF18D6B0)
                .setContentTitle("Fecha o dia?")
                .setContentText("Lança o km final e confere o líquido de hoje no Controle Diário.")
                .setContentIntent(toque)
                .setAutoCancel(true)
                .build();
        nm.notify(CODIGO, notificacao);
    }

    static void agendar(Context context, boolean ativo, int hora, int minuto) {
        if (context == null) return;
        hora = Math.max(0, Math.min(23, hora));
        minuto = Math.max(0, Math.min(59, minuto));
        AlarmManager am = (AlarmManager)
                context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        Intent intent = new Intent(context, LembreteReceiver.class);
        PendingIntent pendente = PendingIntent.getBroadcast(context, CODIGO,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        if (!ativo) {
            am.cancel(pendente);
            return;
        }
        Calendar quando = Calendar.getInstance();
        quando.set(Calendar.HOUR_OF_DAY, hora);
        quando.set(Calendar.MINUTE, minuto);
        quando.set(Calendar.SECOND, 0);
        quando.set(Calendar.MILLISECOND, 0);
        if (quando.getTimeInMillis() <= System.currentTimeMillis()) {
            quando.add(Calendar.DAY_OF_YEAR, 1);
        }
        am.setInexactRepeating(AlarmManager.RTC_WAKEUP,
                quando.getTimeInMillis(), AlarmManager.INTERVAL_DAY, pendente);
    }
}
