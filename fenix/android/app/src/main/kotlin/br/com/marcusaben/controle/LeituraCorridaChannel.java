package br.com.marcusaben.controle;

import br.com.marcusaben.controle.reader.domain.LeitorDecisoes;
import br.com.marcusaben.controle.reader.domain.PoliticaCofreFotosV3;

import android.app.Activity;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;


import io.flutter.plugin.common.BinaryMessenger;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.plugin.common.MethodChannel;
import org.json.JSONArray;
import org.json.JSONObject;

/** Ponte Dart <-> servico de acessibilidade de leitura de corrida. */
public class LeituraCorridaChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/leitura_corrida";
    private final Activity activity;
    private static final ExecutorService EXECUTOR_FILA =
            Executors.newSingleThreadExecutor();

    public LeituraCorridaChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler((call, result) -> {
            SharedPreferences prefs = activity.getSharedPreferences(
                    CorridaAccessibilityService.PREFS, Context.MODE_PRIVATE);
            switch (call.method) {
                case "status":
                    result.success(servicoAtivo());
                    break;
                case "infoAparelho": {
                    // v78: carimbo do feedback central — modelo
                    // e Android, nada alem disso.
                    Map<String, Object> info = new HashMap<>();
                    info.put("modelo",
                            (Build.MANUFACTURER + " " + Build.MODEL).trim());
                    info.put("android", Build.VERSION.RELEASE);
                    info.put("sdk", Build.VERSION.SDK_INT);
                    result.success(info);
                    break;
                }
                case "estadoLeitor": {
                    // v23: estado completo + sincronizacao dos
                    // padroes ao abrir o app (monitoramento nasce
                    // ligado; depurador nasce desligado, opt-in)
                    // + sinal de vida.
                    CorridaAccessibilityService
                            .sincronizarPadroes(activity);
                    CorridaAccessibilityService
                            .apagarImagemFeedbackExpirada(activity);
                    limparZipsFeedbackExpirados();
                    // v69: abrir o app tenta recuperar (instancia
                    // viva) e arma o vigia; persistente so diz
                    // ligado com vinculo real.
                    LeitorWatchdogJobService.agendarPeriodico(activity);
                    LeitorWatchdogJobService.verificarAgora(activity);
                    Map<String, Object> estado = new HashMap<>();
                    estado.put("servicoAtivo", servicoAtivo());
                    estado.put("monitoramentoLigado",
                            CorridaAccessibilityService
                                    .monitoramentoLigado(activity));
                    estado.put("depuradorLigado", prefs.getBoolean(
                            CorridaAccessibilityService.KEY_DIAG_LIGADO,
                            true));
                    estado.put("ultimoEventoMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_EVENTO_MS, 0));
                    estado.put("ultimoEventoPacote", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_EVENTO_PACOTE, ""));
                    // v24: habilitado nas configuracoes x
                    // conectado de fato + contadores/motivos.
                    // v25: conectado de verdade = heartbeat
                    // persistido recente (<=3min) ou evento de
                    // corrida recente; flag estatico mente apos
                    // forcar parada/morte do processo.
                    long agoraMs = System.currentTimeMillis();
                    long heartbeatMs = prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_HEARTBEAT_MS, 0);
                    long ultimoEvMs = prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_EVENTO_MS, 0);
                    // v69 heartbeat honesto: conectado = vinculo
                    // real neste processo. Heartbeat recente de
                    // processo morto nao prova vida.
                    estado.put("servicoVinculado",
                            CorridaAccessibilityService
                                    .vinculadoAgora());
                    estado.put("servicoConectado",
                            CorridaAccessibilityService
                                    .vinculadoAgora());
                    // v70 marca d'agua de versao + delta de
                    // contadores desde a troca de versao.
                    estado.put("versaoEtiqueta",
                            MarcaVersao.etiqueta(activity));
                    estado.put("contadoresDeltaVersao",
                            CorridaAccessibilityService
                                    .contadoresDeltaVersao(activity));
                    // v71: linha do tempo do vigia (anel 90,
                    // episodio aberto parcial) pro feedback.
                    estado.put("watchdogLinhaTempo",
                            LinhaTempoWatchdog.texto(activity));
                    // v71: placar persistido (nao trunca) +
                    // declaracao de truncamento, se houve.
                    estado.put("placarFalhasTexto",
                            CapacidadeDiagnostico.textoPlacar(
                                    activity,
                                    MarcaVersao.codigo(activity)));
                    estado.put("truncamentoDiagnostico",
                            CapacidadeDiagnostico
                                    .textoTruncamento(activity));
                    estado.put("flagsDerivaLayout",
                            CorridaAccessibilityService
                                    .resumoDerivaLayout());
                    estado.put("cofreFotosResumo",
                            CorridaAccessibilityService
                                    .resumoSlotsCofreFotos(activity));
                    estado.put("heartbeatMs", heartbeatMs);
                    estado.put("conectadoMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONECTADO_MS, 0));
                    estado.put("ultimoEventoUberMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_UBER_MS, 0));
                    estado.put("ultimoEvento99Ms", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_99_MS, 0));
                    estado.put("contEventos", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_EVENTOS, 0));
                    estado.put("contUber", prefs.getLong(
                            CorridaAccessibilityService.KEY_CONT_UBER, 0));
                    estado.put("cont99", prefs.getLong(
                            CorridaAccessibilityService.KEY_CONT_99, 0));
                    estado.put("contOutros", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OUTROS, 0));
                    estado.put("contDumps", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_DUMPS, 0));
                    // v39 saude: janelas por tipo, fases, sinal forte.
                    estado.put("contJanelasApp", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_JANELAS_APP, 0));
                    estado.put("contJanelasOverlay", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_JANELAS_OVERLAY, 0));
                    estado.put("contFaseAceita", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_ACEITA, 0));
                    estado.put("contFaseAndamento", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_ANDAMENTO, 0));
                    estado.put("contFaseEncerrada", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_ENCERRADA, 0));
                    estado.put("contFaseEspera", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_ESPERA, 0));
                    estado.put("contFaseFraca", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_FRACA, 0));
                    estado.put("contFaseSem", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_SEM, 0));
                    estado.put("ultimoSinalForte", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_SINAL_FORTE, ""));
                    estado.put("ultimoSinalForteMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_SINAL_FORTE_MS, 0));
                    estado.put("contValorCard", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_VALOR_CARD, 0));
                    // v44 leitura do card pela tela.
                    estado.put("lerTelaLigado",
                            CorridaAccessibilityService
                                    .lerTelaLigado(activity));
                    estado.put("contValorTela", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_VALOR_TELA, 0));
                    // v56 oferta vista/capturada/motivo.
                    estado.put("contFaseOferta", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_FASE_OFERTA, 0));
                    estado.put("contOfertaVista", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_VISTA, 0));
                    estado.put("contOfertaArvore", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_ARVORE, 0));
                    estado.put("contOfertaOcr", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_OCR, 0));
                    estado.put("contOfertaOcrValor", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_OCR_VALOR, 0));
                    estado.put("contOfertaSemCaptura", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_SEM_CAPTURA, 0));
                    estado.put("ofertaMotivo", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_OFERTA_MOTIVO, ""));
                    estado.put("contOfertaExclusiva", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_EXCLUSIVA, 0));
                    estado.put("contOfertaRadar", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_RADAR, 0));
                    estado.put("contOfertaLista", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_LISTA, 0));
                    estado.put("contOfertaAgendada", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_CONT_OFERTA_AGENDADA, 0));
                    estado.put("ofertaMotivoMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_OFERTA_MOTIVO_MS, 0));
                    estado.put("diagCobertura", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_DIAG_COBERTURA, ""));
                    estado.put("descarteMotivo", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_DESCARTE_MOTIVO, ""));
                    estado.put("descarteMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_DESCARTE_MS, 0));
                    estado.put("descartePacote", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_DESCARTE_PACOTE, ""));
                    estado.put("ultimoErro", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_ERRO, ""));
                    estado.put("ultimoErroMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_ULTIMO_ERRO_MS, 0));
                    // v26: ultima queda registrada + bateria sem
                    // restricoes (HyperOS mata servico em segundo
                    // plano com otimizacao agressiva).
                    estado.put("morteMotivo", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_MORTE_MOTIVO, ""));
                    estado.put("morteMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_MORTE_MS, 0));
                    estado.put("bateriaSemRestricoes",
                            bateriaSemRestricoes());
                    // v30: quem/quando mexeu no monitoramento.
                    estado.put("monitoramentoAlteradoMs", prefs.getLong(
                            CorridaAccessibilityService
                                    .KEY_MONITORAMENTO_ALTERADO_MS, 0));
                    estado.put("monitoramentoOrigem", prefs.getString(
                            CorridaAccessibilityService
                                    .KEY_MONITORAMENTO_ORIGEM, ""));
                    result.success(estado);
                    break;
                }
                case "zerarContadores":
                    CorridaAccessibilityService
                            .zerarContadores(activity);
                    result.success(null);
                    break;
                case "monitoramentoDefinir": {
                    // Portao interno: vale na hora, sem revogar
                    // a acessibilidade nem reiniciar. Desligado
                    // cancela toda notificacao do leitor e
                    // esconde a bolinha; religado restaura
                    // persistente/preferencias (dono unico:
                    // definirMonitoramento).
                    Boolean ligado = call.argument("ligado");
                    boolean valor = ligado == null || ligado;
                    // v30: commit + registro de origem; a escolha
                    // sobrevive a atualizacao/reinicio.
                    CorridaAccessibilityService.definirMonitoramento(
                            activity, valor, "app");
                    LeitorWatchdogJobService.verificarAgora(activity);
                    result.success(null);
                    break;
                }
                case "abrirBateria": {
                    // v26: pede bateria sem restricoes para o
                    // Controle (dialogo do Android); se ja estiver
                    // liberado ou o dialogo falhar, abre as
                    // configuracoes do app.
                    boolean abriu = false;
                    try {
                        if (!bateriaSemRestricoes()) {
                            Intent pedir = new Intent(Settings
                                    .ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:"
                                            + activity.getPackageName()));
                            activity.startActivity(pedir);
                            abriu = true;
                        }
                    } catch (Exception ignored) {
                    }
                    if (!abriu) abrirConfiguracoesApp();
                    result.success(null);
                    break;
                }
                case "abrirConfiguracoesApp":
                    abrirConfiguracoesApp();
                    result.success(null);
                    break;
                case "abrirConfiguracoes":
                    abrirAcessibilidade(activity);
                    result.success(null);
                    break;
                case "drenarFila": {
                    // v42: drenar atomico (le e esvazia sob a
                    // mesma trava do enfileirar). O limparFila
                    // separado apagava evento chegado entre
                    // drenar e limpar — a espera das 16:19:57
                    // de 24/12 sumiu assim.
                    String fila;
                    synchronized (CorridaAccessibilityService.TRAVA_FILA) {
                        fila = prefs.getString(
                                CorridaAccessibilityService.KEY_FILA, "[]");
                        prefs.edit().putString(
                                CorridaAccessibilityService.KEY_FILA,
                                "[]").apply();
                    }
                    result.success(fila);
                    break;
                }
                case "espiarFila": {
                    // v72 (analise 27/12, item 2): le SEM apagar.
                    // O lote so sai da fila no confirmarFila,
                    // depois de o Dart gravar corridas e cards.
                    // Falha no meio nao perde evento em silencio.
                    synchronized (CorridaAccessibilityService.TRAVA_FILA) {
                        result.success(prefs.getString(
                                CorridaAccessibilityService.KEY_FILA, "[]"));
                    }
                    break;
                }
                case "confirmarFila": {
                    // A confirmacao pode exigir commit sincronico em disco.
                    // Executa fora da thread principal, mantendo a mesma
                    // trava usada pelo produtor para nao sobrescrever eventos
                    // que cheguem durante a persistencia.
                    String lote = call.argument("eventos");
                    try {
                        EXECUTOR_FILA.execute(() -> {
                            boolean confirmou = false;
                            String erro = null;
                            synchronized (CorridaAccessibilityService.TRAVA_FILA) {
                                try {
                                    JSONArray fila = new JSONArray(prefs.getString(
                                            CorridaAccessibilityService.KEY_FILA,
                                            "[]"));
                                    JSONArray confirmados = new JSONArray(
                                            lote == null ? "[]" : lote);
                                    for (int i = 0; i < confirmados.length(); i++) {
                                        JSONObject c = confirmados.optJSONObject(i);
                                        if (c == null) continue;
                                        String idConfirmado = c.optString("id", "");
                                        for (int j = 0; j < fila.length(); j++) {
                                            JSONObject e = fila.optJSONObject(j);
                                            if (e == null) continue;
                                            String idFila = e.optString("id", "");
                                            boolean mesmaIdentidade;
                                            if (!idConfirmado.isEmpty()) {
                                                // Evento novo: so o UUID pode confirma-lo.
                                                mesmaIdentidade = idConfirmado.equals(idFila);
                                            } else {
                                                // Compatibilidade com eventos antigos sem UUID.
                                                mesmaIdentidade = idFila.isEmpty()
                                                        && c.optLong("quando", -1)
                                                        == e.optLong("quando", -2)
                                                        && c.optString("pacote", "")
                                                                .equals(e.optString("pacote", ""))
                                                        && c.optString("textos", "")
                                                                .equals(e.optString("textos", ""));
                                            }
                                            if (mesmaIdentidade) {
                                                fila.remove(j);
                                                break;
                                            }
                                        }
                                    }
                                    // Persistir a fila restante antes de confirmar o lote no Dart.
                                    confirmou = prefs.edit().putString(
                                            CorridaAccessibilityService.KEY_FILA,
                                            fila.toString()).commit();
                                    if (!confirmou) {
                                        erro = "Nao foi possivel persistir a confirmacao do lote";
                                    }
                                } catch (Exception e) {
                                    erro = "Falha ao confirmar lote da fila: "
                                            + e.getClass().getSimpleName();
                                }
                            }
                            final boolean ok = confirmou;
                            final String mensagemErro = erro;
                            activity.runOnUiThread(() -> {
                                if (ok) {
                                    result.success(null);
                                } else {
                                    result.error("CONFIRMAR_FILA",
                                            mensagemErro == null
                                                    ? "Falha ao confirmar lote da fila"
                                                    : mensagemErro,
                                            null);
                                }
                            });
                        });
                    } catch (java.util.concurrent.RejectedExecutionException e) {
                        result.error("CONFIRMAR_FILA",
                                "Executor de confirmacao indisponivel", e);
                    }
                    break;
                }
                case "limparFila":
                    // Compatibilidade: drenar ja esvazia.
                    result.success(null);
                    break;
                case "log":
                    result.success(prefs.getString(
                            CorridaAccessibilityService.KEY_LOG, ""));
                    break;
                case "logLimpar":
                    // Zeramento pos-feedback (motor novo
                    // 31/12): apaga o log mascarado local.
                    // commit sincrono - o Dart chama 10 s apos
                    // enviar o pacote e nao pode falhar em
                    // silencio nem ressuscitar no restart.
                    prefs.edit().remove(
                            CorridaAccessibilityService.KEY_LOG)
                            .remove(CorridaAccessibilityService
                                    .KEY_CAPTURAS_RESUMO)
                            .commit();
                    result.success(null);
                    break;
                case "contarValorCard": {
                    // v40: parser Dart confirmou registro com
                    // valor do primeiro card.
                    Integer qtd = call.argument("quantidade");
                    if (qtd != null && qtd > 0) {
                        prefs.edit().putLong(
                                CorridaAccessibilityService
                                        .KEY_CONT_VALOR_CARD,
                                prefs.getLong(
                                        CorridaAccessibilityService
                                                .KEY_CONT_VALOR_CARD, 0)
                                        + qtd).apply();
                    }
                    result.success(null);
                    break;
                }
                case "lerTelaDefinir": {
                    // Motor novo 31/12: coleta de telas
                    // obrigatoria sempre ativa desde a
                    // instalacao, sem toggle; so o portao geral
                    // de monitoramento desliga. Setter legado
                    // (UI em remocao noutra frente) nao desliga.
                    prefs.edit().putBoolean(
                            CorridaAccessibilityService
                                    .KEY_LER_TELA_LIGADO,
                            true).commit();
                    result.success(null);
                    break;
                }
                case "contarValorTela": {
                    Integer qtdTela = call.argument("quantidade");
                    if (qtdTela != null && qtdTela > 0) {
                        prefs.edit().putLong(
                                CorridaAccessibilityService
                                        .KEY_CONT_VALOR_TELA,
                                prefs.getLong(
                                        CorridaAccessibilityService
                                                .KEY_CONT_VALOR_TELA, 0)
                                        + qtdTela).apply();
                    }
                    result.success(null);
                    break;
                }
                case "registrarDiagnostico": {
                    // Veredito do parser Dart entra no mesmo log
                    // mascarado (sem nome/endereco: o Dart so manda
                    // contagens e fases).
                    String linha = call.argument("texto");
                    // Log mascarado nao persiste nota/endereco,
                    // mesmo se o Dart mandar por engano.
                    if (linha != null && (linha.contains("★")
                            || linha.matches(
                                    "(?i).*\\b(rua|avenida|av\\.|"
                                    + "rodovia|estrada|alameda|"
                                    + "travessa)\\b.*"))) {
                        linha = "diagnostico omitido "
                                + "(fora da allowlist tecnica)";
                    }
                    if (linha != null && !linha.isEmpty()) {
                        CapacidadeDiagnostico.anexarLog(activity,
                                MarcaVersao.etiqueta(activity)
                                        + " " + linha);
                    }
                    result.success(null);
                    break;
                }
                case "atualizarResumo": {
                    // Ultima corrida/total do dia na persistente.
                    String resumo = call.argument("texto");
                    if (resumo != null) {
                        NotificacoesLeitor.salvarResumo(activity, resumo);
                    }
                    if (!CorridaAccessibilityService
                            .monitoramentoLigado(activity)) {
                        // Resumo fica salvo pra religar; nenhuma
                        // notificacao aparece desligado.
                        NotificacoesLeitor
                                .cancelarTodasLeitor(activity);
                        BolinhaService.esconder(activity);
                    } else if (servicoAtivo()) {
                        NotificacoesLeitor.mostrarPersistente(activity);
                    } else {
                        NotificacoesLeitor.cancelarPersistente(activity);
                    }
                    result.success(null);
                    break;
                }
                case "sincronizarPersistente":
                    // Sincroniza padroes e reflete o estado:
                    // ligado, persistente; desligado, nenhuma
                    // notificacao do leitor (30/12/2026).
                    // Chamado ao abrir/voltar ao app. O vigia
                    // confere o portao antes de qualquer aviso.
                    CorridaAccessibilityService
                            .sincronizarPadroes(activity);
                    CorridaAccessibilityService
                            .apagarImagemFeedbackExpirada(activity);
                    limparZipsFeedbackExpirados();
                    LeitorWatchdogJobService.agendarPeriodico(activity);
                    LeitorWatchdogJobService.verificarAgora(activity);
                    result.success(servicoAtivo());
                    break;
                case "notificarAnotada": {
                    String titulo = call.argument("titulo");
                    String texto = call.argument("texto");
                    Boolean teste = call.argument("teste");
                    // Item 12: posta consumindo a decisao do
                    // motor Dart (captureId+cycleId+aceiteMs>0);
                    // sem decisao valida nao posta. Teste
                    // explicito da tela Conta e a unica excecao.
                    java.util.List<?> decisoes =
                            call.argument("decisoes");
                    java.util.Set<String> aprovadas =
                            new java.util.HashSet<>();
                    if (decisoes != null) {
                        for (Object o : decisoes) {
                            if (!(o instanceof java.util.Map)) {
                                continue;
                            }
                            java.util.Map<?, ?> d =
                                    (java.util.Map<?, ?>) o;
                            Object cap = d.get("captureId");
                            Object cyc = d.get("cycleId");
                            Object ace = d.get("aceiteMs");
                            long aceiteMs = ace instanceof Number
                                    ? ((Number) ace).longValue() : 0;
                            if (LeitorDecisoes.decisaoDartAprovada(
                                    cap == null ? null
                                            : cap.toString(),
                                    cyc == null ? null
                                            : cyc.toString(),
                                    aceiteMs)) {
                                aprovadas.add(cap.toString());
                            }
                        }
                    }
                    if (!Boolean.TRUE.equals(teste)
                            && aprovadas.isEmpty()) {
                        result.success(null);
                        break;
                    }
                    if (!aprovadas.isEmpty()) {
                        java.util.Set<String> gravadas =
                                new java.util.HashSet<>(
                                        prefs.getStringSet(
                                                "decisao_dart_aviso",
                                                java.util.Collections
                                                        .emptySet()));
                        gravadas.addAll(aprovadas);
                        // Poda simples: decisao velha nao
                        // autoriza aviso futuro de outra captura
                        // (ids sao unicos); teto evita crescer.
                        if (gravadas.size() > 200) {
                            gravadas = aprovadas;
                        }
                        prefs.edit().putStringSet(
                                "decisao_dart_aviso", gravadas)
                                .apply();
                    }
                    NotificacoesLeitor.mostrarAnotada(activity,
                            titulo == null ? "Corrida anotada" : titulo,
                            texto == null ? "" : texto);
                    result.success(null);
                    break;
                }
                case "permissaoNotificacao":
                    // v82: pode-postar de verdade (grant +
                    // notificacoes do app ligadas + canal
                    // leitor_ativo fora de IMPORTANCE_NONE),
                    // nao so o grant: qualquer um dos tres
                    // desligado descarta o notify em silencio.
                    result.success(NotificacoesLeitor.podePostar(
                            activity,
                            NotificacoesLeitor.CANAL_PERSISTENTE));
                    break;
                case "abrirConfigNotificacoes":
                    // v82: negacao permanente nao mostra dialogo;
                    // o caminho e a tela de notificacoes do app.
                    try {
                        Intent intent = new Intent(
                                Settings.ACTION_APP_NOTIFICATION_SETTINGS);
                        intent.putExtra(
                                Settings.EXTRA_APP_PACKAGE,
                                activity.getPackageName());
                        activity.startActivity(intent);
                    } catch (Exception e) {
                        abrirConfiguracoesApp();
                    }
                    result.success(null);
                    break;
                case "abriuPeloLeitor": {
                    Intent intent = activity.getIntent();
                    boolean veio = intent != null && intent.getBooleanExtra(
                            NotificacoesLeitor.EXTRA_ABRIR_LEITOR, false);
                    if (veio) {
                        intent.removeExtra(
                                NotificacoesLeitor.EXTRA_ABRIR_LEITOR);
                    }
                    result.success(veio);
                    break;
                }
                case "diagStatus": {
                    // v22 depurador temporario: interruptor +
                    // quantos dumps no arquivo de log (com rotacao).
                    Map<String, Object> status = new HashMap<>();
                    status.put("ligado", prefs.getBoolean(
                            CorridaAccessibilityService.KEY_DIAG_LIGADO,
                            true));
                    status.put("quantidade", podarLogDepurador());
                    status.put("erroLeitura", ultimoErroLeituraLog);
                    result.success(status);
                    break;
                }
                case "diagDefinir": {
                    // Coleta de telas sempre ativa (motor novo
                    // 31/12): setter legado nao desliga; apagar
                    // o log existente segue diagLimpar/logLimpar.
                    prefs.edit().putBoolean(
                            CorridaAccessibilityService.KEY_DIAG_LIGADO,
                            true).apply();
                    result.success(null);
                    break;
                }
                case "diagTexto": {
                    // Depurador so com allowlist tecnica; bloco
                    // legado com texto bruto e expurgado antes.
                    CorridaAccessibilityService
                            .expurgarDepuradorLegado(activity);
                    podarLogDepurador();
                    String texto = "";
                    try {
                        java.io.File arquivo = arquivoLogDepurador();
                        if (arquivo.exists()) {
                            texto = new String(java.nio.file.Files
                                    .readAllBytes(arquivo.toPath()),
                                    java.nio.charset.StandardCharsets
                                            .UTF_8);
                        }
                    } catch (Exception e) {
                        texto = "ERRO ao ler o log do depurador: "
                                + e.getClass().getSimpleName()
                                + (e.getMessage() == null
                                        ? "" : ": " + e.getMessage());
                    }
                    result.success(texto);
                    break;
                }
                case "diagLimpar": {
                    try {
                        java.nio.file.Files.deleteIfExists(
                                arquivoLogDepurador().toPath());
                    } catch (Exception ignored) {
                    }
                    result.success(null);
                    break;
                }
                case "compartilharLog": {
                    // Log mascarado curto (<=12 mil caracteres):
                    // texto no intent e seguro.
                    String texto = call.argument("texto");
                    Intent enviar = new Intent(Intent.ACTION_SEND);
                    enviar.setType("text/plain");
                    enviar.putExtra(Intent.EXTRA_SUBJECT,
                            "Diagnóstico — leitura de corrida");
                    enviar.putExtra(Intent.EXTRA_TEXT,
                            texto == null ? "" : texto);
                    try {
                        activity.startActivity(Intent.createChooser(
                                enviar, "Compartilhar log"));
                        result.success("ok");
                    } catch (Exception e) {
                        result.success("erro: "
                                + e.getClass().getSimpleName());
                    }
                    break;
                }
                case "compartilharFeedback": {
                    // v65 (Marcus 11:33): direto, sem previa.
                    // Pacote zip com feedback.txt + ultima
                    // imagem do OCR (se recente); origem local
                    // apagada apos montar, zip expira curto.
                    String textoFeedback = call.argument("texto");
                    result.success(compartilharFeedback(
                            textoFeedback == null ? "" : textoFeedback));
                    break;
                }
                case "compartilharLogDepurador": {
                    // v27 BUG: o dump inteiro (ate 2 MB) ia como
                    // EXTRA_TEXT; o limite de transacao do Binder
                    // (~1 MB) estourava com
                    // TransactionTooLargeException engolida em
                    // silencio e nada acontecia no aparelho.
                    // Agora vai como ANEXO zip via FileProvider,
                    // com permissao de leitura da URI.
                    result.success(compartilharLogDepurador());
                    break;
                }
                case "imagemFeedback": {
                    // Botao unico (Marcus 30/12): ultima imagem
                    // OCR recente reduzida em base64 p/ caixa
                    // central; origem NAO apaga aqui.
                    result.success(imagemFeedbackBase64());
                    break;
                }
                case "vincularCycleIdImagem": {
                    // Dart propaga o cycleId REAL do ciclo que
                    // nasceu do captureId; Java nunca inventa
                    // cycleId a partir do captureId. Retorna
                    // true so com vinculo casado (captureId
                    // identico ao da imagem guardada).
                    String captureId = call.argument("captureId");
                    String cycleId = call.argument("cycleId");
                    result.success(CorridaAccessibilityService
                            .vincularCycleIdImagem(activity,
                                    captureId, cycleId));
                    break;
                }
                case "apagarImagemFeedback": {
                    CorridaAccessibilityService
                            .apagarImagemFeedback(activity);
                    result.success(null);
                    break;
                }
                case "salvarLogDownloads": {
                    // v27 alternativa manual: zip em Downloads,
                    // caminho exato devolvido para a tela.
                    result.success(salvarLogDownloads());
                    break;
                }
                default:
                    result.notImplemented();
            }
        });
    }

    /** Compacta o log do depurador num zip (cache interno). */
    private java.io.File zipDoLog() throws Exception {
        CorridaAccessibilityService
                .expurgarDepuradorLegado(activity);
        podarLogDepurador();
        java.io.File origem = arquivoLogDepurador();
        if (!origem.exists() || origem.length() == 0) {
            throw new IllegalStateException(
                    "nenhuma tela registrada ainda");
        }
        java.io.File dir = new java.io.File(
                activity.getCacheDir(), "compartilhados");
        if (!dir.exists()) dir.mkdirs();
        java.io.File zip = new java.io.File(dir,
                MarcaVersao.nomeArquivo(activity,
                        "depurador_tela", ".zip"));
        String conteudo = new String(java.nio.file.Files
                .readAllBytes(origem.toPath()),
                java.nio.charset.StandardCharsets.UTF_8);
        // Indice por versao de origem dos snapshots; snapshot
        // sem etiqueta e anterior a v70, sem carimbo inventado.
        java.util.Map<String, Integer> porVersao =
                new java.util.LinkedHashMap<>();
        for (String bloco : conteudo.split("(?m)(?=^=== \\d+ )")) {
            if (bloco.trim().isEmpty()) continue;
            java.util.regex.Matcher m = java.util.regex.Pattern
                    .compile("\\(v(\\d+) \u2022 ([0-9.]+)\\)")
                    .matcher(bloco);
            String chave = m.find()
                    ? "v" + m.group(1) + " \u2022 " + m.group(2)
                    : "sem marca de versao (anterior a v70)";
            porVersao.merge(chave, 1, Integer::sum);
        }
        StringBuilder indice = new StringBuilder();
        indice.append("Snapshots por versao de origem:\n");
        for (java.util.Map.Entry<String, Integer> e
                : porVersao.entrySet()) {
            indice.append("- ").append(e.getKey()).append(": ")
                    .append(e.getValue()).append("\n");
        }
        indice.append("\n");
        try (java.util.zip.ZipOutputStream saida =
                     new java.util.zip.ZipOutputStream(
                             new java.io.FileOutputStream(zip))) {
            saida.putNextEntry(new java.util.zip.ZipEntry(
                    "manifesto.json"));
            saida.write(MarcaVersao.manifesto(activity,
                    "depurador-tela", false, "")
                    .getBytes(java.nio.charset.StandardCharsets.UTF_8));
            saida.closeEntry();
            saida.putNextEntry(new java.util.zip.ZipEntry(
                    "depurador_tela-v" + MarcaVersao.codigo(activity)
                            + "-" + MarcaVersao.nome(activity)
                            + ".log"));
            saida.write((MarcaVersao.cabecalho(activity,
                    "Controle \u2014 depurador de tela")
                    + indice + conteudo)
                    .getBytes(java.nio.charset.StandardCharsets.UTF_8));
            saida.closeEntry();
        }
        return zip;
    }

    private void limparZipsFeedbackExpirados() {
        try {
            java.io.File dir = new java.io.File(
                    activity.getCacheDir(), "compartilhados");
            java.io.File[] arquivos = dir.listFiles();
            if (arquivos == null) return;
            long agora = System.currentTimeMillis();
            for (java.io.File f : arquivos) {
                if (f.getName().startsWith("feedback-")
                        && agora - f.lastModified() > 15L * 60 * 1000) {
                    java.nio.file.Files.deleteIfExists(f.toPath());
                }
            }
        } catch (Throwable ignored) {
        }
    }

    private Map<String, Object> compartilharFeedback(String texto) {
        Map<String, Object> r = new HashMap<>();
        try {
            limparZipsFeedbackExpirados();
            CorridaAccessibilityService
                    .apagarImagemFeedbackExpirada(activity);
            // Decifra so em memoria, no toque de enviar.
            byte[] imagemBytes = CorridaAccessibilityService
                    .lerImagemFeedbackBytes(activity);
            boolean comImagem = imagemBytes != null
                    && imagemBytes.length > 0;
            java.io.File dir = new java.io.File(
                    activity.getCacheDir(), "compartilhados");
            if (!dir.exists()) dir.mkdirs();
            // v70 marca d'agua: nome do pacote, cabecalho,
            // manifesto JSON e imagem etiquetados por versao.
            SharedPreferences prefsFb = activity
                    .getSharedPreferences(
                            CorridaAccessibilityService.PREFS,
                            Context.MODE_PRIVATE);
            String imagemVersao = comImagem ? prefsFb.getString(
                    CorridaAccessibilityService.KEY_IMAGEM_VERSAO,
                    "") : "";
            long imagemMs = comImagem ? prefsFb.getLong(
                    CorridaAccessibilityService.KEY_IMAGEM_MS, 0) : 0;
            String imagemCaptureId = comImagem
                    ? prefsFb.getString(
                            CorridaAccessibilityService
                                    .KEY_IMAGEM_CAPTURE_ID, "")
                    : "";
            // cycleId so o REAL vinculado pelo Dart; legado
            // com cycleId == captureId e pendente declarado,
            // nunca identidade de ciclo inventada.
            String imagemCycleId = comImagem
                    ? CorridaAccessibilityService
                            .cycleIdImagemReal(prefsFb)
                    : "";
            boolean imagemCyclePendente = comImagem
                    && imagemCycleId.isEmpty();
            String imagemPacote = comImagem
                    ? prefsFb.getString(
                            CorridaAccessibilityService
                                    .KEY_IMAGEM_PACOTE, "")
                    : "";
            String imagemTipo = comImagem
                    ? prefsFb.getString(
                            CorridaAccessibilityService
                                    .KEY_IMAGEM_TIPO_OFERTA, "")
                    : "";
            // Sem captureId a imagem nao entra; sem cycleId
            // real ela entra com a pendencia declarada.
            if (comImagem && (imagemCaptureId == null
                    || imagemCaptureId.isEmpty())) {
                comImagem = false;
                imagemBytes = null;
                imagemCyclePendente = false;
            }
            java.io.File zip = new java.io.File(dir,
                    MarcaVersao.nomeArquivo(activity,
                            "feedback", ".zip"));
            try (java.util.zip.ZipOutputStream saida =
                    new java.util.zip.ZipOutputStream(
                            new java.io.FileOutputStream(zip))) {
                saida.putNextEntry(new java.util.zip.ZipEntry(
                        "manifesto.json"));
                saida.write(MarcaVersao.manifesto(activity,
                        "feedback-leitor", comImagem, imagemVersao)
                        .getBytes(java.nio.charset
                                .StandardCharsets.UTF_8));
                saida.closeEntry();
                saida.putNextEntry(new java.util.zip.ZipEntry(
                        "feedback-v" + MarcaVersao.codigo(activity)
                                + "-" + MarcaVersao.nome(activity)
                                + ".txt"));
                String vinculoImagem = comImagem
                        ? "imagemCaptureId=" + imagemCaptureId
                                + "\nimagemCycleId="
                                + imagemCycleId
                                + "\nimagemCycleIdPendente="
                                + imagemCyclePendente
                                + "\nimagemPacote="
                                + imagemPacote
                                + "\nimagemTipoOferta="
                                + imagemTipo
                                + "\nimagemColetadaMs="
                                + imagemMs + "\n"
                        : "imagemCaptureId=nenhuma\n";
                saida.write((MarcaVersao.cabecalho(activity,
                        "Controle \u2014 feedback do leitor")
                        + vinculoImagem + texto)
                        .getBytes(java.nio.charset
                                .StandardCharsets.UTF_8));
                saida.closeEntry();
                if (comImagem) {
                    String sufixo = imagemVersao == null
                            || imagemVersao.isEmpty()
                            ? "sem-marca"
                            : imagemVersao.replaceAll(
                                    "[^A-Za-z0-9.]+", "-")
                                    .replaceAll("^-|-$", "");
                    String captureCurto = imagemCaptureId
                            .length() >= 8
                            ? imagemCaptureId.substring(0, 8)
                            : imagemCaptureId;
                    saida.putNextEntry(new java.util.zip.ZipEntry(
                            "ultima_imagem_ocr-" + sufixo
                                    + "-capture-" + captureCurto
                                    + ".jpg"));
                    // Faixa de versao/capture ABAIXO da imagem.
                    if (!escreverImagemComFaixa(imagemBytes,
                            imagemVersao, imagemMs,
                            captureCurto, saida)) {
                        saida.write(imagemBytes);
                    }
                    saida.closeEntry();
                }
                // Imediato 6: cofre inteiro no pacote — os 4
                // slots relevantes saem, cada foto com o
                // metadado DO SLOT (captureId/cycleId/hora),
                // nunca o global de outra foto.
                StringBuilder cofreTxt = new StringBuilder();
                for (String slot
                        : PoliticaCofreFotosV3.SLOTS) {
                    byte[] slotBytes = CorridaAccessibilityService
                            .lerImagemSlotBytes(activity, slot);
                    String[] meta = CorridaAccessibilityService
                            .metadadoImagemSlot(activity, slot);
                    if (slotBytes == null
                            || slotBytes.length == 0
                            || meta[2].isEmpty()) {
                        cofreTxt.append(slot)
                                .append("=vazio\n");
                        continue;
                    }
                    long slotMs = 0;
                    try {
                        slotMs = Long.parseLong(meta[1]);
                    } catch (Throwable ignored) {
                    }
                    String slotCaptureCurto = meta[2].length() >= 8
                            ? meta[2].substring(0, 8) : meta[2];
                    cofreTxt.append(slot)
                            .append(" captureId=").append(meta[2])
                            .append(" cycleId=").append(meta[3])
                            .append(" cyclePendente=")
                            .append(meta[4])
                            .append(" pacote=").append(meta[5])
                            .append(" tipo=").append(meta[6])
                            .append(" coletadaMs=")
                            .append(meta[1])
                            .append(" versao=").append(meta[0])
                            .append("\n");
                    saida.putNextEntry(new java.util.zip.ZipEntry(
                            "cofre-" + slot + "-capture-"
                                    + slotCaptureCurto + ".jpg"));
                    if (!escreverImagemComFaixa(slotBytes,
                            meta[0], slotMs, slotCaptureCurto,
                            saida)) {
                        saida.write(slotBytes);
                    }
                    saida.closeEntry();
                }
                saida.putNextEntry(new java.util.zip.ZipEntry(
                        "cofre_slots.txt"));
                saida.write(cofreTxt.toString().getBytes(
                        java.nio.charset.StandardCharsets.UTF_8));
                saida.closeEntry();
            }
            // A criacao do ZIP nao comprova envio: o chooser pode
            // ser cancelado ou o app de destino pode falhar. Mantem a
            // origem cifrada ate o proximo ciclo explicito do cofre.
            new android.os.Handler(android.os.Looper.getMainLooper())
                    .postDelayed(() -> {
                        try {
                            java.nio.file.Files.deleteIfExists(
                                    zip.toPath());
                        } catch (Throwable ignored) {
                        }
                    }, 15L * 60 * 1000);
            Uri uri = androidx.core.content.FileProvider
                    .getUriForFile(activity,
                            activity.getPackageName()
                                    + ".fileprovider", zip);
            Intent enviar = new Intent(Intent.ACTION_SEND);
            enviar.setType("application/zip");
            enviar.putExtra(Intent.EXTRA_STREAM, uri);
            enviar.putExtra(Intent.EXTRA_SUBJECT,
                    "Feedback — Controle Diário");
            enviar.putExtra(Intent.EXTRA_TEXT,
                    "Feedback do leitor"
                            + (comImagem
                                    ? " com a última imagem coletada."
                                    : "."));
            enviar.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            enviar.setClipData(android.content.ClipData
                    .newRawUri("feedback", uri));
            activity.startActivity(Intent.createChooser(
                    enviar, "Enviar feedback"));
            r.put("ok", true);
            r.put("comImagem", comImagem);
            r.put("captureId", imagemCaptureId);
            r.put("cycleId", imagemCycleId);
            r.put("cycleIdPendente", imagemCyclePendente);
            r.put("arquivo", zip.getName());
            r.put("bytes", zip.length());
        } catch (Throwable e) {
            r.put("ok", false);
            r.put("comImagem", false);
            r.put("erro", e.getClass().getSimpleName()
                    + (e.getMessage() == null
                            ? "" : ": " + e.getMessage()));
        }
        return r;
    }

    /** v70: faixa preta ABAIXO da imagem coletada com a
     *  versao de origem e a hora da coleta. Nao cobre nenhum
     *  pixel do card; se decodificar falhar, devolve false e
     *  o chamador copia a imagem original etiquetada pelo
     *  nome do arquivo + manifesto. */
    private boolean escreverImagemComFaixa(byte[] imagemBytes,
            String versaoOrigem, long coletadaMs,
            String captureCurto,
            java.io.OutputStream saida) {
        try {
            android.graphics.Bitmap original =
                    android.graphics.BitmapFactory
                            .decodeByteArray(imagemBytes, 0,
                                    imagemBytes.length);
            if (original == null) return false;
            int faixa = Math.max(48, original.getHeight() / 24);
            android.graphics.Bitmap marcada =
                    android.graphics.Bitmap.createBitmap(
                            original.getWidth(),
                            original.getHeight() + faixa,
                            android.graphics.Bitmap.Config.ARGB_8888);
            android.graphics.Canvas canvas =
                    new android.graphics.Canvas(marcada);
            canvas.drawBitmap(original, 0, 0, null);
            android.graphics.Paint fundo =
                    new android.graphics.Paint();
            fundo.setColor(android.graphics.Color.BLACK);
            canvas.drawRect(0, original.getHeight(),
                    original.getWidth(),
                    original.getHeight() + faixa, fundo);
            android.graphics.Paint texto =
                    new android.graphics.Paint(
                            android.graphics.Paint.ANTI_ALIAS_FLAG);
            texto.setColor(android.graphics.Color.WHITE);
            texto.setTextSize(faixa * 0.55f);
            String quando = coletadaMs > 0
                    ? new java.text.SimpleDateFormat(
                            "dd/MM HH:mm",
                            java.util.Locale.getDefault())
                            .format(new java.util.Date(coletadaMs))
                    : "";
            String rotulo = "Controle "
                    + (versaoOrigem == null
                            || versaoOrigem.isEmpty()
                            ? MarcaVersao.etiqueta(activity)
                            : versaoOrigem)
                    + (quando.isEmpty() ? ""
                            : " \u2014 coletada " + quando)
                    + " \u2014 capture " + captureCurto;
            canvas.drawText(rotulo, faixa * 0.3f,
                    original.getHeight() + faixa * 0.72f, texto);
            boolean ok = marcada.compress(
                    android.graphics.Bitmap.CompressFormat.JPEG,
                    88, saida);
            original.recycle();
            marcada.recycle();
            return ok;
        } catch (Throwable t) {
            return false;
        }
    }

    /** Imagem OCR recente reduzida (JPEG <=45 KB) em base64,
     *  para caber no limite de texto da caixa central junto
     *  do diagnostico e do depurador. Vazio sem imagem. */
    private Map<String, Object> imagemFeedbackBase64() {
        Map<String, Object> r = new HashMap<>();
        r.put("base64", "");
        try {
            byte[] imagemBytes = CorridaAccessibilityService
                    .lerImagemFeedbackBytes(activity);
            if (imagemBytes == null
                    || imagemBytes.length == 0) return r;
            SharedPreferences prefsImg = activity
                    .getSharedPreferences(
                            CorridaAccessibilityService.PREFS,
                            Context.MODE_PRIVATE);
            String captureId = prefsImg.getString(
                    CorridaAccessibilityService
                            .KEY_IMAGEM_CAPTURE_ID, "");
            if (captureId == null || captureId.isEmpty()) {
                return r;
            }
            r.put("captureId", captureId);
            String cycleIdReal = CorridaAccessibilityService
                    .cycleIdImagemReal(prefsImg);
            r.put("cycleId", cycleIdReal);
            r.put("cycleIdPendente", cycleIdReal.isEmpty());
            r.put("coletadaMs", prefsImg.getLong(
                    CorridaAccessibilityService.KEY_IMAGEM_MS, 0));
            r.put("pacote", prefsImg.getString(
                    CorridaAccessibilityService
                            .KEY_IMAGEM_PACOTE, ""));
            r.put("tipoOferta", prefsImg.getString(
                    CorridaAccessibilityService
                            .KEY_IMAGEM_TIPO_OFERTA, ""));
            android.graphics.Bitmap bmp =
                    android.graphics.BitmapFactory
                            .decodeByteArray(imagemBytes, 0,
                                    imagemBytes.length);
            if (bmp == null) return r;
            // Auditoria 30/12: reduzir largura tambem, senao
            // imagem densa voltava vazia e o pacote dizia
            // "nenhuma imagem recente" havendo imagem.
            byte[] dados = null;
            int[] larguras = {720, 540, 420, 320};
            for (int alvo : larguras) {
                int largura = Math.min(bmp.getWidth(), alvo);
                android.graphics.Bitmap atual = bmp;
                if (largura < bmp.getWidth()) {
                    int altura = Math.max(1, Math.round(
                            bmp.getHeight() * (largura
                                    / (float) bmp.getWidth())));
                    atual = android.graphics.Bitmap
                            .createScaledBitmap(
                                    bmp, largura, altura, true);
                }
                for (int qualidade = 70; qualidade >= 25;
                        qualidade -= 15) {
                    java.io.ByteArrayOutputStream saida =
                            new java.io.ByteArrayOutputStream();
                    atual.compress(
                            android.graphics.Bitmap
                                    .CompressFormat.JPEG,
                            qualidade, saida);
                    dados = saida.toByteArray();
                    if (dados.length <= 45000) break;
                }
                if (atual != bmp) atual.recycle();
                if (dados != null && dados.length <= 45000) break;
            }
            bmp.recycle();
            if (dados != null && dados.length <= 45000) {
                r.put("base64", android.util.Base64.encodeToString(
                        dados, android.util.Base64.NO_WRAP));
                r.put("bytes", (long) dados.length);
            }
        } catch (Throwable ignored) {
            r.put("base64", "");
        }
        return r;
    }

    private Map<String, Object> compartilharLogDepurador() {
        Map<String, Object> r = new HashMap<>();
        try {
            java.io.File zip = zipDoLog();
            Uri uri = androidx.core.content.FileProvider
                    .getUriForFile(activity,
                            activity.getPackageName()
                                    + ".fileprovider", zip);
            Intent enviar = new Intent(Intent.ACTION_SEND);
            enviar.setType("application/zip");
            enviar.putExtra(Intent.EXTRA_STREAM, uri);
            enviar.putExtra(Intent.EXTRA_SUBJECT,
                    "Log do depurador — Controle Diário");
            enviar.putExtra(Intent.EXTRA_TEXT,
                    "Dump temporário das telas Uber/99 "
                            + "(allowlist técnica, sem nome/endereço/nota).");
            enviar.addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION);
            enviar.setClipData(android.content.ClipData
                    .newRawUri("log do depurador", uri));
            activity.startActivity(Intent.createChooser(
                    enviar, "Compartilhar log do depurador"));
            r.put("ok", true);
            r.put("arquivo", zip.getName());
            r.put("bytes", zip.length());
        } catch (Throwable e) {
            r.put("ok", false);
            r.put("erro", e.getClass().getSimpleName()
                    + (e.getMessage() == null
                            ? "" : ": " + e.getMessage()));
        }
        return r;
    }

    private Map<String, Object> salvarLogDownloads() {
        Map<String, Object> r = new HashMap<>();
        try {
            java.io.File zip = zipDoLog();
            byte[] dados = java.nio.file.Files
                    .readAllBytes(zip.toPath());
            String caminho;
            if (Build.VERSION.SDK_INT >= 29) {
                android.content.ContentValues valores =
                        new android.content.ContentValues();
                valores.put(android.provider.MediaStore
                        .Downloads.DISPLAY_NAME, zip.getName());
                valores.put(android.provider.MediaStore
                        .Downloads.MIME_TYPE, "application/zip");
                valores.put(android.provider.MediaStore
                        .Downloads.RELATIVE_PATH,
                        android.os.Environment
                                .DIRECTORY_DOWNLOADS);
                Uri destino = activity.getContentResolver().insert(
                        android.provider.MediaStore.Downloads
                                .EXTERNAL_CONTENT_URI, valores);
                if (destino == null) {
                    throw new IllegalStateException(
                            "MediaStore recusou o arquivo");
                }
                try (java.io.OutputStream saida = activity
                        .getContentResolver()
                        .openOutputStream(destino)) {
                    if (saida == null) {
                        throw new IllegalStateException(
                                "sem fluxo de escrita");
                    }
                    saida.write(dados);
                }
                caminho = "Downloads/" + zip.getName();
            } else {
                java.io.File dir = activity
                        .getExternalFilesDir(
                                android.os.Environment
                                        .DIRECTORY_DOWNLOADS);
                if (dir == null) {
                    throw new IllegalStateException(
                            "sem pasta externa");
                }
                java.io.File copia =
                        new java.io.File(dir, zip.getName());
                java.nio.file.Files.write(copia.toPath(), dados);
                caminho = copia.getAbsolutePath();
            }
            r.put("ok", true);
            r.put("caminho", caminho);
            r.put("bytes", (long) dados.length);
        } catch (Throwable e) {
            r.put("ok", false);
            r.put("erro", e.getClass().getSimpleName()
                    + (e.getMessage() == null
                            ? "" : ": " + e.getMessage()));
        }
        return r;
    }

    private String ultimoErroLeituraLog = "";

    private java.io.File arquivoLogDepurador() {
        return new java.io.File(activity.getFilesDir(),
                CorridaAccessibilityService.ARQUIVO_LOG_DEPURADOR);
    }

    /** Rotacao do arquivo de log (48h/limites) e quantos dumps
     *  restaram. */
    private int podarLogDepurador() {
        try {
            CorridaAccessibilityService
                    .expurgarDepuradorLegado(activity);
            java.io.File arquivo = arquivoLogDepurador();
            java.util.List<String> blocos =
                    CorridaAccessibilityService.lerBlocosLog(arquivo);
            java.util.List<String> podados =
                    CorridaAccessibilityService.podarBlocosLog(
                            blocos, System.currentTimeMillis());
            if (podados.size() != blocos.size()) {
                CorridaAccessibilityService.escreverBlocosLog(
                        arquivo, podados);
            }
            ultimoErroLeituraLog = "";
            return podados.size();
        } catch (Exception e) {
            // v24: erro de leitura/poda aparece na tela.
            ultimoErroLeituraLog = e.getClass().getSimpleName()
                    + (e.getMessage() == null
                            ? "" : ": " + e.getMessage());
            return 0;
        }
    }

    private boolean bateriaSemRestricoes() {
        try {
            PowerManager pm = (PowerManager) activity
                    .getSystemService(Context.POWER_SERVICE);
            return pm != null && pm.isIgnoringBatteryOptimizations(
                    activity.getPackageName());
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * v83 (Paulo): um toque ate o servico do Controle, nao ate
     * a lista generica — quando o aparelho permite. Cadeia com
     * dono unico (popup do app e acao "Religar" da notificacao
     * usam esta): 1) detalhes do servico (Android novo, se a
     * acao existir no aparelho); 2) lista de acessibilidade
     * com o servico destacado (extras de fragmento do
     * Settings); 3) lista de acessibilidade simples, onde o
     * passo a passo do app guia pelo nome exato. Fabricante
     * varia: cada degrau so entra se resolver no aparelho, e
     * falha de um cai no seguinte — nunca silencio.
     */
    static Intent intentAcessibilidade(Context ctx) {
        ComponentName servico = new ComponentName(ctx,
                CorridaAccessibilityService.class);
        // 1) Detalhes diretos do servico, se o Android tiver.
        Intent detalhes = new Intent(
                "android.settings.ACCESSIBILITY_DETAILS_SETTINGS");
        detalhes.putExtra(
                "android.provider.extra.ACCESSIBILITY_SERVICE_COMPONENT_NAME",
                servico.flattenToString());
        if (detalhes.resolveActivity(ctx.getPackageManager()) != null) {
            return detalhes;
        }
        // 2) Lista com destaque no servico (AOSP/Settings).
        Intent lista = new Intent(
                Settings.ACTION_ACCESSIBILITY_SETTINGS);
        android.os.Bundle args = new android.os.Bundle();
        args.putString(":settings:fragment_args_key",
                servico.flattenToString());
        lista.putExtra(":settings:fragment_args_key",
                servico.flattenToString());
        lista.putExtra(":settings:show_fragment_args", args);
        return lista;
    }

    static void abrirAcessibilidade(Context ctx) {
        try {
            Intent intent = intentAcessibilidade(ctx);
            if (!(ctx instanceof Activity)) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            }
            ctx.startActivity(intent);
            return;
        } catch (Exception ignored) {
        }
        try {
            Intent simples = new Intent(
                    Settings.ACTION_ACCESSIBILITY_SETTINGS);
            if (!(ctx instanceof Activity)) {
                simples.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            }
            ctx.startActivity(simples);
        } catch (Exception ignored) {
        }
    }

    private void abrirConfiguracoesApp() {
        try {
            Intent intent = new Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:" + activity.getPackageName()));
            activity.startActivity(intent);
        } catch (Exception ignored) {
        }
    }

    private boolean servicoAtivo() {
        try {
            String habilitados = Settings.Secure.getString(
                    activity.getContentResolver(),
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            if (habilitados == null) return false;
            String servico = activity.getPackageName()
                    + "/.CorridaAccessibilityService";
            String servicoCompleto = activity.getPackageName()
                    + "/" + activity.getPackageName()
                    + ".CorridaAccessibilityService";
            return habilitados.contains(servico)
                    || habilitados.contains(servicoCompleto);
        } catch (Exception e) {
            return false;
        }
    }
}
