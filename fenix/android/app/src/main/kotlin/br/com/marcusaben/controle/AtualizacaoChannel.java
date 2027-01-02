package br.com.marcusaben.controle;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;

import androidx.core.content.FileProvider;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Map;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodChannel;

/**
 * Atualizacao automatica (v24), sem custo: o Dart le o documento
 * Firestore configuracao/atualizacao (versionCode, versionName,
 * url HTTPS do APK, sha256) e, somente se o motorista tocar em
 * "Baixar e instalar", este canal baixa para o cache interno,
 * confere o SHA-256 (divergente = nao instala) e abre o
 * instalador do Android via FileProvider. Nunca baixa nem
 * instala sem o toque dele.
 */
public class AtualizacaoChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/atualizacao";
    private final Activity activity;
    private final Handler main = new Handler(Looper.getMainLooper());
    /** v46: progresso do download manual pra tela (percentual
     *  0-100, -1 = tamanho desconhecido). */
    private volatile EventChannel.EventSink progressoSink;

    public AtualizacaoChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new EventChannel(messenger,
                "br.com.marcusaben.controle/atualizacao_progresso")
                .setStreamHandler(new EventChannel.StreamHandler() {
                    @Override
                    public void onListen(Object arguments,
                                         EventChannel.EventSink events) {
                        progressoSink = events;
                    }

                    @Override
                    public void onCancel(Object arguments) {
                        progressoSink = null;
                    }
                });
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler(
                (call, result) -> {
            switch (call.method) {
                case "versaoApp": {
                    Map<String, Object> v = new HashMap<>();
                    try {
                        PackageInfo info = activity.getPackageManager()
                                .getPackageInfo(
                                        activity.getPackageName(), 0);
                        long codigo = Build.VERSION.SDK_INT >= 28
                                ? info.getLongVersionCode()
                                : info.versionCode;
                        v.put("versionCode", (int) codigo);
                        v.put("versionName",
                                info.versionName == null
                                        ? "" : info.versionName);
                    } catch (Exception e) {
                        v.put("versionCode", 0);
                        v.put("versionName", "");
                    }
                    result.success(v);
                    break;
                }
                case "podeInstalar":
                    result.success(podeInstalar());
                    break;
                case "abrirConfigInstalacao":
                    if (!BuildConfig.AUTO_UPDATE_ENABLED) {
                        result.success("indisponivel-na-loja");
                        break;
                    }
                    try {
                        Intent i = new Intent(
                                Settings
                                        .ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:"
                                        + activity.getPackageName()));
                        activity.startActivity(i);
                    } catch (Exception ignored) {
                        try {
                            activity.startActivity(new Intent(
                                    Settings.ACTION_SECURITY_SETTINGS));
                        } catch (Exception ignored2) {
                        }
                    }
                    result.success(null);
                    break;
                case "baixarEInstalar": {
                    if (!BuildConfig.AUTO_UPDATE_ENABLED) {
                        result.success("indisponivel-na-loja");
                        break;
                    }
                    String url = call.argument("url");
                    String sha = call.argument("sha256");
                    Integer codigo = call.argument("versionCode");
                    String nome = call.argument("versionName");
                    if (codigo != null && codigo > 0
                            && url != null && sha != null) {
                        // v63: segundo plano de verdade — trocar
                        // de app nao cancela; pronta notifica e
                        // instalar e toque dele.
                        AtualizacaoAutomatica.pedirDownloadManual(
                                activity, codigo,
                                nome == null ? "" : nome, url, sha);
                        result.success("baixando-fundo");
                        break;
                    }
                    new Thread(() -> {
                        String status = baixarEInstalar(url, sha);
                        main.post(() -> result.success(status));
                    }).start();
                    break;
                }
                // v41: automatica de verdade (verificar/baixar/
                // notificar sozinho; instalar so com toque).
                case "automaticaEstado":
                    result.success(
                            AtualizacaoAutomatica.estado(activity));
                    break;
                case "automaticaDefinir": {
                    if (!BuildConfig.AUTO_UPDATE_ENABLED) {
                        result.success(AtualizacaoAutomatica.estado(activity));
                        break;
                    }
                    Boolean ligado = call.argument("ligado");
                    AtualizacaoAutomatica.definirLigada(activity,
                            ligado == null || ligado);
                    result.success(
                            AtualizacaoAutomatica.estado(activity));
                    break;
                }
                case "verificarAutomatica": {
                    if (!BuildConfig.AUTO_UPDATE_ENABLED) {
                        result.success("indisponivel-na-loja");
                        break;
                    }
                    // v63: job persistido de seguranca — se o
                    // processo morrer trocando de app, o download
                    // continua/retoma em segundo plano.
                    AtualizacaoAutomatica.agendarDownload(activity);
                    Boolean forcar = call.argument("forcar");
                    new Thread(() -> {
                        String status = AtualizacaoAutomatica
                                .verificarEBaixar(activity,
                                        forcar != null && forcar);
                        main.post(() -> result.success(status));
                    }).start();
                    break;
                }
                case "tentarNotificarPronta":
                    result.success(AtualizacaoAutomatica
                            .tentarNotificar(activity));
                    break;
                case "instalarPronta":
                    if (!BuildConfig.AUTO_UPDATE_ENABLED) {
                        result.success("indisponivel-na-loja");
                        break;
                    }
                    new Thread(() -> {
                        String status = AtualizacaoAutomatica
                                .instalarPronta(activity);
                        main.post(() -> result.success(status));
                    }).start();
                    break;
                default:
                    result.notImplemented();
            }
        });
    }

    private void emitirProgresso(int pct) {
        EventChannel.EventSink sink = progressoSink;
        if (sink != null) {
            main.post(() -> {
                try {
                    sink.success(pct);
                } catch (Throwable ignored) {
                }
            });
        }
    }

    private boolean podeInstalar() {
        return BuildConfig.AUTO_UPDATE_ENABLED
                && (Build.VERSION.SDK_INT < 26
                || activity.getPackageManager()
                        .canRequestPackageInstalls());
    }

    /** Retorna "instalando", "sem-permissao", "hash-divergente",
     *  "url-invalida" ou "erro: <classe>: <mensagem>". */
    private String baixarEInstalar(String urlTexto, String shaEsperado) {
        if (!BuildConfig.AUTO_UPDATE_ENABLED) return "indisponivel-na-loja";
        try {
            if (urlTexto == null || shaEsperado == null) {
                return "url-invalida";
            }
            URL url = new URL(urlTexto);
            if (!"https".equalsIgnoreCase(url.getProtocol())) {
                return "url-invalida";
            }
            if (!podeInstalar()) return "sem-permissao";
            File dir = new File(activity.getCacheDir(), "atualizacoes");
            if (!dir.exists() && !dir.mkdirs()) {
                return "erro: IOException: cache indisponivel";
            }
            File apk = new File(dir, "controle-atualizacao.apk");
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            HttpURLConnection conn =
                    (HttpURLConnection) url.openConnection();
            conn.setConnectTimeout(30000);
            conn.setReadTimeout(120000);
            conn.setInstanceFollowRedirects(true);
            int codigo = conn.getResponseCode();
            if (codigo < 200 || codigo >= 300) {
                return "erro: HTTP " + codigo;
            }
            long total = conn.getContentLengthLong();
            emitirProgresso(total > 0 ? 0 : -1);
            long baixados = 0;
            int ultimoPct = -2;
            long ultimoEmitido = 0;
            try (InputStream in = conn.getInputStream();
                 FileOutputStream out = new FileOutputStream(apk)) {
                byte[] buffer = new byte[64 * 1024];
                int lidos;
                while ((lidos = in.read(buffer)) != -1) {
                    baixados += lidos;
                    // v82 (auditoria v81, Proximo ciclo): teto
                    // no stream do download manual tambem.
                    if (baixados > 200L * 1024 * 1024) {
                        out.close();
                        //noinspection ResultOfMethodCallIgnored
                        apk.delete();
                        return "erro: tamanho-excedido";
                    }
                    out.write(buffer, 0, lidos);
                    digest.update(buffer, 0, lidos);
                    int pct = total > 0
                            ? (int) Math.min(100, baixados * 100 / total)
                            : -1;
                    long agora = System.currentTimeMillis();
                    if (pct != ultimoPct
                            && (pct - ultimoPct >= 2
                                    || agora - ultimoEmitido >= 1000)) {
                        ultimoPct = pct;
                        ultimoEmitido = agora;
                        emitirProgresso(pct);
                    }
                }
            } finally {
                conn.disconnect();
            }
            StringBuilder hex = new StringBuilder();
            for (byte b : digest.digest()) {
                hex.append(String.format("%02x", b));
            }
            if (!hex.toString().equalsIgnoreCase(shaEsperado.trim())) {
                // Hash divergente: apaga e NAO instala.
                //noinspection ResultOfMethodCallIgnored
                apk.delete();
                return "hash-divergente";
            }
            Uri uri = FileProvider.getUriForFile(activity,
                    activity.getPackageName() + ".fileprovider", apk);
            Intent instalar = new Intent(Intent.ACTION_VIEW);
            instalar.setDataAndType(uri,
                    "application/vnd.android.package-archive");
            instalar.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION
                    | Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(instalar);
            return "instalando";
        } catch (Exception e) {
            return "erro: " + e.getClass().getSimpleName()
                    + (e.getMessage() == null ? "" : ": " + e.getMessage());
        }
    }
}
