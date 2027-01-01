package br.com.marcusaben.controle;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.SharedPreferences;
import android.os.Build;
import android.provider.Settings;
import android.widget.RemoteViews;

import java.util.Calendar;

/**
 * Notificações do leitor de corrida (v19).
 *
 * Duas notificações, sem foreground service:
 * - PERSISTENTE (ongoing, importância baixa): "Monitoramento
 *   ligado" com última corrida anotada / total do dia quando
 *   houver. Desligado na Conta (30/12/2026) = NENHUMA
 *   notificação do leitor: nem persistente "desligado", nem
 *   anotada, nem sem-sinal, nem semáforo; a bolinha some e o
 *   app fica quieto. A permissão de acessibilidade do Android
 *   continua concedida — religar no interruptor restaura a
 *   persistente e as preferências (bolinha/semáforo) sem
 *   conceder nada de novo.
 *   Postada pelo próprio serviço de acessibilidade (que o sistema
 *   já mantém ligado) e republicada a cada evento/app aberto —
 *   custo de bateria desprezível, nenhum processo novo acordado.
 *   No Android 14+ o usuário pode dispensar notificação ongoing
 *   comum; ela volta no próximo evento de corrida ou ao abrir o app.
 * - "CORRIDA ANOTADA" (dispensável, importância padrão): aparece
 *   na rua, com outro app na frente, quando uma tela de corrida
 *   aceita/em andamento/encerrada é detectada, e é atualizada
 *   (mesmo id, sem duplicar) quando o app processa a fila e fecha
 *   o valor final.
 *
 * Só valor/km/R$/km e bairro/cidade/UF: nunca nome nem endereço
 * completo de passageiro. Sem permissão POST_NOTIFICATIONS, o
 * Android simplesmente não mostra nada e o registro continua.
 */
public class NotificacoesLeitor {
    // v75: postagens serializadas — servico, job, receiver e
    // canal Dart chamam daqui; sem trava, estado final podia
    // sair errado por instantes (auditoria 28/12, baixo 8).
    // synchronized e reentrante: persistente -> sem-sinal ok.
    private static final Object TRAVA_POSTAGEM = new Object();

    /** Permissao + canal permitem postar? Checado ANTES de
     *  consumir dedupe/episodio: canal desligado pelo usuario
     *  nao pode consumir o aviso em silencio (alto 3). */
    static boolean podePostar(Context ctx, String canal) {
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return false;
            // v82: grant runtime (Android 13+) entra na conta:
            // sem ele o notify e descartado em silencio e a
            // tela dizia "ligado e lendo" sem poder avisar
            // (Paulo, nivel 2: persistente nunca apareceu).
            if (Build.VERSION.SDK_INT >= 33
                    && ctx.checkSelfPermission(
                            Manifest.permission.POST_NOTIFICATIONS)
                            != PackageManager.PERMISSION_GRANTED) {
                return false;
            }
            // areNotificationsEnabled: API 24+; abaixo, sem
            // permissao runtime de notificacao pra checar.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N
                    && !nm.areNotificationsEnabled()) {
                return false;
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                NotificationChannel ch =
                        nm.getNotificationChannel(canal);
                if (ch != null && ch.getImportance()
                        == NotificationManager.IMPORTANCE_NONE) {
                    return false;
                }
            }
            return true;
        } catch (Throwable ignored) {
            return false;
        }
    }

    /** Versao publica generica pra tela de bloqueio
     *  (VISIBILITY_PRIVATE): valor/destino/total nao aparecem
     *  pra quem pega o aparelho (medio 6). */
    private static Notification versaoPublica(Context ctx,
            String canal, String titulo, String texto) {
        return builderComIcone(ctx, canal)
                .setContentTitle(titulo)
                .setContentText(texto)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .build();
    }

    static final String CANAL_PERSISTENTE = "leitor_ativo";
    // v47: canal novo — importancia de canal existente nao sobe
    // por codigo no aparelho; heads-up exige canal HIGH novo.
    static final String CANAL_ANOTADA = "corrida_anotada_heads_up";
    // v69: leitor morto nao some em silencio. Canal HIGH novo
    // (importancia de canal existente nao sobe por codigo).
    static final String CANAL_SEM_SINAL = "leitor_sem_sinal";
    static final int ID_SEM_SINAL = 1403;
    static final String KEY_ALERTA_SEM_SINAL_HEARTBEAT =
            "leitura_alerta_sem_sinal_heartbeat_ms";
    static final int ID_PERSISTENTE = 1401;
    static final int ID_ANOTADA = 1402;
    static final String KEY_RESUMO = "leitura_resumo_v1";
    static final String EXTRA_ABRIR_LEITOR = "abrir_leitor";

    // ---- Projecao aprovada (v90) ---------------------------
    // Notificacao so exibe projecao aprovada: app, categoria
    // conhecida, valor/km/R$/km, bairro/cidade/UF, duracao e
    // estados fechados. Texto livre (nome, endereco completo,
    // nota) nunca atravessa — nem vindo do Dart pelo canal,
    // nem de snapshot velho. Fora da allowlist, cai pro
    // generico sem dado.
    private static final java.util.regex.Pattern SEGMENTO_OK =
            java.util.regex.Pattern.compile(
                    "(?i)^(uber|99|corrida|comfort|uberx|99pop"
                    + "|99plus|black|entrega"
                    + "|(uber|99|corrida)( (comfort|uberx|99pop"
                    + "|99plus|black|entrega))?"
                    + "|(uber|99|corrida) (hoje|ontem"
                    + "|[0-9]{2}/[0-9]{2})"
                    + "|r\\$ [0-9]{1,3}(\\.[0-9]{3})*,[0-9]{2}"
                    + "(/km| conferir|\\*)?"
                    + "|valor a conferir"
                    + "|[0-9]+,[0-9] km|trecho [0-9]+,[0-9] km"
                    + "|[0-9]+h[0-9]{2}|[0-9]+min"
                    + "|em andamento|reajuste a confirmar"
                    + "|valor lido da tela — conferir"
                    + "|valor do card não capturado — conferir"
                    + "|agendada — ganho só no embarque"
                    + "|[0-9]+ corridas anotadas"
                    + "|[0-9]+ sem valor do card — conferir"
                    + "|→ [\\p{L}0-9 .'-]{2,40}"
                    + "(, [\\p{L} .'-]{2,40}(/[A-Z]{2})?)?)$");

    static String projecaoAprovada(String texto) {
        if (texto == null || texto.trim().isEmpty()) {
            return "Nova corrida registrada.";
        }
        String[] segmentos = texto.split(" • ");
        if (segmentos.length > 8) {
            return "Nova corrida registrada.";
        }
        for (String segmento : segmentos) {
            if (!SEGMENTO_OK.matcher(segmento.trim()).matches()) {
                return "Nova corrida registrada.";
            }
        }
        return texto.trim();
    }

    private static final java.util.regex.Pattern RESUMO_OK =
            java.util.regex.Pattern.compile(
                    "^(Esperando a próxima corrida\\."
                    + "|Lendo Uber e 99 em segundo plano\\."
                    + "|Hoje: [0-9]+ corridas • R\\$ "
                    + "[0-9]{1,3}(\\.[0-9]{3})*,[0-9]{2}"
                    + "( • [0-9]+ aguardando)?"
                    + "|Última: .{0,40})$");

    static String resumoAprovado(String resumo) {
        if (resumo == null || resumo.trim().isEmpty()) {
            return "Esperando a próxima corrida.";
        }
        String t = resumo.trim();
        // "Ultima: <projecao>" so com projecao aprovada dentro.
        if (t.startsWith("Última: ")) {
            String dentro = t.substring("Última: ".length());
            String projecao = projecaoAprovada(dentro);
            return projecao.equals(dentro)
                    ? t : "Esperando a próxima corrida.";
        }
        return RESUMO_OK.matcher(t).matches()
                ? t : "Esperando a próxima corrida.";
    }

    private static void criarCanais(Context ctx) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return;
        NotificationManager nm = (NotificationManager)
                ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return;
        nm.createNotificationChannel(new NotificationChannel(
                CANAL_PERSISTENTE, "Leitor de corridas ativo",
                NotificationManager.IMPORTANCE_LOW));
        // v47 (pedido do Marcus): "Corrida anotada" aparece por
        // cima da Uber/99 em primeiro plano (heads-up), sem
        // trocar de app e sem overlay. Sem full-screen intent
        // (chamada/alarme; pesa na Play). Nao Perturbe/modo
        // direcao do sistema continuam mandando — nao furamos.
        NotificationChannel anotada = new NotificationChannel(
                CANAL_ANOTADA, "Corrida anotada",
                NotificationManager.IMPORTANCE_HIGH);
        anotada.setDescription(
                "Avisa por cima do app de corrida quando uma "
                        + "corrida aceita e anotada.");
        anotada.setShowBadge(false);
        nm.createNotificationChannel(anotada);
        NotificationChannel semSinal = new NotificationChannel(
                CANAL_SEM_SINAL, "Leitor sem sinal",
                NotificationManager.IMPORTANCE_HIGH);
        semSinal.setDescription(
                "Avisa quando o leitor de corridas para de "
                        + "responder, para nenhuma corrida sumir "
                        + "em silencio.");
        nm.createNotificationChannel(semSinal);
    }

    private static PendingIntent toque(Context ctx, int codigo) {
        Intent abrir = new Intent(ctx, MainActivity.class);
        abrir.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                | Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        abrir.putExtra(EXTRA_ABRIR_LEITOR, true);
        return PendingIntent.getActivity(ctx, codigo, abrir,
                PendingIntent.FLAG_UPDATE_CURRENT
                        | PendingIntent.FLAG_IMMUTABLE);
    }

    /** v36/v49: icone proprio da marca em toda notificacao —
     *  silhueta branca/alpha da logo (drawable por densidade,
     *  com respiro) como small icon e cor de estado no acento.
     *  Sem large icon: competia com o texto e poluia (feedback
     *  do Marcus 25/12). Nada de icone generico do sistema nem
     *  mipmap adaptativo como small icon (quebrava em alguns
     *  aparelhos). */
    private static Notification.Builder builderComIcone(
            Context ctx, String canal) {
        return builder(ctx, canal)
                .setSmallIcon(R.drawable.ic_notificacao)
                .setColor(0xFF18D6B0);
    }

    private static Notification.Builder builder(Context ctx, String canal) {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                ? new Notification.Builder(ctx, canal)
                : new Notification.Builder(ctx);
    }

    /** Resumo guardado (última corrida / total do dia), ou padrão. */
    static String resumoSalvo(Context ctx) {
        SharedPreferences prefs = ctx.getSharedPreferences(
                CorridaAccessibilityService.PREFS, Context.MODE_PRIVATE);
        String resumo = prefs.getString(KEY_RESUMO, "");
        // Resumo velho fora da projecao aprovada nao exibe.
        return resumoAprovado(resumo);
    }

    static void salvarResumo(Context ctx, String resumo) {
        ctx.getSharedPreferences(CorridaAccessibilityService.PREFS,
                        Context.MODE_PRIVATE)
                .edit().putString(KEY_RESUMO,
                        resumoAprovado(resumo)).apply();
    }

    /** Posta/atualiza a persistente do monitoramento LIGADO.
     *  Desligado (30/12/2026): cancela persistente, anotada,
     *  sem-sinal e semáforo e esconde a bolinha — nenhuma
     *  notificação "desligado" sobra na gaveta, venha o pedido
     *  do serviço, do vigia, do receiver ou do canal Dart.
     *  Chamar só com o serviço de acessibilidade concedido no
     *  Android; sem ele, cancelar. */
    static void mostrarPersistente(Context ctx) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelarTodasLeitor(ctx);
                BolinhaService.esconder(ctx);
                return;
            }
            criarCanais(ctx);
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return;
            boolean ligado = true;
            // v69 heartbeat honesto: habilitado nas configuracoes
            // nao e vinculado. Sem vinculo real, a persistente
            // nao pode dizer "Monitoramento ligado" (falso-
            // positivo da rua 26/12 19:43: dia R$ 41,72 no app
            // contra R$ 336,44 na rua). Vira aviso de religar.
            if (ligado
                    && !CorridaAccessibilityService.vinculadoAgora()) {
                mostrarSemSinal(ctx);
                nm.cancel(ID_PERSISTENTE);
                return;
            }
            cancelarSemSinal(ctx);
            // v49 (feedback do Marcus 25/12: "ficou mais
            // poluido"): persistente no formato limpo padrao do
            // Android — sem RemoteViews/caixa interna, sem botao
            // dentro do corpo duplicando a acao, sem logo grande.
            // Titulo com simbolo de estado, corpo curto de uma
            // linha e UMA acao so.
            String titulo = "● Monitoramento ligado";
            String texto = resumoSalvo(ctx);
            // Resumo longo gravado por versao antiga truncaria
            // numa linha; cai pro curto ate o Dart regravar.
            if (texto.length() > 48) {
                texto = "Lendo Uber e 99 em segundo plano.";
            }
            Intent alternar = new Intent(ctx,
                    MonitoramentoReceiver.class);
            alternar.setAction(MonitoramentoReceiver.ACAO_ALTERNAR);
            // v30: estado desejado explicito (idempotente), nao
            // inversao do atual: notificacao velha nao desliga
            // o que o motorista religou depois. A persistente
            // so existe ligada: a acao dela e desligar (e ao
            // desligar, ela mesma some — sem persistente
            // "desligado" pra religar pela gaveta; religar e
            // no interruptor da Conta).
            alternar.putExtra(
                    MonitoramentoReceiver.EXTRA_ESTADO_DESEJADO,
                    false);
            PendingIntent acaoAlternar = PendingIntent.getBroadcast(
                    ctx, ID_PERSISTENTE + 10, alternar,
                    PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            Notification n = builderComIcone(ctx, CANAL_PERSISTENTE)
                    .setContentTitle(titulo)
                    .setContentText(texto)
                    .setColor(corSimbolo(ctx, ligado))
                    .setContentIntent(toque(ctx, ID_PERSISTENTE))
                    .addAction(new Notification.Action.Builder(
                            R.drawable.ic_notificacao,
                            "Desligar monitoramento",
                            acaoAlternar).build())
                    .setOngoing(true)
                    .setOnlyAlertOnce(true)
                    .setShowWhen(false)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .setPublicVersion(versaoPublica(ctx,
                            CANAL_PERSISTENTE,
                            "Monitoramento de corridas",
                            "Leitor de corridas do Controle."))
                    .build();
            nm.notify(ID_PERSISTENTE, n);
        } catch (Throwable ignored) {
            // Sem permissão de notificação: registro continua igual.
        }
        }
    }

    private static String paleta(Context ctx) {
        try {
            String p = ctx.getSharedPreferences(
                            CorridaAccessibilityService.PREFS,
                            Context.MODE_PRIVATE)
                    .getString("tema_paleta_v1", "padrao");
            return p == null ? "padrao" : p;
        } catch (Throwable ignored) {
            return "padrao";
        }
    }

    /** Cor do acento por estado e paleta (v47/v49),
     *  espelhando lib/widgets/notificacao_estado.dart:
     *  ligado verde (daltonismo azul), desligado ambar
     *  (daltonismo laranja); alto contraste puro. */
    private static int corSimbolo(Context ctx, boolean ligado) {
        boolean escuro = temaEscuroVigente(ctx);
        switch (paleta(ctx)) {
            case "daltonismo":
                return ligado ? (escuro ? 0xFF56B4E9 : 0xFF0072B2)
                        : (escuro ? 0xFFE69F00 : 0xFFB34A00);
            case "alto_contraste":
                return ligado ? (escuro ? 0xFF00E676 : 0xFF006400)
                        : (escuro ? 0xFFFFD700 : 0xFF8A6D00);
            default:
                return ligado ? (escuro ? 0xFF18D6B0 : 0xFF0A7A63)
                        : (escuro ? 0xFFFFB340 : 0xFF9A5B00);
        }
    }

    static void cancelarPersistente(Context ctx) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(ID_PERSISTENTE);
        } catch (Throwable ignored) {
        }
        }
    }

    static void cancelarAnotada(Context ctx) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(ID_ANOTADA);
        } catch (Throwable ignored) {
        }
        }
    }

    /** Desligado de verdade (30/12/2026): some TODA notificação
     *  do leitor — persistente, corrida anotada, sem-sinal e
     *  semáforo. Não mexe em lembrete/atualização, que têm
     *  interruptor próprio na Conta. */
    static void cancelarTodasLeitor(Context ctx) {
        cancelarPersistente(ctx);
        cancelarAnotada(ctx);
        cancelarSemSinal(ctx);
        SemaforoBolinha.cancelar(ctx);
    }

    /** v69: aviso de leitor sem sinal, um toque pra tela de
     *  acessibilidade (Android nao religa servico de terceiros
     *  sozinho; quem religa e o motorista, desligando/ligando
     *  uma vez). Um alerta por episodio: a chave e o heartbeat
     *  parado; heartbeat novo = episodio novo. */
    static void mostrarSemSinal(Context ctx) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            // Desligado por escolha nunca alerta (30/12/2026):
            // sem-sinal e persistente somem, app quieto.
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelarTodasLeitor(ctx);
                BolinhaService.esconder(ctx);
                return;
            }
            criarCanais(ctx);
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return;
            SharedPreferences prefs = ctx.getSharedPreferences(
                    CorridaAccessibilityService.PREFS,
                    Context.MODE_PRIVATE);
            long heartbeat = prefs.getLong(
                    CorridaAccessibilityService.KEY_HEARTBEAT_MS, 0);
            long jaAlertado = prefs.getLong(
                    KEY_ALERTA_SEM_SINAL_HEARTBEAT, -1);
            boolean novoEpisodio = jaAlertado != heartbeat;
            // v75: episodio so e consumido se da pra postar;
            // bloqueado, o proximo vigia tenta de novo.
            if (novoEpisodio && !podePostar(ctx, CANAL_SEM_SINAL)) {
                return;
            }
            if (novoEpisodio) {
                prefs.edit().putLong(
                        KEY_ALERTA_SEM_SINAL_HEARTBEAT, heartbeat)
                        .apply();
            }
            // v83: mesmo destino guiado do popup (dono unico).
            Intent acessibilidade =
                    LeituraCorridaChannel.intentAcessibilidade(ctx);
            acessibilidade.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            PendingIntent toqueReligar = PendingIntent.getActivity(
                    ctx, ID_SEM_SINAL, acessibilidade,
                    PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            String desde = "";
            if (heartbeat > 0) {
                java.text.SimpleDateFormat fmt =
                        new java.text.SimpleDateFormat(
                                "HH:mm", java.util.Locale.getDefault());
                desde = " desde " + fmt.format(
                        new java.util.Date(heartbeat));
            }
            Notification n = builderComIcone(ctx, CANAL_SEM_SINAL)
                    .setContentTitle("○ Leitor sem sinal")
                    .setContentText(
                            "Nenhuma corrida esta sendo anotada"
                                    + desde
                                    + ". Toque para religar.")
                    .setStyle(new Notification.BigTextStyle()
                            .bigText("O servico de leitura parou"
                                    + desde
                                    + " e nenhuma tela esta sendo "
                                    + "lida. Toque para abrir a "
                                    + "pagina inicial; o botao Religar "
                                + "abre a acessibilidade: desligue/ligue "
                                    + "o Controle Diario uma vez. "
                                    + "Nao force a parada do app."))
                    .setContentIntent(toque(ctx, ID_SEM_SINAL))
                    .addAction(new Notification.Action.Builder(
                            R.drawable.ic_notificacao,
                            "Religar leitor", toqueReligar).build())
                    .setOngoing(true)
                    .setOnlyAlertOnce(!novoEpisodio)
                    .setCategory(Notification.CATEGORY_ERROR)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .setPublicVersion(versaoPublica(ctx,
                            CANAL_SEM_SINAL, "Leitor sem sinal",
                            "Toque para abrir o Controle "
                                    + "Diario."))
                    .build();
            nm.notify(ID_SEM_SINAL, n);
        } catch (Throwable ignored) {
        }
        }
    }

    static void cancelarSemSinal(Context ctx) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(ID_SEM_SINAL);
            ctx.getSharedPreferences(
                            CorridaAccessibilityService.PREFS,
                            Context.MODE_PRIVATE)
                    .edit().remove(KEY_ALERTA_SEM_SINAL_HEARTBEAT)
                    .apply();
        } catch (Throwable ignored) {
        }
        }
    }

    /** Tema vigente do app, lido da preferencia gravada pelo
     *  Flutter (tema_modo_v1): claro/escuro mandam; automatico
     *  (e o legado "sistema") segue o relogio, 06h-18h claro —
     *  mesma regra do Dart (temaAutomaticoParaHora). */
    static boolean temaEscuroVigente(Context ctx) {
        try {
            String modo = ctx.getSharedPreferences(
                            CorridaAccessibilityService.PREFS,
                            Context.MODE_PRIVATE)
                    .getString("tema_modo_v1", "automatico");
            if ("escuro".equals(modo)) return true;
            if ("claro".equals(modo)) return false;
        } catch (Throwable ignored) {
        }
        int hora = Calendar.getInstance().get(Calendar.HOUR_OF_DAY);
        return hora < 6 || hora >= 18;
    }

    /** Corpo customizado da "Corrida anotada" em cor oposta ao
     *  tema vigente (v36, pedido do Marcus): app claro ->
     *  notificacao escura; app escuro -> notificacao clara.
     *  Limite real do Android: a cortina e o cabecalho sao do
     *  sistema; o que da para pintar de verdade e o corpo via
     *  RemoteViews + cor de destaque (setColor/setColorized,
     *  que o sistema pode atenuar em notificacao comum). */
    /** Cores da notificacao oposta por paleta: {fundo, titulo,
     *  texto, destaque} do brilho contrario ao vigente,
     *  espelhando fundo/texto/primario de lib/widgets/temas.dart. */
    private static int[] coresOpostas(Context ctx, boolean appEscuro) {
        // appEscuro -> notificacao clara; app claro -> escura.
        switch (paleta(ctx)) {
            case "azul_noite":
                return appEscuro
                        ? new int[]{0xFFEEF4FB, 0xFF10233A, 0xFF4E637C, 0xFF0B5FA5}
                        : new int[]{0xFF0B1220, 0xFFEAF2FF, 0xFF9DB2CC, 0xFF5EB1FF};
            case "ambar":
                return appEscuro
                        ? new int[]{0xFFFBF3E4, 0xFF2B1D08, 0xFF6E5A3E, 0xFF9A5B00}
                        : new int[]{0xFF171208, 0xFFFFF3E0, 0xFFC9B294, 0xFFFFB340};
            case "grafite":
                return appEscuro
                        ? new int[]{0xFFF2F2F3, 0xFF17191D, 0xFF5A5E66, 0xFF2B2F36}
                        : new int[]{0xFF101114, 0xFFF2F3F5, 0xFFA7ABB3, 0xFFE8EAED};
            case "daltonismo":
                return appEscuro
                        ? new int[]{0xFFF4F7F9, 0xFF12202B, 0xFF4E5E6E, 0xFF0072B2}
                        : new int[]{0xFF101418, 0xFFF2F5F7, 0xFFA9B6C2, 0xFF56B4E9};
            case "alto_contraste":
                return appEscuro
                        ? new int[]{0xFFFFFFFF, 0xFF000000, 0xFF262626, 0xFF0000CC}
                        : new int[]{0xFF000000, 0xFFFFFFFF, 0xFFE8E8E8, 0xFFFFD700};
            default: // padrao
                return appEscuro
                        ? new int[]{0xFFF4F7F7, 0xFF12202B, 0xFF5B6B7A, 0xFF0A7A63}
                        : new int[]{0xFF0F1115, 0xFFEDF5FF, 0xFF9AA9B9, 0xFF18D6B0};
        }
    }

    private static RemoteViews corpoOposto(Context ctx, String titulo,
            String texto, boolean appEscuro) {
        RemoteViews corpo = new RemoteViews(ctx.getPackageName(),
                R.layout.notificacao_anotada);
        int[] cores = coresOpostas(ctx, appEscuro);
        int fundo = cores[0];
        int corTitulo = cores[1];
        int corTexto = cores[2];
        corpo.setInt(R.id.notif_raiz, "setBackgroundColor", fundo);
        corpo.setImageViewResource(R.id.notif_icone,
                R.drawable.ic_notificacao_grande);
        corpo.setTextViewText(R.id.notif_titulo, titulo);
        corpo.setTextColor(R.id.notif_titulo, corTitulo);
        corpo.setTextViewText(R.id.notif_texto, texto);
        corpo.setTextColor(R.id.notif_texto, corTexto);
        return corpo;
    }

    /** "Corrida anotada" dispensável; mesmo id = atualiza, não
     *  duplica. Retorna false se permissao/canal bloqueiam —
     *  quem chama nao consome dedupe nem snapshot (v75).
     *  onlyAlertOnce: atualizar o mesmo id (correcao OCR/Dart)
     *  nao re-alerta. */
    static boolean mostrarAnotada(Context ctx, String titulo,
            String texto) {
        synchronized (TRAVA_POSTAGEM) {
        try {
            // Desligado = nenhuma notificação (30/12/2026),
            // nem anotada de fila antiga/teste da Conta.
            // false: quem chama nao consome dedupe/episodio.
            if (!CorridaAccessibilityService
                    .monitoramentoLigado(ctx)) {
                cancelarAnotada(ctx);
                return false;
            }
            criarCanais(ctx);
            if (!podePostar(ctx, CANAL_ANOTADA)) return false;
            NotificationManager nm = (NotificationManager)
                    ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm == null) return false;
            boolean appEscuro = temaEscuroVigente(ctx);
            // Titulo fechado + texto so de projecao aprovada.
            String tituloOk = "Corrida anotada";
            String textoOk = projecaoAprovada(texto);
            Notification n = builderComIcone(ctx, CANAL_ANOTADA)
                    .setContentTitle(tituloOk)
                    .setContentText(textoOk)
                    .setColor(coresOpostas(ctx, appEscuro)[3])
                    .setColorized(true)
                    .setCustomContentView(
                            corpoOposto(ctx, tituloOk, textoOk,
                                    appEscuro))
                    .setCustomBigContentView(
                            corpoOposto(ctx, tituloOk, textoOk,
                                    appEscuro))
                    .setStyle(
                            new Notification.DecoratedCustomViewStyle())
                    .setContentIntent(toque(ctx, ID_ANOTADA))
                    .setCategory(Notification.CATEGORY_STATUS)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .setPublicVersion(versaoPublica(ctx,
                            CANAL_ANOTADA, "Corrida anotada",
                            "Nova corrida registrada."))
                    // Exibicao curta: some sozinha, sem bloquear
                    // toque nem ficar pendurada na cortina.
                    .setTimeoutAfter(8000)
                    .setAutoCancel(true)
                    .setOnlyAlertOnce(true)
                    .build();
            nm.notify(ID_ANOTADA, n);
            return true;
        } catch (Throwable ignored) {
            return false;
        }
        }
    }
}
