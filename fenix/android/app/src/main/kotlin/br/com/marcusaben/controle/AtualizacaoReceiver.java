package br.com.marcusaben.controle;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/**
 * Toque na notificacao "Atualizacao pronta" (abre o instalador
 * do sistema apos reconferir o hash), fim de atualizacao do
 * proprio app e reinicio do aparelho (reagenda a verificacao
 * periodica e limpa a pronta que ja foi instalada).
 */
public class AtualizacaoReceiver extends BroadcastReceiver {
    static final String ACAO_INSTALAR =
            "br.com.marcusaben.controle.ATUALIZACAO_INSTALAR";

    @Override
    public void onReceive(Context context, Intent intent) {
        String acao = intent == null ? null : intent.getAction();
        if (ACAO_INSTALAR.equals(acao)) {
            if (!BuildConfig.AUTO_UPDATE_ENABLED) return;
            // Rehash fora da thread principal.
            final Context app = context.getApplicationContext();
            final PendingResult pendente = goAsync();
            new Thread(() -> {
                try {
                    AtualizacaoAutomatica.instalarPronta(app);
                } finally {
                    pendente.finish();
                }
            }).start();
            return;
        }
        if (Intent.ACTION_MY_PACKAGE_REPLACED.equals(acao)
                || Intent.ACTION_BOOT_COMPLETED.equals(acao)) {
            // v69: atualizacao/boot e quando o servico de
            // acessibilidade costuma ficar habilitado sem
            // vincular. Vigia periodico + verificacao em 2 min:
            // religou sozinho, silencio; nao religou, aviso de
            // um toque em vez de turno perdido.
            LeitorWatchdogJobService.agendarPeriodico(context);
            LeitorWatchdogJobService.agendarVerificacao(
                    context, 120000);
            AtualizacaoAutomatica.aoAtualizarOuReiniciar(
                    context.getApplicationContext());
        }
    }
}
