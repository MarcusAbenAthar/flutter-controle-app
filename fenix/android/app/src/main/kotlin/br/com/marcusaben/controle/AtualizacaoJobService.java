package br.com.marcusaben.controle;

import android.app.job.JobParameters;
import android.app.job.JobService;

/**
 * Verificacao periodica da atualizacao (v41) e, desde a v63,
 * download em segundo plano de verdade: job unico persistido
 * com rede/bateria, que continua mesmo trocando de app e
 * retoma o .part se o processo morrer. Teto de tentativas
 * com backoff exponencial — trabalho finito, sem drenar.
 * Nao instala nada: baixa, confere e notifica fora de corrida.
 */
public class AtualizacaoJobService extends JobService {
    @Override
    public boolean onStartJob(JobParameters params) {
        if (!BuildConfig.AUTO_UPDATE_ENABLED) {
            jobFinished(params, false);
            return false;
        }
        boolean download = params.getJobId()
                == AtualizacaoAutomatica.JOB_DOWNLOAD;
        new Thread(() -> {
            boolean reagendar = false;
            try {
                if (download) {
                    String status = AtualizacaoAutomatica
                            .executarDownloadPendente(
                                    getApplicationContext());
                    reagendar = status != null
                            && status.startsWith("erro")
                            && AtualizacaoAutomatica
                                    .registrarTentativaDownload(
                                            getApplicationContext());
                } else {
                    AtualizacaoAutomatica.verificarEBaixar(
                            getApplicationContext(), false);
                }
            } catch (Throwable ignored) {
                reagendar = download && AtualizacaoAutomatica
                        .registrarTentativaDownload(
                                getApplicationContext());
            } finally {
                jobFinished(params, reagendar);
            }
        }).start();
        return true; // trabalho continua na thread
    }

    @Override
    public boolean onStopJob(JobParameters params) {
        // Download interrompido pelo sistema reagenda (retoma
        // o .part); periodico espera a proxima janela.
        return params.getJobId()
                == AtualizacaoAutomatica.JOB_DOWNLOAD;
    }
}
