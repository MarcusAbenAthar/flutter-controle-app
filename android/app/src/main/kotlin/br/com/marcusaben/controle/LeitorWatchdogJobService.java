package br.com.marcusaben.controle;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.content.SharedPreferences;
import android.provider.Settings;

/**
 * Vigia do leitor (v69, rua 26/12 19:43).
 *
 * O que aconteceu: acessibilidade habilitada, serviço não
 * vinculado (atualização fora da Play/HyperOS matando em
 * segundo plano), nenhuma tela lida e nenhum aviso — o dia
 * fechou R$ 41,72 no app contra R$ 336,44/179,7 km na rua.
 * O "sem sinal" só aparecia ao abrir o app.
 *
 * Limite honesto do Android: nenhum app religa o próprio
 * serviço de acessibilidade sozinho (não há API; só o
 * motorista, desligando/ligando uma vez). O que dá pra fazer:
 * 1) se a instância está viva, acordar (heartbeat novo +
 *    persistente honesta);
 * 2) se morreu, avisar na hora com notificação de um toque
 *    pra tela de acessibilidade — nunca silêncio.
 *
 * JobScheduler periódico (mínimo do Android: 15 min) +
 * verificação curta após atualização/boot/queda. Trabalho
 * finito e leve: ler prefs e, no máximo, postar notificação.
 * HyperOS pode atrasar job em segundo plano; o aviso sai na
 * primeira janela que o sistema der.
 */
public class LeitorWatchdogJobService extends JobService {
    static final int JOB_PERIODICO = 6901;
    static final int JOB_VERIFICACAO = 6902;
    /** Heartbeat parado há mais que isto = sem sinal. */
    static final long LIMITE_SEM_SINAL_MS = 5L * 60 * 1000;

    /** Desligado de verdade (30/12/2026): vigia não acorda,
     *  não alerta e não republica nada. Religar reagenda. */
    static void cancelarJobs(Context ctx) {
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            js.cancel(JOB_PERIODICO);
            js.cancel(JOB_VERIFICACAO);
        } catch (Throwable ignored) {
        }
    }

    static void agendarPeriodico(Context ctx) {
        try {
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelarJobs(ctx);
                return;
            }
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            JobInfo job = new JobInfo.Builder(JOB_PERIODICO,
                    new ComponentName(ctx,
                            LeitorWatchdogJobService.class))
                    .setPeriodic(15L * 60 * 1000, 5L * 60 * 1000)
                    .setPersisted(true)
                    .build();
            js.schedule(job);
        } catch (Throwable ignored) {
        }
    }

    /** Verificação única com atraso (pós-atualização/boot/queda:
     *  dá tempo do sistema religar sozinho antes de alertar). */
    static void agendarVerificacao(Context ctx, long atrasoMs) {
        try {
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelarJobs(ctx);
                return;
            }
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            JobInfo job = new JobInfo.Builder(JOB_VERIFICACAO,
                    new ComponentName(ctx,
                            LeitorWatchdogJobService.class))
                    .setMinimumLatency(Math.max(0, atrasoMs))
                    .setOverrideDeadline(
                            Math.max(atrasoMs, 0) + 5L * 60 * 1000)
                    .setPersisted(true)
                    .build();
            js.schedule(job);
        } catch (Throwable ignored) {
        }
    }

    static boolean habilitadoNasConfiguracoes(Context ctx) {
        try {
            String habilitados = Settings.Secure.getString(
                    ctx.getContentResolver(),
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            if (habilitados == null) return false;
            String servico = ctx.getPackageName()
                    + "/.CorridaAccessibilityService";
            String servicoCompleto = ctx.getPackageName() + "/"
                    + ctx.getPackageName()
                    + ".CorridaAccessibilityService";
            return habilitados.contains(servico)
                    || habilitados.contains(servicoCompleto);
        } catch (Throwable e) {
            return false;
        }
    }

    /**
     * Confere o sinal agora. Devolve true se o leitor está
     * vinculado (ou foi acordado). Sem vínculo + habilitado +
     * monitoramento ligado + heartbeat velho = aviso de um
     * toque. Monitoramento desligado por escolha nunca alerta.
     */
    static boolean verificarAgora(Context ctx) {
        try {
            // Portão ANTES de recuperar/republicar: desligado
            // por escolha = quieto, sem alerta, sem persistente
            // "desligado", sem bolinha (30/12/2026). Limpa o que
            // uma versão anterior possa ter deixado na gaveta.
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                NotificacoesLeitor.cancelarTodasLeitor(ctx);
                BolinhaService.esconder(ctx);
                cancelarJobs(ctx);
                return false;
            }
            if (CorridaAccessibilityService.tentarRecuperar(ctx)) {
                // v71: volta confirmada fecha o episodio.
                LinhaTempoWatchdog.registrarVolta(ctx);
                NotificacoesLeitor.cancelarSemSinal(ctx);
                NotificacoesLeitor.mostrarPersistente(ctx);
                return true;
            }
            if (!habilitadoNasConfiguracoes(ctx)) {
                // Desligado nas configurações: estado conhecido,
                // a home/Conta mostram; sem alerta repetido.
                NotificacoesLeitor.cancelarSemSinal(ctx);
                NotificacoesLeitor.cancelarPersistente(ctx);
                return false;
            }
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            long heartbeat = prefs.getLong(
                    CorridaAccessibilityService.KEY_HEARTBEAT_MS, 0);
            long agora = System.currentTimeMillis();
            if (heartbeat > 0
                    && agora - heartbeat <= LIMITE_SEM_SINAL_MS) {
                // Pode estar religando (atualização/boot): a
                // próxima verificação decide. Sem falso alarme.
                return false;
            }
            // v71: morte silenciosa (kill sem onUnbind) abre
            // episodio com causa fechada; aviso inalterado.
            LinhaTempoWatchdog.registrarQueda(ctx,
                    "sem-sinal-hyperos");
            NotificacoesLeitor.mostrarSemSinal(ctx);
            NotificacoesLeitor.cancelarPersistente(ctx);
            return false;
        } catch (Throwable ignored) {
            return false;
        }
    }

    @Override
    public boolean onStartJob(JobParameters params) {
        // verificarAgora/agendarPeriodico respeitam o portão:
        // desligado, nada alerta, nada republica, nada reagenda.
        verificarAgora(this);
        agendarPeriodico(this);
        return false;
    }

    @Override
    public boolean onStopJob(JobParameters params) {
        return false;
    }
}
