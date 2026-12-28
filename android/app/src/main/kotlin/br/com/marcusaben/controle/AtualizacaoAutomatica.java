package br.com.marcusaben.controle;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.job.JobInfo;
import android.app.job.JobScheduler;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import androidx.core.content.FileProvider;

import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.Source;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;

/**
 * Atualizacao automatica de verdade (v41), fora da Play Store.
 *
 * O que o Android permite sem Play Store/device owner:
 * verificar sozinho (ao abrir + JobScheduler periodico com rede
 * e bateria nao baixa), baixar o APK em segundo plano, conferir
 * SHA-256 e pacote/versao, e avisar "pronta - toque pra
 * instalar". O que NAO permite: instalar em silencio. A
 * confirmacao do instalador do sistema continua existindo e a
 * tela diz isso sem prometer o que nao da.
 *
 * Nunca interrompe corrida: com sinal forte aceita/andamento
 * recente e monitoramento ligado, o download pode terminar mas
 * a notificacao espera (job adiado de 15 em 15 min + tentativa
 * ao voltar ao app/processar a fila) ate fechar/ficar ocioso.
 * Instalacao nunca comeca sozinha.
 */
public class AtualizacaoAutomatica {
    static final String KEY_LIGADA = "atualizacao_automatica_v41";
    private static final String KEY_ULTIMA_VERIFICACAO_MS =
            "atualizacao_ultima_verificacao_ms";
    private static final String KEY_PRONTA_CODIGO =
            "atualizacao_pronta_codigo";
    private static final String KEY_PRONTA_NOME =
            "atualizacao_pronta_nome";
    private static final String KEY_PRONTA_URL =
            "atualizacao_pronta_url";
    private static final String KEY_PRONTA_SHA =
            "atualizacao_pronta_sha256";
    private static final String KEY_PRONTA_ARQUIVO =
            "atualizacao_pronta_arquivo";
    private static final String KEY_NOTIFICADA_MS =
            "atualizacao_notificada_ms";
    private static final String KEY_NOTIFICADO_CODIGO =
            "atualizacao_notificado_codigo";
    private static final String KEY_ULTIMO_STATUS =
            "atualizacao_ultimo_status";
    // v46: download em andamento (notificacao com progresso).
    private static final String KEY_BAIXANDO_CODIGO =
            "atualizacao_baixando_codigo";
    private static final String KEY_BAIXANDO_NOME =
            "atualizacao_baixando_nome";
    private static final String KEY_BAIXANDO_PERCENTUAL =
            "atualizacao_baixando_percentual";
    private static final String KEY_BAIXANDO_INICIO_MS =
            "atualizacao_baixando_inicio_ms";

    static final int JOB_PERIODICO = 4101;
    static final int JOB_ADIADO = 4102;
    // v63: download em segundo plano de verdade (trocar de app
    // nao cancela; processo morto retoma pelo job persistido).
    static final int JOB_DOWNLOAD = 4104;
    private static final String KEY_MANUAL_CODIGO =
            "atualizacao_manual_codigo";
    private static final String KEY_MANUAL_NOME =
            "atualizacao_manual_nome";
    private static final String KEY_MANUAL_URL =
            "atualizacao_manual_url";
    private static final String KEY_MANUAL_SHA =
            "atualizacao_manual_sha256";
    private static final String KEY_DOWNLOAD_TENTATIVAS =
            "atualizacao_download_tentativas";
    /** Teto de tentativas do job: trabalho finito, sem drenar. */
    static final int MAX_TENTATIVAS_DOWNLOAD = 5;
    private static final int ID_NOTIFICACAO = 4103;
    private static final String CANAL = "atualizacao_pronta";
    private static final String CANAL_BAIXANDO =
            "atualizacao_baixando";
    /** Notificacao de baixando presa (processo morreu no meio)
     *  expira sozinha: timeout na notificacao + limpeza ao
     *  abrir/reiniciar se o registro passar disso sem download
     *  vivo neste processo. */
    private static final long BAIXANDO_PRESA_MS = 30L * 60 * 1000;
    /** Progresso com moderacao: no maximo a cada 2 pontos
     *  percentuais ou 3 s (o que vier depois), nunca por byte. */
    private static final int PROGRESSO_PASSO_PCT = 2;
    private static final long PROGRESSO_INTERVALO_MS = 3000;
    private static volatile boolean baixandoAgora = false;
    /** Verificacao periodica: 6h com janela flexivel de 1h,
     *  so com rede e bateria nao baixa (JobScheduler decide o
     *  momento exato; nao acorda o aparelho a toa). */
    private static final long PERIODO_MS = 6L * 60 * 60 * 1000;
    private static final long FLEX_MS = 60L * 60 * 1000;
    /** Ao abrir/voltar, no maximo uma verificacao a cada 30 min. */
    private static final long THROTTLE_MS = 30L * 60 * 1000;
    /** Sinal aceita/andamento mais novo que isso = corrida
     *  provavelmente aberta; nao notifica. Janela larga de
     *  proposito: corrida de 1h sem tela de encerramento vista
     *  continua protegida; encerrada/espera libera na hora. */
    private static final long CORRIDA_ABERTA_MS = 90L * 60 * 1000;
    /** Nao repetir a notificacao da mesma versao antes disso. */
    private static final long RENOTIFICAR_MS = 6L * 60 * 60 * 1000;

    private static final Object TRAVA = new Object();

    private static SharedPreferences prefs(Context ctx) {
        return ctx.getSharedPreferences(
                CorridaAccessibilityService.PREFS, Context.MODE_PRIVATE);
    }

    /** O mecanismo externo existe apenas na distribuicao direta. */
    static boolean habilitada(Context ctx) {
        return BuildConfig.AUTO_UPDATE_ENABLED;
    }

    /** Padrao ligado na distribuicao direta; a chave da Conta grava "0"/"1". */
    static boolean ligada(Context ctx) {
        return habilitada(ctx)
                && !"0".equals(prefs(ctx).getString(KEY_LIGADA, "1"));
    }

    static void definirLigada(Context ctx, boolean ligado) {
        if (!habilitada(ctx)) return;
        prefs(ctx).edit().putString(KEY_LIGADA, ligado ? "1" : "0")
                .commit();
        if (ligado) {
            agendar(ctx);
        } else {
            cancelarJobs(ctx);
            cancelarNotificacao(ctx);
            limparBaixando(ctx);
        }
    }

    static void agendar(Context ctx) {
        if (!ligada(ctx)) return;
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            JobInfo job = new JobInfo.Builder(JOB_PERIODICO,
                    new ComponentName(ctx,
                            AtualizacaoJobService.class))
                    .setPeriodic(PERIODO_MS, FLEX_MS)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setRequiresBatteryNotLow(true)
                    .setPersisted(true)
                    .build();
            js.schedule(job);
        } catch (Throwable ignored) {
            // Sem job, a verificacao ao abrir continua valendo.
        }
    }

    /** Reavalia em 15 min se a corrida ja fechou (so quando ha
     *  atualizacao pronta esperando ocioso). */
    private static void agendarReavaliacao(Context ctx) {
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            JobInfo job = new JobInfo.Builder(JOB_ADIADO,
                    new ComponentName(ctx,
                            AtualizacaoJobService.class))
                    .setMinimumLatency(15L * 60 * 1000)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setRequiresBatteryNotLow(true)
                    .setPersisted(true)
                    .build();
            js.schedule(job);
        } catch (Throwable ignored) {
        }
    }

    /** v63: job unico persistido pra baixar fora do primeiro
     *  plano. Rede obrigatoria, bateria nao baixa, backoff
     *  exponencial com teto de tentativas no JobService. */
    static void agendarDownload(Context ctx) {
        if (!habilitada(ctx)) return;
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js == null) return;
            JobInfo job = new JobInfo.Builder(JOB_DOWNLOAD,
                    new ComponentName(ctx,
                            AtualizacaoJobService.class))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setRequiresBatteryNotLow(true)
                    .setPersisted(true)
                    .setBackoffCriteria(30000,
                            JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                    .build();
            js.schedule(job);
        } catch (Throwable ignored) {
        }
    }

    /** v63: pedido manual vira download em segundo plano:
     *  grava o alvo, marca baixando (Conta acompanha) e agenda
     *  o job. Instalar continua sendo toque dele na pronta. */
    static void pedirDownloadManual(Context ctx, int codigo,
                                    String nome, String url,
                                    String sha) {
        if (!habilitada(ctx)) return;
        prefs(ctx).edit()
                .putInt(KEY_MANUAL_CODIGO, codigo)
                .putString(KEY_MANUAL_NOME, nome)
                .putString(KEY_MANUAL_URL, url)
                .putString(KEY_MANUAL_SHA, sha)
                .putInt(KEY_DOWNLOAD_TENTATIVAS, 0)
                .commit();
        registrarBaixando(ctx, codigo, nome, -1);
        notificarBaixando(ctx, codigo, nome, -1);
        agendarDownload(ctx);
    }

    static boolean temDownloadManualPendente(Context ctx) {
        return prefs(ctx).getInt(KEY_MANUAL_CODIGO, 0)
                > codigoInstalado(ctx);
    }

    /** Executa o download pendente (manual ou automatico).
     *  Devolve status; erro = job pode reagendar ate o teto. */
    static String executarDownloadPendente(Context ctx) {
        if (!habilitada(ctx)) return "indisponivel-na-loja";
        synchronized (TRAVA) {
            SharedPreferences p = prefs(ctx);
            int codigo = p.getInt(KEY_MANUAL_CODIGO, 0);
            if (codigo > codigoInstalado(ctx)) {
                String nome = p.getString(KEY_MANUAL_NOME, "");
                String url = p.getString(KEY_MANUAL_URL, "");
                String sha = p.getString(KEY_MANUAL_SHA, "");
                if (url == null || sha == null
                        || !url.startsWith("https://")
                        || !sha.matches("[0-9a-f]{64}")) {
                    limparManual(ctx);
                    return "erro: documento-invalido";
                }
                try {
                    if (prontaConfere(ctx, codigo, sha)) {
                        registrarStatus(ctx, "pronta");
                        limparManual(ctx);
                        tentarNotificar(ctx);
                        return "pronta";
                    }
                    String status = baixar(ctx, codigo, nome, url, sha);
                    registrarStatus(ctx, status);
                    if ("pronta".equals(status)
                            || "hash-divergente".equals(status)
                            || "pacote-divergente".equals(status)) {
                        limparManual(ctx);
                    }
                    if ("pronta".equals(status)) {
                        tentarNotificar(ctx);
                    }
                    return status;
                } catch (Exception e) {
                    String status = "erro: "
                            + e.getClass().getSimpleName();
                    registrarStatus(ctx, status);
                    return status;
                }
            }
            return verificarEBaixar(ctx, true);
        }
    }

    private static void limparManual(Context ctx) {
        prefs(ctx).edit().remove(KEY_MANUAL_CODIGO)
                .remove(KEY_MANUAL_NOME).remove(KEY_MANUAL_URL)
                .remove(KEY_MANUAL_SHA)
                .putInt(KEY_DOWNLOAD_TENTATIVAS, 0).apply();
    }

    /** Conta tentativa do job; true = ainda pode reagendar. */
    static boolean registrarTentativaDownload(Context ctx) {
        SharedPreferences p = prefs(ctx);
        int n = p.getInt(KEY_DOWNLOAD_TENTATIVAS, 0) + 1;
        p.edit().putInt(KEY_DOWNLOAD_TENTATIVAS, n).apply();
        return n < MAX_TENTATIVAS_DOWNLOAD;
    }

    private static void cancelarJobs(Context ctx) {
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js != null) {
                js.cancel(JOB_PERIODICO);
                js.cancel(JOB_ADIADO);
            }
        } catch (Throwable ignored) {
        }
    }

    /** Cancela tambem o job de download, usado ao migrar para o flavor loja. */
    private static void cancelarTodosJobs(Context ctx) {
        cancelarJobs(ctx);
        try {
            JobScheduler js = (JobScheduler) ctx.getSystemService(
                    Context.JOB_SCHEDULER_SERVICE);
            if (js != null) js.cancel(JOB_DOWNLOAD);
        } catch (Throwable ignored) {
        }
    }

    static int codigoInstalado(Context ctx) {
        try {
            PackageInfo info = ctx.getPackageManager()
                    .getPackageInfo(ctx.getPackageName(), 0);
            long codigo = Build.VERSION.SDK_INT >= 28
                    ? info.getLongVersionCode() : info.versionCode;
            return (int) codigo;
        } catch (Exception e) {
            return 0;
        }
    }

    static boolean podeInstalar(Context ctx) {
        return Build.VERSION.SDK_INT < 26
                || ctx.getPackageManager().canRequestPackageInstalls();
    }

    /** Corrida provavelmente aberta agora: monitoramento ligado
     *  e ultimo sinal forte aceita/andamento recente. Ultimo
     *  sinal encerrada/espera = ocioso, libera a notificacao. */
    static boolean corridaAbertaProvavel(Context ctx) {
        if (!CorridaAccessibilityService.monitoramentoLigado(ctx)) {
            return false;
        }
        SharedPreferences p = prefs(ctx);
        String sinal = p.getString(
                CorridaAccessibilityService.KEY_ULTIMO_SINAL_FORTE, "");
        long quando = p.getLong(
                CorridaAccessibilityService.KEY_ULTIMO_SINAL_FORTE_MS, 0);
        if (sinal == null || quando <= 0) return false;
        boolean aberta = sinal.startsWith("aceita")
                || sinal.startsWith("andamento");
        return aberta
                && System.currentTimeMillis() - quando <= CORRIDA_ABERTA_MS;
    }

    static Map<String, Object> estado(Context ctx) {
        // v63: pronta cujo arquivo sumiu nao e pronta; limpa
        // antes de reportar pra tela nao mostrar estado fantasma
        // junto de erro de instalacao.
        limparProntaSeArquivoSumiu(ctx);
        SharedPreferences p = prefs(ctx);
        Map<String, Object> e = new HashMap<>();
        e.put("ligada", ligada(ctx));
        e.put("prontaCodigo", p.getInt(KEY_PRONTA_CODIGO, 0));
        e.put("prontaNome", p.getString(KEY_PRONTA_NOME, ""));
        e.put("ultimaVerificacaoMs",
                p.getLong(KEY_ULTIMA_VERIFICACAO_MS, 0));
        e.put("ultimoStatus", p.getString(KEY_ULTIMO_STATUS, ""));
        e.put("corridaAberta", corridaAbertaProvavel(ctx));
        e.put("podeInstalar", podeInstalar(ctx));
        e.put("baixandoCodigo", p.getInt(KEY_BAIXANDO_CODIGO, 0));
        e.put("baixandoNome", p.getString(KEY_BAIXANDO_NOME, ""));
        e.put("baixandoPercentual",
                p.getInt(KEY_BAIXANDO_PERCENTUAL, -1));
        return e;
    }

    private static void registrarStatus(Context ctx, String status) {
        prefs(ctx).edit().putString(KEY_ULTIMO_STATUS, status).apply();
    }

    /**
     * Verifica o ponteiro Firestore e baixa em segundo plano se
     * houver versao maior. Roda fora da thread principal.
     * Status: "desligada", "throttle", "sem-atualizacao",
     * "pronta", "pronta-aguardando-corrida", "hash-divergente",
     * "pacote-divergente", "erro: ...".
     */
    static String verificarEBaixar(Context ctx, boolean forcar) {
        if (!ligada(ctx)) return "desligada";
        synchronized (TRAVA) {
            limparBaixandoPresa(ctx);
            if (!ligada(ctx)) return "desligada";
            long agora = System.currentTimeMillis();
            long ultima = prefs(ctx).getLong(KEY_ULTIMA_VERIFICACAO_MS, 0);
            if (!forcar && agora - ultima < THROTTLE_MS) {
                // Mesmo no throttle, uma pronta esperando ocioso
                // pode notificar agora se a corrida fechou.
                tentarNotificar(ctx);
                return "throttle";
            }
            prefs(ctx).edit()
                    .putLong(KEY_ULTIMA_VERIFICACAO_MS, agora).apply();
            try {
                Map<String, Object> doc = buscarDocumento(ctx);
                if (doc == null) {
                    registrarStatus(ctx, "sem-documento");
                    return "sem-atualizacao";
                }
                Object codigoObj = doc.get("versionCode");
                int codigo = codigoObj instanceof Number
                        ? ((Number) codigoObj).intValue() : 0;
                String nome = doc.get("versionName") instanceof String
                        ? ((String) doc.get("versionName")).trim() : "";
                String url = doc.get("url") instanceof String
                        ? ((String) doc.get("url")).trim() : "";
                String sha = doc.get("sha256") instanceof String
                        ? ((String) doc.get("sha256")).trim()
                                .toLowerCase() : "";
                if (codigo <= codigoInstalado(ctx)) {
                    limparProntaSeObsoleta(ctx);
                    registrarStatus(ctx, "sem-atualizacao");
                    return "sem-atualizacao";
                }
                if (nome.isEmpty() || !url.startsWith("https://")
                        || !sha.matches("[0-9a-f]{64}")) {
                    registrarStatus(ctx, "documento-invalido");
                    return "erro: documento-invalido";
                }
                // Ja baixada e conferida? Reconfere o arquivo em
                // vez de baixar 28 MB de novo.
                if (prontaConfere(ctx, codigo, sha)) {
                    // v63: sucesso limpa erro residual anterior.
                    registrarStatus(ctx, "pronta");
                    return tentarNotificar(ctx)
                            ? "pronta" : "pronta-aguardando-corrida";
                }
                String status = baixar(ctx, codigo, nome, url, sha);
                registrarStatus(ctx, status);
                if (!"pronta".equals(status)) return status;
                return tentarNotificar(ctx)
                        ? "pronta" : "pronta-aguardando-corrida";
            } catch (Exception e) {
                String status = "erro: " + e.getClass().getSimpleName()
                        + (e.getMessage() == null
                                ? "" : ": " + e.getMessage());
                registrarStatus(ctx, status);
                return status;
            }
        }
    }

    /** Le configuracao/atualizacao com o login ja existente no
     *  aparelho (anonimo/Google); sem usuario, entra anonimo
     *  como o app faz. Fonte SERVER: cache velho nao decide. */
    private static Map<String, Object> buscarDocumento(Context ctx)
            throws Exception {
        if (FirebaseApp.getApps(ctx).isEmpty()) {
            FirebaseApp.initializeApp(ctx);
        }
        FirebaseAuth auth = FirebaseAuth.getInstance();
        if (auth.getCurrentUser() == null) {
            Tasks.await(auth.signInAnonymously(), 20, TimeUnit.SECONDS);
        }
        DocumentSnapshot doc = Tasks.await(
                FirebaseFirestore.getInstance()
                        .collection("configuracao")
                        .document("atualizacao")
                        .get(Source.SERVER),
                30, TimeUnit.SECONDS);
        return doc != null && doc.exists() ? doc.getData() : null;
    }

    private static File arquivoPronto(Context ctx) {
        String caminho = prefs(ctx).getString(KEY_PRONTA_ARQUIVO, "");
        return caminho == null || caminho.isEmpty()
                ? null : new File(caminho);
    }

    /** Pronta salva confere codigo, hash do arquivo e pacote. */
    private static boolean prontaConfere(Context ctx, int codigo,
                                        String sha) {
        SharedPreferences p = prefs(ctx);
        if (p.getInt(KEY_PRONTA_CODIGO, 0) != codigo) return false;
        if (!sha.equals(p.getString(KEY_PRONTA_SHA, ""))) return false;
        File apk = arquivoPronto(ctx);
        return apk != null && apk.isFile()
                && sha.equals(sha256DoArquivo(apk))
                && pacoteConfere(ctx, apk, codigo);
    }

    private static void limparProntaSeObsoleta(Context ctx) {
        SharedPreferences p = prefs(ctx);
        int pronta = p.getInt(KEY_PRONTA_CODIGO, 0);
        if (pronta > 0 && pronta <= codigoInstalado(ctx)) {
            File apk = arquivoPronto(ctx);
            if (apk != null) {
                //noinspection ResultOfMethodCallIgnored
                apk.delete();
            }
            p.edit().remove(KEY_PRONTA_CODIGO).remove(KEY_PRONTA_NOME)
                    .remove(KEY_PRONTA_URL).remove(KEY_PRONTA_SHA)
                    .remove(KEY_PRONTA_ARQUIVO).apply();
            cancelarNotificacao(ctx);
        }
    }

    /** v63: descarta a pronta inteira (prefs, arquivo e
     *  notificacao) registrando o motivo. Pronta invalida nao
     *  pode continuar aparecendo como "baixada e conferida"
     *  ao lado da mensagem de erro. */
    private static void limparPronta(Context ctx, String status) {
        File apk = arquivoPronto(ctx);
        if (apk != null) {
            //noinspection ResultOfMethodCallIgnored
            apk.delete();
        }
        prefs(ctx).edit().remove(KEY_PRONTA_CODIGO)
                .remove(KEY_PRONTA_NOME).remove(KEY_PRONTA_URL)
                .remove(KEY_PRONTA_SHA).remove(KEY_PRONTA_ARQUIVO)
                .putString(KEY_ULTIMO_STATUS, status).commit();
        cancelarNotificacao(ctx);
    }

    private static void limparProntaSeArquivoSumiu(Context ctx) {
        SharedPreferences p = prefs(ctx);
        int pronta = p.getInt(KEY_PRONTA_CODIGO, 0);
        if (pronta <= 0) return;
        File apk = arquivoPronto(ctx);
        if (apk == null || !apk.isFile()) {
            limparPronta(ctx, "sem-pronta");
        }
    }

    /** Baixa para .part, confere hash e pacote; divergente apaga
     *  e nunca vira pronta nem notificacao de pronta. v46:
     *  durante o download, notificacao silenciosa "Baixando
     *  atualizacao vX..." com progresso (mesmo ID da pronta: ao
     *  terminar ela e substituida pela de pronta, ou some se a
     *  pronta tiver que esperar a corrida fechar). Falha =
     *  silencio + status na Conta (menos irritante dirigindo;
     *  a proxima verificacao tenta de novo sozinha). */
    private static String baixar(Context ctx, int codigo, String nome,
                                 String urlTexto, String shaEsperado)
            throws Exception {
        File dir = new File(ctx.getCacheDir(), "atualizacoes");
        if (!dir.exists() && !dir.mkdirs()) {
            return "erro: cache-indisponivel";
        }
        File parcial = new File(dir,
                "controle-atualizacao-v" + codigo + ".apk.part");
        File apk = new File(dir,
                "controle-atualizacao-v" + codigo + ".apk");
        // v63: retoma .part interrompido (troca de app/processo
        // morto) com Range; servidor que ignora Range (200)
        // recomeca do zero. Teto de sanidade no parcial.
        long jaBaixados = parcial.isFile() ? parcial.length() : 0;
        if (jaBaixados > 200L * 1024 * 1024) {
            //noinspection ResultOfMethodCallIgnored
            parcial.delete();
            jaBaixados = 0;
        }
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        HttpURLConnection conn =
                (HttpURLConnection) new URL(urlTexto).openConnection();
        conn.setConnectTimeout(30000);
        conn.setReadTimeout(120000);
        conn.setInstanceFollowRedirects(true);
        if (jaBaixados > 0) {
            conn.setRequestProperty("Range", "bytes=" + jaBaixados + "-");
        }
        int http = conn.getResponseCode();
        if (http < 200 || http >= 300) return "erro: HTTP " + http;
        boolean retomou = jaBaixados > 0 && http == 206;
        if (jaBaixados > 0 && !retomou) jaBaixados = 0;
        if (retomou) {
            try (InputStream anterior = new FileInputStream(parcial)) {
                byte[] buffer = new byte[64 * 1024];
                int lidos;
                while ((lidos = anterior.read(buffer)) != -1) {
                    digest.update(buffer, 0, lidos);
                }
            }
        }
        long total = conn.getContentLengthLong();
        if (retomou && total > 0) total += jaBaixados;
        baixandoAgora = true;
        registrarBaixando(ctx, codigo, nome, -1);
        notificarBaixando(ctx, codigo, nome, -1);
        try {
            long baixados = jaBaixados;
            int ultimoPct = -1;
            long ultimaNotificacao = System.currentTimeMillis();
            try (InputStream in = conn.getInputStream();
                 FileOutputStream out = new FileOutputStream(
                         parcial, retomou)) {
                byte[] buffer = new byte[64 * 1024];
                int lidos;
                while ((lidos = in.read(buffer)) != -1) {
                    baixados += lidos;
                    // v82 (auditoria v81, Proximo ciclo): teto
                    // no stream, nao so no .part retomado —
                    // servidor comprometido nao enche o disco.
                    if (baixados > 200L * 1024 * 1024) {
                        out.close();
                        //noinspection ResultOfMethodCallIgnored
                        parcial.delete();
                        return "erro: tamanho-excedido";
                    }
                    out.write(buffer, 0, lidos);
                    digest.update(buffer, 0, lidos);
                    int pct = total > 0
                            ? (int) Math.min(100, baixados * 100 / total)
                            : -1;
                    long agora = System.currentTimeMillis();
                    boolean avancou = pct >= 0
                            && pct - ultimoPct >= PROGRESSO_PASSO_PCT;
                    boolean venceu = agora - ultimaNotificacao
                            >= PROGRESSO_INTERVALO_MS
                            && pct != ultimoPct;
                    if (avancou || venceu) {
                        ultimoPct = pct;
                        ultimaNotificacao = agora;
                        registrarBaixando(ctx, codigo, nome, pct);
                        notificarBaixando(ctx, codigo, nome, pct);
                    }
                }
            } finally {
                conn.disconnect();
            }
            StringBuilder hex = new StringBuilder();
            for (byte b : digest.digest()) {
                hex.append(String.format("%02x", b));
            }
            if (!hex.toString().equals(shaEsperado)) {
                //noinspection ResultOfMethodCallIgnored
                parcial.delete();
                return "hash-divergente";
            }
            if (!pacoteConfere(ctx, parcial, codigo)) {
                //noinspection ResultOfMethodCallIgnored
                parcial.delete();
                return "pacote-divergente";
            }
            //noinspection ResultOfMethodCallIgnored
            apk.delete();
            if (!parcial.renameTo(apk)) return "erro: renomear-apk";
            prefs(ctx).edit()
                    .putInt(KEY_PRONTA_CODIGO, codigo)
                    .putString(KEY_PRONTA_NOME, nome)
                    .putString(KEY_PRONTA_URL, urlTexto)
                    .putString(KEY_PRONTA_SHA, shaEsperado)
                    .putString(KEY_PRONTA_ARQUIVO, apk.getAbsolutePath())
                    // v63: baixar e conferir limpa erro residual.
                    .putString(KEY_ULTIMO_STATUS, "pronta")
                    .commit();
            return "pronta";
        } finally {
            baixandoAgora = false;
            limparBaixando(ctx);
            // Se nao virou pronta (falha) ou a pronta vai esperar
            // a corrida fechar, a de baixando nao fica presa: o
            // tentarNotificar logo apos substitui pelo mesmo ID
            // quando pode avisar; quando nao pode, some agora.
            if (corridaAbertaProvavel(ctx)
                    || prefs(ctx).getInt(KEY_PRONTA_CODIGO, 0) != codigo) {
                cancelarNotificacao(ctx);
            }
        }
    }

    private static void registrarBaixando(Context ctx, int codigo,
                                          String nome, int pct) {
        SharedPreferences p = prefs(ctx);
        SharedPreferences.Editor e = p.edit()
                .putInt(KEY_BAIXANDO_CODIGO, codigo)
                .putString(KEY_BAIXANDO_NOME, nome)
                .putInt(KEY_BAIXANDO_PERCENTUAL, pct);
        if (p.getInt(KEY_BAIXANDO_CODIGO, 0) != codigo) {
            e.putLong(KEY_BAIXANDO_INICIO_MS,
                    System.currentTimeMillis());
        }
        e.apply();
    }

    private static void limparBaixando(Context ctx) {
        prefs(ctx).edit().remove(KEY_BAIXANDO_CODIGO)
                .remove(KEY_BAIXANDO_NOME)
                .remove(KEY_BAIXANDO_PERCENTUAL)
                .remove(KEY_BAIXANDO_INICIO_MS).apply();
    }

    /** Processo morreu no meio do download: a notificacao
     *  ongoing sobrevive ao processo. Se o registro e velho e
     *  nao ha download vivo aqui, limpa registro e notificacao. */
    static void limparBaixandoPresa(Context ctx) {
        SharedPreferences p = prefs(ctx);
        long inicio = p.getLong(KEY_BAIXANDO_INICIO_MS, 0);
        if (inicio <= 0 || baixandoAgora) return;
        if (System.currentTimeMillis() - inicio > BAIXANDO_PRESA_MS) {
            limparBaixando(ctx);
            cancelarNotificacao(ctx);
        }
    }

    /** v46: "Baixando atualizacao vX..." silenciosa, prioridade
     *  baixa, sem som/vibracao, com barra de progresso (ou
     *  indeterminada sem tamanho conhecido). Aparece mesmo com
     *  corrida aberta — nao interrompe nada; quem espera a
     *  corrida fechar e so o aviso de pronta. Toque abre o app
     *  na Conta (extra abrir_leitor, mesmo caminho do leitor). */
    private static void notificarBaixando(Context ctx, int codigo,
                                          String nome, int pct) {
        if (!habilitada(ctx)) return;
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                NotificationChannel canal = new NotificationChannel(
                        CANAL_BAIXANDO, "Baixando atualização",
                        NotificationManager.IMPORTANCE_LOW);
                canal.setSound(null, null);
                canal.enableVibration(false);
                nm.createNotificationChannel(canal);
            }
            Intent abrir = new Intent(ctx, MainActivity.class);
            abrir.putExtra(NotificacoesLeitor.EXTRA_ABRIR_LEITOR, true);
            abrir.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            PendingIntent toque = PendingIntent.getActivity(ctx,
                    ID_NOTIFICACAO, abrir,
                    PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            String titulo = "Baixando atualização"
                    + (nome == null || nome.isEmpty()
                            ? "" : " v" + nome) + "…";
            String texto = pct >= 0
                    ? pct + "% baixado. Aviso quando estiver pronta."
                    : "Baixando em segundo plano. "
                            + "Aviso quando estiver pronta.";
            Notification.Builder builder =
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                            ? new Notification.Builder(ctx, CANAL_BAIXANDO)
                            : new Notification.Builder(ctx);
            builder.setSmallIcon(R.drawable.ic_notificacao)
                    .setLargeIcon(BitmapFactory.decodeResource(
                            ctx.getResources(),
                            R.drawable.ic_notificacao_grande))
                    .setColor(0xFF18D6B0)
                    .setContentTitle(titulo)
                    .setContentText(texto)
                    .setContentIntent(toque)
                    .setOngoing(true)
                    .setOnlyAlertOnce(true)
                    .setProgress(100, Math.max(pct, 0), pct < 0);
            if (Build.VERSION.SDK_INT >= 26) {
                builder.setTimeoutAfter(BAIXANDO_PRESA_MS);
            }
            // Silencio vem do canal IMPORTANCE_LOW sem som/
            // vibracao (setSilent e so do NotificationCompat).
            nm.notify(ID_NOTIFICACAO, builder.build());
        } catch (Throwable ignored) {
        }
    }

    private static String sha256DoArquivo(File arquivo) {
        try (InputStream in = new FileInputStream(arquivo)) {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            byte[] buffer = new byte[64 * 1024];
            int lidos;
            while ((lidos = in.read(buffer)) != -1) {
                digest.update(buffer, 0, lidos);
            }
            StringBuilder hex = new StringBuilder();
            for (byte b : digest.digest()) {
                hex.append(String.format("%02x", b));
            }
            return hex.toString();
        } catch (Exception e) {
            return "";
        }
    }

    /** O APK e deste app e desta versao? Hash sozinho nao diz
     *  que o ponteiro apontou pro arquivo certo. */
    private static boolean pacoteConfere(Context ctx, File apk,
                                         int codigo) {
        try {
            PackageInfo info = ctx.getPackageManager()
                    .getPackageArchiveInfo(apk.getAbsolutePath(), 0);
            if (info == null
                    || !ctx.getPackageName().equals(info.packageName)) {
                return false;
            }
            long codigoApk = Build.VERSION.SDK_INT >= 28
                    ? info.getLongVersionCode() : info.versionCode;
            return codigoApk == codigo;
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * Notifica "pronta" somente sem corrida aberta. Com corrida,
     * agenda reavaliacao e fica quieto. Devolve se notificou
     * (ou se ja havia notificacao recente da mesma versao).
     */
    static boolean tentarNotificar(Context ctx) {
        if (!habilitada(ctx)) return false;
        SharedPreferences p = prefs(ctx);
        int codigo = p.getInt(KEY_PRONTA_CODIGO, 0);
        if (codigo <= codigoInstalado(ctx)) {
            limparProntaSeObsoleta(ctx);
            return false;
        }
        if (corridaAbertaProvavel(ctx)) {
            agendarReavaliacao(ctx);
            return false;
        }
        long agora = System.currentTimeMillis();
        if (p.getInt(KEY_NOTIFICADO_CODIGO, 0) == codigo
                && agora - p.getLong(KEY_NOTIFICADA_MS, 0)
                        < RENOTIFICAR_MS) {
            return true;
        }
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return false;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm.createNotificationChannel(new NotificationChannel(
                        CANAL, "Atualização pronta",
                        NotificationManager.IMPORTANCE_DEFAULT));
            }
            Intent instalar = new Intent(ctx,
                    AtualizacaoReceiver.class);
            instalar.setAction(AtualizacaoReceiver.ACAO_INSTALAR);
            PendingIntent acaoInstalar = PendingIntent.getBroadcast(ctx,
                    ID_NOTIFICACAO, instalar,
                    PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            // v78 (Marcus 28/12): toque no corpo da notificacao
            // abre a pagina inicial; instalar vira botao.
            Intent abrir = new Intent(ctx, MainActivity.class);
            abrir.putExtra(NotificacoesLeitor.EXTRA_ABRIR_LEITOR, true);
            abrir.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_CLEAR_TOP
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            PendingIntent toque = PendingIntent.getActivity(ctx,
                    ID_NOTIFICACAO + 1, abrir,
                    PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            String nome = p.getString(KEY_PRONTA_NOME, "");
            String texto = "Versão " + nome + " baixada e conferida. "
                    + "Toque em Instalar — o Android vai pedir "
                    + "sua confirmação.";
            Notification.Builder builder =
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                            ? new Notification.Builder(ctx, CANAL)
                            : new Notification.Builder(ctx);
            Notification n = builder
                    .setSmallIcon(R.drawable.ic_notificacao)
                    .setLargeIcon(BitmapFactory.decodeResource(
                            ctx.getResources(),
                            R.drawable.ic_notificacao_grande))
                    .setColor(0xFF18D6B0)
                    .setContentTitle(
                            "Atualização pronta para instalar")
                    .setContentText(texto)
                    .setStyle(new Notification.BigTextStyle()
                            .bigText(texto))
                    .setContentIntent(toque)
                    .addAction(new Notification.Action.Builder(
                            R.drawable.ic_notificacao,
                            "Instalar", acaoInstalar).build())
                    .setAutoCancel(true)
                    .build();
            nm.notify(ID_NOTIFICACAO, n);
            p.edit().putInt(KEY_NOTIFICADO_CODIGO, codigo)
                    .putLong(KEY_NOTIFICADA_MS, agora).apply();
            return true;
        } catch (Throwable ignored) {
            return false;
        }
    }

    private static void cancelarNotificacao(Context ctx) {
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(ID_NOTIFICACAO);
        } catch (Throwable ignored) {
        }
    }

    /**
     * Toque do motorista: reconfere hash/pacote e abre o
     * instalador do sistema. A confirmacao final e do Android.
     * Status: "instalando", "sem-permissao", "sem-pronta",
     * "hash-divergente", "pacote-divergente", "erro: ...".
     */
    static String instalarPronta(Context ctx) {
        if (!habilitada(ctx)) return "indisponivel-na-loja";
        synchronized (TRAVA) {
            SharedPreferences p = prefs(ctx);
            int codigo = p.getInt(KEY_PRONTA_CODIGO, 0);
            String sha = p.getString(KEY_PRONTA_SHA, "");
            File apk = arquivoPronto(ctx);
            if (codigo <= codigoInstalado(ctx) || apk == null
                    || !apk.isFile() || sha == null || sha.isEmpty()) {
                limparPronta(ctx, "sem-pronta");
                return "sem-pronta";
            }
            if (!sha.equals(sha256DoArquivo(apk))) {
                limparPronta(ctx, "hash-divergente");
                return "hash-divergente";
            }
            if (!pacoteConfere(ctx, apk, codigo)) {
                limparPronta(ctx, "pacote-divergente");
                return "pacote-divergente";
            }
            if (!podeInstalar(ctx)) {
                abrirConfigInstalacao(ctx);
                return "sem-permissao";
            }
            try {
                Uri uri = FileProvider.getUriForFile(ctx,
                        ctx.getPackageName() + ".fileprovider", apk);
                Intent instalar = new Intent(Intent.ACTION_VIEW);
                instalar.setDataAndType(uri,
                        "application/vnd.android.package-archive");
                instalar.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION
                        | Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(instalar);
                cancelarNotificacao(ctx);
                registrarStatus(ctx, "instalando");
                return "instalando";
            } catch (Exception e) {
                return "erro: " + e.getClass().getSimpleName();
            }
        }
    }

    static void abrirConfigInstalacao(Context ctx) {
        try {
            Intent i = new Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + ctx.getPackageName()));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
        } catch (Exception ignored) {
            try {
                Intent i = new Intent(Settings.ACTION_SECURITY_SETTINGS);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(i);
            } catch (Exception ignored2) {
            }
        }
    }

    /** Depois de atualizar/reiniciar: reagenda e limpa pronta
     *  que ja virou a versao instalada. */
    static void aoAtualizarOuReiniciar(Context ctx) {
        if (!habilitada(ctx)) {
            cancelarTodosJobs(ctx);
            cancelarNotificacao(ctx);
            limparBaixando(ctx);
            limparManual(ctx);
            return;
        }
        limparBaixandoPresa(ctx);
        limparProntaSeObsoleta(ctx);
        agendar(ctx);
    }
}
