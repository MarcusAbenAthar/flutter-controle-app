package br.com.marcusaben.controle;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationManager;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

import java.util.HashMap;
import java.util.Map;

/// v81: localização APROXIMADA só para viés da busca de endereço
/// do Orçamento (bug Manaus: busca sem referência do motorista
/// devolvia homônimo longe). Última posição conhecida, sem
/// rastreio, sem gravar, sem enviar para servidor nosso — vai
/// só como lat/lon de viés na consulta Photon, igual ao viés
/// regional que já existia. Permissão pedida só com toque do
/// motorista na tela de Orçamento.
public class LocalizacaoChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/localizacao";
    private static final int REQ = 8101;
    private static final int REQ_PRECISA = 8102;
    private final Activity activity;
    private MethodChannel.Result permissaoPendente;

    public LocalizacaoChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler((call, result) -> {
            if ("ultimaLocalizacao".equals(call.method)) {
                result.success(ultima());
            } else if ("pedirPermissao".equals(call.method)) {
                if (temPermissao()) {
                    result.success(true);
                } else {
                    permissaoPendente = result;
                    ActivityCompat.requestPermissions(activity,
                            new String[]{Manifest.permission.ACCESS_COARSE_LOCATION},
                            REQ);
                }
            } else if ("temPermissao".equals(call.method)) {
                result.success(temPermissao());
            } else if ("temPermissaoPrecisa".equals(call.method)) {
                result.success(temPermissaoPrecisa());
            } else if ("pedirPermissaoPrecisa".equals(call.method)) {
                // Opt-in do leitor: so chega aqui pelo toque de
                // ligar a chave na Conta, depois da explicacao.
                if (temPermissaoPrecisa()) {
                    result.success(true);
                } else {
                    permissaoPendente = result;
                    ActivityCompat.requestPermissions(activity,
                            new String[]{
                                Manifest.permission.ACCESS_FINE_LOCATION,
                                Manifest.permission.ACCESS_COARSE_LOCATION},
                            REQ_PRECISA);
                }
            } else {
                result.notImplemented();
            }
        });
    }

    private boolean temPermissao() {
        return ContextCompat.checkSelfPermission(activity,
                Manifest.permission.ACCESS_COARSE_LOCATION)
                == PackageManager.PERMISSION_GRANTED;
    }

    private boolean temPermissaoPrecisa() {
        return ContextCompat.checkSelfPermission(activity,
                Manifest.permission.ACCESS_FINE_LOCATION)
                == PackageManager.PERMISSION_GRANTED;
    }

    private Map<String, Object> ultima() {
        if (!temPermissao()) return null;
        try {
            LocationManager lm = (LocationManager)
                    activity.getSystemService(Context.LOCATION_SERVICE);
            if (lm == null) return null;
            Location melhor = null;
            for (String provedor : new String[]{
                    LocationManager.NETWORK_PROVIDER,
                    LocationManager.PASSIVE_PROVIDER,
                    LocationManager.GPS_PROVIDER}) {
                try {
                    Location l = lm.getLastKnownLocation(provedor);
                    if (l != null && (melhor == null
                            || l.getTime() > melhor.getTime())) {
                        melhor = l;
                    }
                } catch (Exception ignored) {
                }
            }
            if (melhor == null) return null;
            Map<String, Object> mapa = new HashMap<>();
            mapa.put("lat", melhor.getLatitude());
            mapa.put("lon", melhor.getLongitude());
            return mapa;
        } catch (Exception e) {
            return null;
        }
    }

    public boolean onRequestPermissionsResult(int requestCode,
            String[] permissions, int[] grantResults) {
        if (requestCode != REQ && requestCode != REQ_PRECISA) {
            return false;
        }
        if (permissaoPendente != null) {
            // Precisa recusada (ou so aproximada liberada) =
            // false: a chave continua desligada e nada quebra.
            permissaoPendente.success(requestCode == REQ_PRECISA
                    ? temPermissaoPrecisa() : temPermissao());
            permissaoPendente = null;
        }
        return true;
    }
}
