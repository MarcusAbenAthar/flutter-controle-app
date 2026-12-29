package br.com.marcusaben.controle;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;

import org.json.JSONObject;

/**
 * Semáforo de corrida (opcional, desligado por padrão): módulo
 * ISOLADO e removível. O leitor só entrega valor/km do card já
 * lido (somente leitura, nunca toca nos apps de corrida); aqui
 * o sinal é calculado com o custo e os limiares DO motorista e
 * exibido na bolinha (se ligada) ou numa notificação silenciosa
 * só com o sinal. Apagar este arquivo + a chamada de uma linha
 * no leitor remove o recurso inteiro.
 *
 * Sem valor, sem km ou sem custo configurado: nenhum sinal.
 * Nunca inventa número.
 */
public final class SemaforoBolinha {
    private SemaforoBolinha() {
    }

    private static final String PREFS = "controle";
    // Mesmas chaves que lib/services/preferencias.dart grava.
    private static final String K_BOLINHA = "bolinha_flutuante_v84";
    private static final String K_SEMAFORO = "semaforo_corrida_v84";
    private static final String K_LIMIARES = "semaforo_limiares_v84";
    private static final String K_CONFIG = "config_motorista_v1";
    private static final String CANAL = "semaforo_corrida";
    private static final int ID_NOTIFICACAO = 8401;
    private static final Handler HANDLER = new Handler(Looper.getMainLooper());
    private static Context contextoExpiracao;

    // Android anterior ao 8.0 não oferece setTimeoutAfter.
    // O mesmo Runnable é reagendado para não cancelar uma
    // notificação nova antes de completar sua janela de 8 s.
    private static final Runnable EXPIRAR_NOTIFICACAO = () -> {
        synchronized (SemaforoBolinha.class) {
            Context app = contextoExpiracao;
            contextoExpiracao = null;
            if (app == null) return;
            NotificationManager manager = (NotificationManager)
                    app.getSystemService(Context.NOTIFICATION_SERVICE);
            if (manager != null) manager.cancel(ID_NOTIFICACAO);
        }
    };

    // O card reaparece a cada contagem regressiva: mesmo sinal
    // em menos de 2 s não repete o trabalho. Relógio monotônico
    // evita mudança manual de hora alterar a janela de dedupe.
    private static String ultimoSinal = "";
    private static long ultimoEmMs = 0;

    public static void aoVerCard(Context ctx, double valor, double km) {
        try {
            if (!Double.isFinite(valor) || !Double.isFinite(km)
                    || valor <= 0 || km <= 0) return;
            SharedPreferences prefs =
                    ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            if (!"1".equals(prefs.getString(K_SEMAFORO, "0"))) return;
            double custoKm = custoTotalKm(prefs);
            if (!Double.isFinite(custoKm) || custoKm < 0) return;
            double[] limiares = limiares(prefs);
            double liquidoKm = valor / km - custoKm;
            String sinal = liquidoKm >= limiares[0]
                    ? BolinhaService.SINAL_VERDE
                    : liquidoKm >= limiares[1]
                            ? BolinhaService.SINAL_AMARELO
                            : BolinhaService.SINAL_VERMELHO;
            long agora = SystemClock.elapsedRealtime();
            synchronized (SemaforoBolinha.class) {
                if (sinal.equals(ultimoSinal)
                        && agora - ultimoEmMs < 2000) {
                    return;
                }
                ultimoSinal = sinal;
                ultimoEmMs = agora;
            }
            boolean bolinhaLigada =
                    "1".equals(prefs.getString(K_BOLINHA, "0"));
            if (bolinhaLigada && BolinhaService.temPermissao(ctx)) {
                BolinhaService.mostrarSinal(ctx, sinal);
            } else {
                notificar(ctx, sinal);
            }
        } catch (Exception ignored) {
            // Semáforo nunca pode derrubar o leitor.
        }
    }

    /** Custo total por km do motorista, da config que o Dart
     *  salva (mesma conta de ConfigMotorista.custoTotalKm).
     *  -1 = sem config legível: sem sinal, sem chute. */
    private static double custoTotalKm(SharedPreferences prefs) {
        try {
            String json = prefs.getString(K_CONFIG, null);
            if (json == null || json.isEmpty()) return -1;
            JSONObject c = new JSONObject(json);
            double custoSemana = c.optDouble("custoCarroSemana", -1);
            double kmSemana = c.optDouble("kmSemana", 0);
            double consumo = c.optDouble("consumoKmL", 0);
            double preco = c.optDouble("precoCombustivel", 0);
            if (custoSemana < 0 || kmSemana <= 0 || consumo <= 0) {
                return -1;
            }
            return custoSemana / kmSemana + preco / consumo;
        } catch (Exception e) {
            return -1;
        }
    }

    /** "verde|amarelo" em R$/km líquido; padrão igual ao Dart
     *  (LimiaresSemaforo) quando ausente/inválido. */
    private static double[] limiares(SharedPreferences prefs) {
        double verde = 2.0;
        double amarelo = 1.4;
        try {
            String texto = prefs.getString(K_LIMIARES, null);
            if (texto != null) {
                String[] partes = texto.split("\\|");
                if (partes.length == 2) {
                    double v = Double.parseDouble(partes[0]);
                    double a = Double.parseDouble(partes[1]);
                    if (Double.isFinite(v) && Double.isFinite(a)
                            && v > a && a > 0) {
                        verde = v;
                        amarelo = a;
                    }
                }
            }
        } catch (Exception ignored) {
        }
        return new double[]{verde, amarelo};
    }

    /** Só o sinal, silencioso, some sozinho em 8 s. */
    private static void notificar(Context ctx, String sinal) {
        NotificationManager nm = (NotificationManager)
                ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                && nm.getNotificationChannel(CANAL) == null) {
            NotificationChannel canal = new NotificationChannel(
                    CANAL, "Semáforo de corrida",
                    NotificationManager.IMPORTANCE_LOW);
            canal.setDescription(
                    "Sinal verde/amarelo/vermelho da oferta, "
                            + "quando o semáforo está ligado.");
            canal.setShowBadge(false);
            nm.createNotificationChannel(canal);
        }
        String titulo;
        switch (sinal) {
            case BolinhaService.SINAL_VERDE:
                titulo = "🟢 Corrida boa";
                break;
            case BolinhaService.SINAL_AMARELO:
                titulo = "🟡 Pensa bem";
                break;
            default:
                titulo = "🔴 Corrida ruim";
                break;
        }
        Intent abrir = new Intent(ctx, MainActivity.class);
        abrir.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT
                | (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                        ? PendingIntent.FLAG_IMMUTABLE : 0);
        PendingIntent toque = PendingIntent.getActivity(
                ctx, ID_NOTIFICACAO, abrir, flags);
        Notification.Builder b = Build.VERSION.SDK_INT
                >= Build.VERSION_CODES.O
                ? new Notification.Builder(ctx, CANAL)
                : new Notification.Builder(ctx);
        b.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(titulo)
                .setContentIntent(toque)
                .setAutoCancel(true)
                .setOnlyAlertOnce(true);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            b.setTimeoutAfter(8_000);
        }
        try {
            Notification notificacao = b.build();
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm.notify(ID_NOTIFICACAO, notificacao);
            } else {
                synchronized (SemaforoBolinha.class) {
                    HANDLER.removeCallbacks(EXPIRAR_NOTIFICACAO);
                    contextoExpiracao = ctx.getApplicationContext();
                    nm.notify(ID_NOTIFICACAO, notificacao);
                    HANDLER.postDelayed(EXPIRAR_NOTIFICACAO, 8_000);
                }
            }
        } catch (Exception ignored) {
        }
    }
}
