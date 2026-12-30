package br.com.marcusaben.controle;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

/**
 * Canal da bolinha flutuante. A permissão de aparecer por cima
 * de outros apps só é pedida aqui, quando o motorista liga o
 * interruptor na Conta — nunca na abertura do app.
 */
public class BolinhaChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/bolinha";

    public BolinhaChannel(Activity activity, BinaryMessenger messenger) {
        new MethodChannel(messenger, CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    switch (call.method) {
                        case "monitoramentoLigado":
                            // Portão único do ligado/desligado:
                            // o Dart sincroniza a bolinha sem
                            // mostrar nada com ele desligado.
                            result.success(CorridaAccessibilityService
                                    .monitoramentoLigado(activity));
                            break;
                        case "permissao":
                            result.success(
                                    BolinhaService.temPermissao(activity));
                            break;
                        case "pedirPermissao":
                            pedirPermissao(activity);
                            result.success(null);
                            break;
                        case "mostrar":
                            BolinhaService.mostrar(activity);
                            result.success(null);
                            break;
                        case "esconder":
                            BolinhaService.esconder(activity);
                            result.success(null);
                            break;
                        default:
                            result.notImplemented();
                            break;
                    }
                });
    }

    private void pedirPermissao(Activity activity) {
        if (BolinhaService.temPermissao(activity)) return;
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return;
        try {
            Intent i = new Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + activity.getPackageName()));
            activity.startActivity(i);
        } catch (Exception e) {
            try {
                activity.startActivity(new Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION));
            } catch (Exception ignored) {
            }
        }
    }
}
