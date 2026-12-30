package br.com.marcusaben.controle;

import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.provider.Settings;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.widget.TextView;

/**
 * Bolinha flutuante opcional (desligada por padrão): botão
 * redondo por cima dos outros apps. Toque abre o Controle;
 * arrastar muda de lugar (posição lembrada). A janela é só o
 * tamanho da bolinha e não recebe foco: nunca bloqueia toque
 * fora dela.
 *
 * Sem foreground service: se o Android matar o processo, a
 * bolinha some e volta na próxima abertura do app (a Conta e a
 * abertura sincronizam pela preferência salva). Limitação
 * declarada, não escondida.
 *
 * O sinal do semáforo (quando ligado) pinta a bolinha por
 * ~8 s e volta ao neutro sozinho. Cor + símbolo (✓ / ! / ✕),
 * nunca cor sozinha.
 */
public class BolinhaService extends Service {
    static final String EXTRA_SINAL = "sinal";
    static final String SINAL_NEUTRO = "neutro";
    static final String SINAL_VERDE = "verde";
    static final String SINAL_AMARELO = "amarelo";
    static final String SINAL_VERMELHO = "vermelho";

    private static final String PREFS = "controle";
    private static final long SINAL_VISIVEL_MS = 8_000;

    private WindowManager janela;
    private TextView bolinha;
    private WindowManager.LayoutParams params;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable voltarNeutro = () -> pintar(SINAL_NEUTRO);

    static boolean temPermissao(Context ctx) {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M
                || Settings.canDrawOverlays(ctx);
    }

    static void mostrar(Context ctx) {
        if (!temPermissao(ctx)) return;
        try {
            ctx.startService(new Intent(ctx, BolinhaService.class));
        } catch (Exception ignored) {
            // Segundo plano sem permissão de iniciar: a próxima
            // abertura do app sincroniza de novo.
        }
    }

    static void mostrarSinal(Context ctx, String sinal) {
        if (!temPermissao(ctx)) return;
        try {
            Intent i = new Intent(ctx, BolinhaService.class);
            i.putExtra(EXTRA_SINAL, sinal);
            ctx.startService(i);
        } catch (Exception ignored) {
        }
    }

    static void esconder(Context ctx) {
        try {
            ctx.stopService(new Intent(ctx, BolinhaService.class));
        } catch (Exception ignored) {
        }
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (!temPermissao(this)) {
            stopSelf();
            return START_NOT_STICKY;
        }
        if (bolinha == null) criarBolinha();
        if (bolinha != null) ajustarPosicao(true);
        String sinal = intent == null
                ? null : intent.getStringExtra(EXTRA_SINAL);
        if (sinal != null && !SINAL_NEUTRO.equals(sinal)) {
            pintar(sinal);
            handler.removeCallbacks(voltarNeutro);
            handler.postDelayed(voltarNeutro, SINAL_VISIVEL_MS);
        }
        return START_STICKY;
    }

    private void criarBolinha() {
        janela = (WindowManager) getSystemService(WINDOW_SERVICE);
        int tamanho = dp(56);
        bolinha = new TextView(this);
        bolinha.setTextColor(Color.WHITE);
        bolinha.setTextSize(22);
        bolinha.setGravity(Gravity.CENTER);
        bolinha.setContentDescription("Bolinha do Controle. Toque para abrir.");
        pintar(SINAL_NEUTRO);

        int tipo = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                : WindowManager.LayoutParams.TYPE_PHONE;
        params = new WindowManager.LayoutParams(
                tamanho, tamanho, tipo,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT);
        params.gravity = Gravity.TOP | Gravity.START;
        SharedPreferences prefs =
                getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        params.x = prefs.getInt("bolinha_x", dp(16));
        params.y = prefs.getInt("bolinha_y", dp(240));
        ajustarPosicao(true);
        bolinha.setOnTouchListener(new Arrastar());
        try {
            janela.addView(bolinha, params);
        } catch (Exception e) {
            bolinha = null;
            stopSelf();
        }
    }

    /**
     * Recupera coordenadas antigas ou fora da área útil após
     * rotação, mudança de resolução ou restauração do processo.
     * Mantém a bolinha inteira visível, longe das barras do sistema.
     */
    private void ajustarPosicao(boolean persistir) {
        if (janela == null || params == null) return;
        Point tela = new Point();
        try {
            janela.getDefaultDisplay().getRealSize(tela);
        } catch (Exception ignored) {
            tela.x = getResources().getDisplayMetrics().widthPixels;
            tela.y = getResources().getDisplayMetrics().heightPixels;
        }
        if (tela.x <= 0 || tela.y <= 0) return;

        int margem = dp(8);
        int topo = dp(32);
        int rodape = dp(64);
        int maxX = Math.max(0, tela.x - params.width - margem);
        int maxY = Math.max(0, tela.y - params.height - rodape);
        int minX = Math.min(margem, maxX);
        int minY = Math.min(topo, maxY);
        int x = Math.max(minX, Math.min(params.x, maxX));
        int y = Math.max(minY, Math.min(params.y, maxY));
        boolean mudou = x != params.x || y != params.y;
        params.x = x;
        params.y = y;

        if (persistir && mudou) {
            getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putInt("bolinha_x", x)
                    .putInt("bolinha_y", y)
                    .apply();
        }
        if (bolinha != null && bolinha.getParent() != null) {
            try {
                janela.updateViewLayout(bolinha, params);
            } catch (Exception ignored) {
            }
        }
    }

    @Override
    public void onConfigurationChanged(
            android.content.res.Configuration novaConfiguracao) {
        super.onConfigurationChanged(novaConfiguracao);
        ajustarPosicao(true);
    }

    private void pintar(String sinal) {
        if (bolinha == null) return;
        int cor;
        String simbolo;
        switch (sinal) {
            case SINAL_VERDE:
                cor = 0xFF2E7D32;
                simbolo = "✓";
                break;
            case SINAL_AMARELO:
                cor = 0xFFF9A825;
                simbolo = "!";
                break;
            case SINAL_VERMELHO:
                cor = 0xFFC62828;
                simbolo = "✕";
                break;
            default:
                cor = 0xFF37474F;
                simbolo = "C";
                break;
        }
        GradientDrawable fundo = new GradientDrawable();
        fundo.setShape(GradientDrawable.OVAL);
        fundo.setColor(cor);
        fundo.setStroke(dp(2), Color.WHITE);
        bolinha.setBackground(fundo);
        bolinha.setText(simbolo);
    }

    private void abrirApp() {
        Intent i = new Intent(this, MainActivity.class);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        try {
            startActivity(i);
        } catch (Exception ignored) {
        }
    }

    private int dp(int valor) {
        return Math.round(valor
                * getResources().getDisplayMetrics().density);
    }

    /** Arrastar move; toque curto (sem arrastar) abre o app. */
    private class Arrastar implements View.OnTouchListener {
        private int inicioX;
        private int inicioY;
        private float toqueX;
        private float toqueY;
        private long toqueEm;
        private boolean arrastou;

        @Override
        public boolean onTouch(View v, MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    inicioX = params.x;
                    inicioY = params.y;
                    toqueX = e.getRawX();
                    toqueY = e.getRawY();
                    toqueEm = System.currentTimeMillis();
                    arrastou = false;
                    return true;
                case MotionEvent.ACTION_MOVE:
                    int dx = Math.round(e.getRawX() - toqueX);
                    int dy = Math.round(e.getRawY() - toqueY);
                    if (Math.abs(dx) > dp(8) || Math.abs(dy) > dp(8)) {
                        arrastou = true;
                    }
                    if (arrastou) {
                        params.x = inicioX + dx;
                        params.y = inicioY + dy;
                        ajustarPosicao(false);
                    }
                    return true;
                case MotionEvent.ACTION_UP:
                    if (arrastou) {
                        getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                                .edit()
                                .putInt("bolinha_x", params.x)
                                .putInt("bolinha_y", params.y)
                                .apply();
                    } else if (System.currentTimeMillis() - toqueEm
                            < 400) {
                        abrirApp();
                    }
                    return true;
                default:
                    return false;
            }
        }
    }

    @Override
    public void onDestroy() {
        handler.removeCallbacks(voltarNeutro);
        if (bolinha != null && janela != null) {
            try {
                janela.removeView(bolinha);
            } catch (Exception ignored) {
            }
            bolinha = null;
        }
        super.onDestroy();
    }
}
