package br.com.marcusaben.controle;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

/** Canal do lembrete de encerramento (agendar + permissão). */
public class LembreteChannel {
    private static final String CHANNEL = "br.com.marcusaben.controle/lembrete";
    private static final int REQ_NOTIFICACAO = 1302;
    private final Activity activity;
    private MethodChannel.Result resultadoPermissao;

    public LembreteChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler((call, result) -> {
            if ("agendar".equals(call.method)) {
                boolean ativo = Boolean.TRUE.equals(call.argument("ativo"));
                int hora = call.argument("hora");
                int minuto = call.argument("minuto");
                LembreteReceiver.agendar(activity, ativo, hora, minuto);
                result.success(null);
            } else if ("pedirPermissao".equals(call.method)) {
                if (Build.VERSION.SDK_INT < 33
                        || ContextCompat.checkSelfPermission(activity,
                                Manifest.permission.POST_NOTIFICATIONS)
                                == PackageManager.PERMISSION_GRANTED) {
                    result.success(true);
                } else {
                    resultadoPermissao = result;
                    ActivityCompat.requestPermissions(activity,
                            new String[]{Manifest.permission.POST_NOTIFICATIONS},
                            REQ_NOTIFICACAO);
                }
            } else {
                result.notImplemented();
            }
        });
    }

    public boolean onRequestPermissionsResult(int requestCode,
            @NonNull String[] permissions, @NonNull int[] grantResults) {
        if (requestCode != REQ_NOTIFICACAO || resultadoPermissao == null) {
            return false;
        }
        boolean ok = grantResults.length > 0
                && grantResults[0] == PackageManager.PERMISSION_GRANTED;
        resultadoPermissao.success(ok);
        resultadoPermissao = null;
        return true;
    }
}
