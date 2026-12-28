package br.com.marcusaben.controle;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** v25: acao da notificacao persistente liga/desliga o
 *  monitoramento sem abrir o app (economia de bateria fora de
 *  servico). So inverte a preferencia e republica a persistente. */
public class MonitoramentoReceiver extends BroadcastReceiver {
    static final String ACAO_ALTERNAR =
            "br.com.marcusaben.controle.ALTERNAR_MONITORAMENTO";
    // v30: a acao carrega o estado DESEJADO, nao "inverte o
    // atual". Notificacao velha (postada antes de atualizar ou
    // de mexer no interruptor) invertia o estado errado e
    // desligava sozinha na pratica. Sem o extra (notificacao
    // de versao anterior), nao mexe em nada: so republica.
    static final String EXTRA_ESTADO_DESEJADO = "estado_desejado";

    @Override
    public void onReceive(Context ctx, Intent intent) {
        try {
            if (intent != null
                    && intent.hasExtra(EXTRA_ESTADO_DESEJADO)) {
                boolean desejado = intent.getBooleanExtra(
                        EXTRA_ESTADO_DESEJADO, true);
                CorridaAccessibilityService.definirMonitoramento(
                        ctx, desejado, "notificacao");
            }
            NotificacoesLeitor.mostrarPersistente(ctx);
        } catch (Throwable ignored) {
        }
    }
}
