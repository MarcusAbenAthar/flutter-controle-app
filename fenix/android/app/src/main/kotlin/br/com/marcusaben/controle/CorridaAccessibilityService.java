package br.com.marcusaben.controle;

import br.com.marcusaben.controle.reader.domain.ContadoresVersaoV3;
import br.com.marcusaben.controle.reader.domain.DetectorDerivaLayoutV3;
import br.com.marcusaben.controle.reader.domain.DetectorOferta;
import br.com.marcusaben.controle.reader.domain.LeitorDecisoes;
import br.com.marcusaben.controle.reader.domain.OlhosV3;
import br.com.marcusaben.controle.reader.domain.PoliticaCofreFotosV3;
import br.com.marcusaben.controle.reader.domain.PortaoColetaV3;
import br.com.marcusaben.controle.reader.domain.RegrasV3;

import android.Manifest;
import android.accessibilityservice.AccessibilityService;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.IntentFilter;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationManager;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.ColorMatrix;
import android.graphics.ColorMatrixColorFilter;
import android.graphics.ColorSpace;
import android.graphics.Paint;
import android.graphics.Rect;
import android.hardware.HardwareBuffer;
import android.os.Build;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.view.Display;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.accessibility.AccessibilityWindowInfo;

import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.text.Text;
import com.google.mlkit.vision.text.TextRecognition;
import com.google.mlkit.vision.text.TextRecognizer;
import com.google.mlkit.vision.text.latin.TextRecognizerOptions;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Leitura de corrida aceita (v14; feedback visual na v19) —
 * SOMENTE REGISTRO.
 *
 * Este servico apenas le textos da tela da Uber Driver e da 99
 * Motorista. Ele NUNCA clica, aceita, recusa ou rola a tela.
 * v44 (aprovado pelo Marcus 24/12): quando o card/lista aparece
 * e a arvore vem SEM valor (lista da 99 e Flutter sem semantica,
 * 0 textos), captura a tela UMA vez em memoria
 * (takeScreenshot, Android 11+), le valor/km/tempo com OCR no
 * aparelho (ML Kit) e descarta a imagem na hora — nunca salva,
 * nunca envia, nunca loga imagem nem texto bruto. Chave
 * "Ler valor do card pela tela" na Conta desliga e volta ao
 * valor pendente editavel. Arvore com valor nao captura nada. Linhas com rua/numero e linhas que parecem nome de pessoa
 * sao descartadas aqui, antes de qualquer gravacao: o que fica na
 * fila local sao so linhas com valor/km/tempo/parada/status e
 * bairro-cidade-UF, para o parser Dart registrar a corrida.
 * Desativado por padrao: so funciona se o motorista ativar nas
 * configuracoes de acessibilidade do Android.
 *
 * v21: log real de 23/12 8h26 provou que a tela da Uber durante
 * a corrida nao mostra valor (so categoria/km/min e sinais de
 * fase) e que "Destino de <nome>" vazava o nome do passageiro
 * no log. Agora o nome e mascarado na coleta, as fases reais
 * (Aguardando usuario, Destino de [nome], Solicitacoes
 * pausadas, Entrega Comfort/UberX, Como foi a viagem?) sao
 * reconhecidas e corrida sem valor tambem avisa/anota, sem
 * inventar R$ 0,00 (v75: o aviso usa o valor do card; sem
 * card capturado, declara a ausencia do card).
 *
 * v20: correcao do teste real de 23/12 — a cortina de
 * notificacoes aberta sobre a Uber era lida como se fosse a tela
 * da corrida (titulo de musica do Spotify virou destino, a
 * propria notificacao do leitor e "Tendencias de ganhos" entraram
 * no log, e saiu registro "Uber R$ 0,00"). Agora a janela lida tem
 * que ser do proprio app de corrida, fase exige sinal forte
 * combinado e aviso so sai com valor real.
 *
 * v22: depurador de tela TEMPORARIO (pedido do Marcus em
 * 23/12, palavras dele: "Nao mascare nada, exiba tudo, e como
 * se fosse um depurador, um dump. Deixa registrar, mas quando
 * resolver o problema, a gente impede o registro. Nao registrar
 * em banco, registrar em log."): dump completo da arvore da
 * tela Uber/99 (hierarquia, posicoes, textos) SEM mascara,
 * gravado SOMENTE em arquivo de log local no aparelho — nunca
 * em banco, nunca sincronizado, nunca em backup. Maximo 100
 * snapshots, retencao 48h, dedupe por assinatura da tela.
 * Interruptor "Depurador de tela (temporario)" na Conta:
 * desligar impede novos registros. O registro permanente de
 * corridas NAO muda: sem nome, sem endereco completo.
 *
 * v23: interruptor principal "Monitoramento de corridas" na
 * Conta. Desligado = zero leitura de tela: o servico ignora
 * todos os eventos (nao coleta linhas, nao gera dump, nao
 * anota, nao avisa), mas a permissao de acessibilidade do
 * Android continua concedida — o portao e interno e imediato.
 * 30/12/2026: desligado de verdade = NENHUMA notificacao do
 * leitor (nem persistente "desligado"), bolinha/semáforo
 * somem, vigia nao alerta nem republica, app quieto. Religar
 * no interruptor restaura persistente e preferencias sem
 * conceder acessibilidade de novo. Sinal de vida: ultimo
 * evento Uber/99 recebido
 * (hora + app) gravado nas preferencias para a Conta mostrar,
 * distinguindo "ativo sem tela nova" de "servico morto".
 *
 * v24: rua 23/12 11h37 — depurador ativo, corrida 99 feita,
 * "Nenhuma tela registrada ainda" e religar nao resolveu.
 * Causas possiveis eram todas silenciosas: filtro packageNames
 * do XML escondia pacote real diferente, trava de janela v20
 * descartava tudo com navegacao externa (Maps/Waze) na frente,
 * servico habilitado nas configuracoes mas nao conectado
 * (atualizacao fora da Play Store/HyperOS) e excecoes engolidas.
 * Agora: sem packageNames no XML (evento de outro app so conta
 * o nome do pacote, conteudo nunca e lido), contadores visiveis
 * na Conta, todo descarte registra motivo, janela de outro app
 * tenta subarvore do evento/janelas do pacote certo para o dump
 * (registro permanente continua protegido pela trava v20) e o
 * estado "conectado de fato" e exposto para a UI.
 * Print 11h48: servico LIGADO com aviso do sistema "Este
 * servico esta com problemas" — crashando/morrendo. Correcao
 * estrutural: Throwable capturado em todos os pontos de
 * entrada (Error nao caia no catch Exception), coleta
 * iterativa com teto de profundidade (recursao em arvore de
 * mapa = StackOverflowError), dump/fila fora da thread
 * principal (executor dedicado; arquivo de ate 2MB a cada
 * evento = ANR), onServiceConnected defensivo e icone de
 * notificacao do sistema (mipmap adaptativo como small icon
 * quebra em alguns aparelhos).
 *
 * v26: rua 23/12 16h43 — servico registra quando vivo (196
 * dumps) e depois desliga sozinho ("sem sinal desde 16:32").
 * A v24 sem packageNames gerou 17.976 eventos (17.699 de
 * outros apps): carga/bateria e convite para o MIUI/HyperOS
 * matar o processo. Agora: packageNames restaurado com os
 * pacotes corretos, throttle serio (mesma janela/pacote em
 * janela curta nao recoletada, teto de coletas por segundo,
 * executor sem fila infinita), queda registrada em prefs
 * (onUnbind/onDestroy com hora) e orientacao de bateria do
 * HyperOS na Conta.
 *
 * v39: rua 24/12 — turno inteiro na 99 sem anotar NENHUMA
 * corrida. Log so com [sem-fase]/[andamento-fraco] (km/h,
 * aviso de gravacao): o overlay de gravacao/navegacao da 99
 * e do MESMO pacote e, quando era a janela ativa, o servico
 * lia so ele e nunca enumerava a janela principal da corrida
 * (aceite/fim/valor vivem nela). Correcao: TODAS as janelas
 * do pacote sao lidas a cada evento (getWindows), cada uma
 * avaliada/enfileirada separada, com tipo/id/foco no dump;
 * throttle por janela (overlay inundando nao bloqueia a
 * principal); executor guarda a tarefa mais recente em vez
 * de descartar; contadores de saude por fase/janela e ultimo
 * sinal forte. XML: flagIncludeNotImportantViews e
 * notificationTimeout 100ms.
 *
 * v19: enquanto ligado, mantem a notificacao persistente "Leitor
 * de corridas ativo" e avisa "Corrida anotada" (dispensavel, sem
 * duplicar) quando detecta tela de corrida aceita/em andamento/
 * encerrada — feedback na rua, com outro app na frente, sem
 * esperar o motorista reabrir o Controle. Sem foreground service:
 * quem posta e o proprio servico de acessibilidade, que o sistema
 * ja mantem ligado.
 */
public class CorridaAccessibilityService extends AccessibilityService {
    static final String PREFS = "controle";
    static final String KEY_FILA = "leitura_fila_v1";
    // Localizacao precisa do leitor (opt-in na Conta, padrao
    // desligada; mesma chave string "1"/"0" de preferencias.dart).
    static final String KEY_LOCALIZACAO_PRECISA =
            "localizacao_precisa_leitor_v1";
    static final String KEY_LOG = "leitura_log_v1";
    // v22 depurador temporario: dump em ARQUIVO de log local,
    // nunca em banco/SharedPreferences de registros. So o
    // interruptor (configuracao) fica nas preferencias.
    // v84 auditoria Imediato: depurador nasce DESLIGADO (opt-in
    // na Conta). Chave nova ignora o "true" semeado nas versoes
    // anteriores para todo usuario; quem quiser, liga de novo.
    static final String KEY_DIAG_LIGADO = "leitura_diag_ligado_v84";
    // v23: portao principal do monitoramento (padrao ligado) e
    // sinal de vida (ultimo evento Uber/99 recebido).
    static final String KEY_MONITORAMENTO_LIGADO =
            "leitura_monitoramento_ligado";
    // v30: quem/quando mexeu no portao (app/notificacao), para a
    // tela diferenciar "desligado por voce" de "sem sinal" e
    // para toque acidental na notificacao ficar visivel.
    static final String KEY_MONITORAMENTO_ALTERADO_MS =
            "leitura_monitoramento_alterado_ms";
    static final String KEY_MONITORAMENTO_ORIGEM =
            "leitura_monitoramento_origem";
    static final String KEY_ULTIMO_EVENTO_MS = "leitura_ultimo_evento_ms";
    static final String KEY_ULTIMO_EVENTO_PACOTE =
            "leitura_ultimo_evento_pacote";
    // v24 contadores de diagnostico (sem dado pessoal: so
    // contagens, horas e nomes de pacote).
    static final String KEY_CONT_EVENTOS = "leitura_cont_eventos";
    static final String KEY_CONT_UBER = "leitura_cont_uber";
    static final String KEY_CONT_99 = "leitura_cont_99";
    static final String KEY_CONT_OUTROS = "leitura_cont_outros";
    static final String KEY_CONT_DUMPS = "leitura_cont_dumps";
    static final String KEY_DESCARTE_MOTIVO = "leitura_descarte_motivo";
    static final String KEY_DESCARTE_MS = "leitura_descarte_ms";
    static final String KEY_DESCARTE_PACOTE = "leitura_descarte_pacote";
    static final String KEY_ULTIMO_ERRO = "leitura_ultimo_erro";
    static final String KEY_ULTIMO_ERRO_MS = "leitura_ultimo_erro_ms";
    static final String KEY_CONECTADO = "leitura_conectado";
    static final String KEY_CONECTADO_MS = "leitura_conectado_ms";
    // v25: heartbeat persistido (60s + cada evento) e ultimo
    // evento por app. Flag estatico mente apos forcar parada.
    static final String KEY_HEARTBEAT_MS = "leitura_heartbeat_ms";
    static final String KEY_ULTIMO_UBER_MS = "leitura_ultimo_uber_ms";
    static final String KEY_ULTIMO_99_MS = "leitura_ultimo_99_ms";
    // v26: ultima queda do servico (onUnbind/onDestroy) com hora,
    // para a Conta dizer quando e como ele caiu.
    static final String KEY_MORTE_MOTIVO = "leitura_morte_motivo";
    static final String KEY_MORTE_MS = "leitura_morte_ms";
    // v39 contadores de saude: janelas lidas por tipo, fases
    // reconhecidas e ultimo sinal forte (aceita/andamento/
    // encerrada/espera) com hora — conferir no fim do turno
    // onde o fluxo parou, sem depender de log.
    static final String KEY_CONT_JANELAS_APP = "leitura_cont_janelas_app";
    static final String KEY_CONT_JANELAS_OVERLAY =
            "leitura_cont_janelas_overlay";
    static final String KEY_CONT_FASE_ACEITA = "leitura_cont_fase_aceita";
    static final String KEY_CONT_FASE_ANDAMENTO =
            "leitura_cont_fase_andamento";
    static final String KEY_CONT_FASE_ENCERRADA =
            "leitura_cont_fase_encerrada";
    static final String KEY_CONT_FASE_ESPERA = "leitura_cont_fase_espera";
    static final String KEY_CONT_FASE_FRACA = "leitura_cont_fase_fraca";
    static final String KEY_CONT_FASE_SEM = "leitura_cont_fase_sem";
    // v40: registros nascidos com valor do primeiro card.
    static final String KEY_CONT_VALOR_CARD = "leitura_cont_valor_card";
    // v44: chave da leitura do card pela tela (captura + OCR,
    // padrao ligada) e registros nascidos com valor lido dela.
    static final String KEY_LER_TELA_LIGADO =
            "leitura_ler_tela_ligado";
    static final String KEY_CONT_VALOR_TELA =
            "leitura_cont_valor_tela";
    // v56: oferta vista/capturada/motivo — provar na rua, sem
    // dump, se o card foi visto e por que o valor nao veio.
    static final String KEY_CONT_FASE_OFERTA =
            "leitura_cont_fase_oferta";
    static final String KEY_CONT_OFERTA_VISTA =
            "leitura_cont_oferta_vista";
    static final String KEY_CONT_OFERTA_ARVORE =
            "leitura_cont_oferta_arvore";
    static final String KEY_CONT_OFERTA_OCR =
            "leitura_cont_oferta_ocr";
    static final String KEY_CONT_OFERTA_OCR_VALOR =
            "leitura_cont_oferta_ocr_valor";
    static final String KEY_CONT_OFERTA_SEM_CAPTURA =
            "leitura_cont_oferta_sem_captura";
    static final String KEY_OFERTA_MOTIVO =
            "leitura_oferta_motivo";
    static final String KEY_OFERTA_MOTIVO_MS =
            "leitura_oferta_motivo_ms";
    static final String KEY_CONT_OFERTA_EXCLUSIVA =
            "leitura_cont_oferta_exclusiva";
    static final String KEY_CONT_OFERTA_RADAR =
            "leitura_cont_oferta_radar";
    static final String KEY_CONT_OFERTA_AGENDADA =
            "leitura_cont_oferta_agendada";
    static final String KEY_CONT_OFERTA_LISTA =
            "leitura_cont_oferta_lista";
    static final String KEY_ULTIMO_SINAL_FORTE_MS =
            "leitura_ultimo_sinal_forte_ms";
    static final String KEY_ULTIMO_SINAL_FORTE =
            "leitura_ultimo_sinal_forte";

    // Servico conectado DE FATO (onServiceConnected), nao so
    // habilitado nas configuracoes: atualizacao fora da Play
    // Store pode deixar habilitado sem vincular.
    private static volatile boolean conectado = false;
    private static volatile CorridaAccessibilityService instancia;

    static boolean servicoConectado() {
        return conectado;
    }

    /** v69: vinculo real agora (instancia viva neste processo).
     *  Habilitado nas configuracoes nao prova vinculo. */
    static boolean vinculadoAgora() {
        return conectado && instancia != null;
    }

    /** v69: recuperacao quando possivel. Instancia viva mas
     *  heartbeat parado (looper ocupado/congelado): grava
     *  heartbeat novo, rearma o relogio de 60s e republica a
     *  persistente honesta. Instancia morta: Android nao deixa
     *  religar servico de acessibilidade por codigo — quem
     *  avisa e o vigia (LeitorWatchdogJobService), com um
     *  toque pra tela certa. */
    static boolean tentarRecuperar(Context ctx) {
        CorridaAccessibilityService s = instancia;
        if (s == null || !conectado) return false;
        try {
            s.gravarHeartbeat();
            s.heartbeatHandler.removeCallbacks(s.heartbeatRunnable);
            s.heartbeatHandler.postDelayed(s.heartbeatRunnable, 60000);
            return true;
        } catch (Throwable t) {
            return false;
        }
    }

    /** v25: zera contadores de diagnostico (nao apaga log/dump). */
    static void zerarContadores(Context ctx) {
        SharedPreferences.Editor e = ctx.getSharedPreferences(
                PREFS, Context.MODE_PRIVATE).edit();
        e.putLong(KEY_CONT_EVENTOS, 0).putLong(KEY_CONT_UBER, 0)
                .putLong(KEY_CONT_99, 0).putLong(KEY_CONT_OUTROS, 0)
                .putLong(KEY_CONT_DUMPS, 0)
                .putLong(KEY_CONT_JANELAS_APP, 0)
                .putLong(KEY_CONT_JANELAS_OVERLAY, 0)
                .putLong(KEY_CONT_FASE_ACEITA, 0)
                .putLong(KEY_CONT_FASE_ANDAMENTO, 0)
                .putLong(KEY_CONT_FASE_ENCERRADA, 0)
                .putLong(KEY_CONT_FASE_ESPERA, 0)
                .putLong(KEY_CONT_FASE_FRACA, 0)
                .putLong(KEY_CONT_FASE_SEM, 0)
                .putLong(KEY_CONT_VALOR_CARD, 0)
                .putLong(KEY_CONT_VALOR_TELA, 0)
                .putLong(KEY_CONT_FASE_OFERTA, 0)
                .putLong(KEY_CONT_OFERTA_VISTA, 0)
                .putLong(KEY_CONT_OFERTA_ARVORE, 0)
                .putLong(KEY_CONT_OFERTA_OCR, 0)
                .putLong(KEY_CONT_OFERTA_OCR_VALOR, 0)
                .putLong(KEY_CONT_OFERTA_SEM_CAPTURA, 0)
                .putLong(KEY_CONT_OFERTA_EXCLUSIVA, 0)
                .putLong(KEY_CONT_OFERTA_RADAR, 0)
                .putLong(KEY_CONT_OFERTA_LISTA, 0)
                .putLong(KEY_CONT_OFERTA_AGENDADA, 0)
                .remove(KEY_OFERTA_MOTIVO)
                .remove(KEY_OFERTA_MOTIVO_MS)
                .remove(KEY_ULTIMO_SINAL_FORTE)
                .remove(KEY_ULTIMO_SINAL_FORTE_MS)
                .remove(KEY_DESCARTE_MOTIVO).remove(KEY_DESCARTE_MS)
                .remove(KEY_DESCARTE_PACOTE);
        // Motor V3 (feedback 17): zerar contadores recongela
        // a base da versao junto, eliminando deltas negativos.
        try {
            org.json.JSONObject baseZero = new org.json.JSONObject();
            for (java.util.Map.Entry<String, Long> be
                    : ContadoresVersaoV3.baseZerada(CHAVES_BASE_CONT).entrySet()) {
                baseZero.put(be.getKey(), be.getValue());
            }
            int atual = MarcaVersao.codigo(ctx);
            if (atual > 0) {
                e.putInt(KEY_CONT_BASE_VERSAO, atual);
            }
            e.putString(KEY_CONT_BASE_JSON, baseZero.toString());
        } catch (Throwable ignored) {
        }
        e.apply();
        CorridaAccessibilityService s = instancia;
        if (s != null) {
            s.contEventos = 0; s.contUber = 0; s.cont99 = 0;
            s.contOutros = 0; s.contDumps = 0;
            s.contJanelasApp = 0; s.contJanelasOverlay = 0;
            s.contFaseAceita = 0; s.contFaseAndamento = 0;
            s.contFaseEncerrada = 0; s.contFaseEspera = 0;
            s.contFaseFraca = 0; s.contFaseSem = 0;
            s.contFaseOferta = 0; s.contOfertaVista = 0;
            s.contOfertaArvore = 0; s.contOfertaOcr = 0;
            s.contOfertaOcrValor = 0; s.contOfertaSemCaptura = 0;
            s.contOfertaExclusiva = 0; s.contOfertaRadar = 0;
            s.contOfertaLista = 0; s.contOfertaAgendada = 0;
            s.ultimoSinalForte = ""; s.ultimoSinalForteMs = 0;
            s.derivaLayout.limpar();
        }
    }

    /** Motor novo 31/12 (decisao Marcus): coleta de telas
     *  obrigatoria e sempre ativa, local no aparelho, sem
     *  toggle/opt-in no nativo; nada sai sem o toque de
     *  feedback. A flag antiga nao desliga mais a captura -
     *  quem remove a UI e outra frente. O portao que resta
     *  e o monitoramento (escolha do motorista). */
    static boolean lerTelaLigado(Context ctx) {
        return true;
    }

    /** Portao interno do monitoramento (v23). Padrao ligado:
     *  comportamento das versoes anteriores. */
    static boolean monitoramentoLigado(Context ctx) {
        return ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getBoolean(KEY_MONITORAMENTO_LIGADO, true);
    }

    /** Opt-in da localizacao precisa do leitor. Padrao
     *  desligado; so a chave da Conta liga, depois da
     *  explicacao e da permissao precisa do Android. */
    static boolean localizacaoPrecisaLigada(Context ctx) {
        return "1".equals(ctx.getSharedPreferences(
                PREFS, Context.MODE_PRIVATE)
                .getString(KEY_LOCALIZACAO_PRECISA, "0"));
    }

    /** Define o portao do monitoramento gravando na hora
     *  (commit, nao apply): apply e assincrono e uma atualizacao
     *  ou morte do processo logo depois de religar podia perder
     *  a escolha e voltar o estado anterior (v30). Registra
     *  quem/quando para a tela mostrar. Atualizacao por cima
     *  preserva SharedPreferences: a escolha anterior fica. */
    static void definirMonitoramento(Context ctx, boolean ligado,
            String origem) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_MONITORAMENTO_LIGADO, ligado)
                .putLong(KEY_MONITORAMENTO_ALTERADO_MS,
                        System.currentTimeMillis())
                .putString(KEY_MONITORAMENTO_ORIGEM, origem)
                .commit();
        aplicarEstadoMonitoramento(ctx, ligado);
    }

    /** Dono unico do ligado/desligado (30/12/2026): toda troca
     *  — Conta ou acao da notificacao antiga — aplica o estado
     *  inteiro na hora, sem revogar a acessibilidade.
     *  Desligado: cancela persistente/anotada/sem-sinal/
     *  semáforo, esconde a bolinha, cancela o despertar de
     *  tela e os jobs do vigia. Preferencias de bolinha e
     *  semáforo ficam intactas.
     *  Religado: vigia volta, persistente volta (ou o aviso
     *  honesto de sem-sinal se o servico nao estiver
     *  vinculado) e a bolinha volta se a preferencia dela
     *  estava ligada e liberada — sem conceder nada de novo. */
    static void aplicarEstadoMonitoramento(Context ctx,
            boolean ligado) {
        try {
            if (!ligado) {
                if (instancia != null) {
                    instancia.fecharTodasCapturas(
                            "monitoramento-desligado");
                }
                NotificacoesLeitor.cancelarTodasLeitor(ctx);
                BolinhaService.esconder(ctx);
                DespertarTelaReceiver.cancelar(ctx, "Uber");
                DespertarTelaReceiver.cancelar(ctx, "99");
                LeitorWatchdogJobService.cancelarJobs(ctx);
                return;
            }
            LeitorWatchdogJobService.agendarPeriodico(ctx);
            NotificacoesLeitor.mostrarPersistente(ctx);
            if (BolinhaService.preferenciaLigada(ctx)) {
                BolinhaService.mostrar(ctx);
            }
        } catch (Throwable ignored) {
            // Aplicar o estado nunca derruba quem chamou; cada
            // superficie tambem confere o portao sozinha.
        }
    }

    /** Materializa os padroes (monitoramento + depurador ligados)
     *  nas preferencias, para o estado inicial nao depender de
     *  desligar/religar na mao. Chamado ao abrir o app. So
     *  escreve o que falta: nunca sobrescreve a escolha do
     *  motorista numa atualizacao. */
    static void sincronizarPadroes(Context ctx) {
        SharedPreferences prefs =
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        SharedPreferences.Editor editor = prefs.edit();
        boolean mudou = false;
        if (!prefs.contains(KEY_MONITORAMENTO_LIGADO)) {
            editor.putBoolean(KEY_MONITORAMENTO_LIGADO, true);
            mudou = true;
        }
        // Motor novo 31/12: coleta de telas obrigatoria -
        // materializa ligada mesmo se uma versao anterior
        // gravou desligada; nao depende de toggle/opt-in.
        if (!prefs.getBoolean(KEY_DIAG_LIGADO, false)) {
            editor.putBoolean(KEY_DIAG_LIGADO, true);
            mudou = true;
        }
        if (!prefs.getBoolean(KEY_LER_TELA_LIGADO, false)) {
            editor.putBoolean(KEY_LER_TELA_LIGADO, true);
            mudou = true;
        }
        if (mudou) editor.commit();
        // Privacidade: dump legado sem marcador seguro pode
        // conter nome/endereco/nota brutos — expurga na
        // abertura, sem esperar o motorista abrir o log.
        expurgarDepuradorLegado(ctx);
        apagarImagemFeedbackExpirada(ctx);
        registrarBaseContadoresSeTrocouVersao(ctx);
    }

    private static final String[] CHAVES_BASE_CONT = {
        KEY_CONT_EVENTOS, KEY_CONT_UBER, KEY_CONT_99,
        KEY_CONT_DUMPS, KEY_CONT_FASE_ACEITA,
        KEY_CONT_FASE_ANDAMENTO, KEY_CONT_FASE_ENCERRADA,
        KEY_CONT_FASE_OFERTA, KEY_CONT_VALOR_CARD,
        KEY_CONT_VALOR_TELA, KEY_CONT_OFERTA_VISTA,
        KEY_CONT_OFERTA_OCR, KEY_CONT_OFERTA_OCR_VALOR,
    };

    /** v70 + Motor V3: contador que atravessa atualizacao nao
     *  mistura versoes sem identificacao e nunca produz delta
     *  negativo (recongelamento no zero + clamp >= 0). */
    static void registrarBaseContadoresSeTrocouVersao(Context ctx) {
        try {
            SharedPreferences prefs = ctx.getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            int atual = MarcaVersao.codigo(ctx);
            int base = prefs.getInt(KEY_CONT_BASE_VERSAO, 0);
            if (atual <= 0 || base == atual) return;
            org.json.JSONObject json = new org.json.JSONObject();
            for (String k : CHAVES_BASE_CONT) {
                json.put(k, prefs.getLong(k, 0));
            }
            prefs.edit()
                    .putInt(KEY_CONT_BASE_VERSAO, atual)
                    .putString(KEY_CONT_BASE_JSON, json.toString())
                    .commit();
        } catch (Throwable ignored) {
        }
    }

    /** Delta dos contadores desde a troca para a versao
     *  atual, com clamp >= 0 e escopo de motor V3. */
    static String contadoresDeltaVersao(Context ctx) {
        try {
            SharedPreferences prefs = ctx.getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            int base = prefs.getInt(KEY_CONT_BASE_VERSAO, 0);
            String bruto = prefs.getString(KEY_CONT_BASE_JSON, "");
            if (base <= 0 || bruto == null || bruto.isEmpty()) {
                return "";
            }
            org.json.JSONObject json =
                    new org.json.JSONObject(bruto);
            java.util.Map<String, String> rotulos =
                    new java.util.LinkedHashMap<>();
            rotulos.put(KEY_CONT_EVENTOS, "eventos");
            rotulos.put(KEY_CONT_FASE_OFERTA, "ofertas");
            rotulos.put(KEY_CONT_FASE_ACEITA, "aceites");
            rotulos.put(KEY_CONT_FASE_ENCERRADA, "encerradas");
            rotulos.put(KEY_CONT_VALOR_CARD, "valor do card");
            rotulos.put(KEY_CONT_VALOR_TELA, "valor da tela");
            rotulos.put(KEY_CONT_OFERTA_VISTA, "cards vistos");
            rotulos.put(KEY_CONT_OFERTA_OCR_VALOR, "OCR com valor");
            java.util.Map<String, Long> atuais =
                    new java.util.LinkedHashMap<>();
            java.util.Map<String, Long> bases =
                    new java.util.LinkedHashMap<>();
            for (String k : rotulos.keySet()) {
                atuais.put(k, prefs.getLong(k, 0));
                bases.put(k, json.optLong(k, 0));
            }
            if (ContadoresVersaoV3.houveInversaoDeBase(
                    atuais, bases)) {
                org.json.JSONObject recongelado =
                        new org.json.JSONObject();
                for (String k : CHAVES_BASE_CONT) {
                    recongelado.put(k, prefs.getLong(k, 0));
                }
                prefs.edit().putString(KEY_CONT_BASE_JSON,
                        recongelado.toString()).apply();
            }
            return ContadoresVersaoV3.formatarDelta(base,
                    RegrasV3.MOTOR, rotulos, atuais, bases);
        } catch (Throwable t) {
            return "";
        }
    }
    static final String ARQUIVO_LOG_DEPURADOR = "depurador_tela.log";
    // Integridade v90: depurador persiste SOMENTE allowlist
    // tecnica (ver textoTecnicoDepurador). Bloco sem este
    // marcador e legado e e expurgado — inclusive v1, cuja
    // allowlist deixava numero isolado/telefone/fragmento de
    // endereco passar (reauditoria GPT 30/12).
    static final String MARCADOR_DEPURADOR_SEGURO =
            "privacidade=allowlist-tecnica-v2";
    // Imagem de feedback: vinculada a captureId e cifrada em
    // repouso (AES-GCM, chave no AndroidKeyStore). O cycleId
    // REAL nasce no Dart (ciclo/retrato) e so chega aqui por
    // vincularCycleIdImagem; captureId NUNCA e disfarcado de
    // cycleId. Sem o vinculo, a imagem persiste com
    // cycleIdPendente=true declarado no pacote de feedback.
    // JPEG bruto NUNCA persiste: sem chave, nao guarda.
    // Expira em 30 min; apagada apos montar o pacote.
    // Nunca nuvem/banco sem o toque do motorista.
    // Motor V3 (auditoria do Piloto + feedback 17): cofre de
    // fotos fechado em 4 slots (oferta_uber, oferta_99,
    // encerrada_suspeita, descarte_missao), <=720 px, JPEG
    // q=55, <=60 KB/foto, <=240 KB total, AES-GCM via KeyStore.
    // Sem janela de 30 min que apaga a prova antes do envio;
    // apagado na rotina de 10 s apos feedback confirmado.
    static final String ARQUIVO_IMAGEM_FEEDBACK =
            "feedback/ultima_imagem_ocr.jpg.enc";
    private static final String ARQUIVO_IMAGEM_LEGADO =
            "feedback/ultima_imagem_ocr.jpg";
    static final long VALIDADE_IMAGEM_FEEDBACK_MS =
            Long.MAX_VALUE;
    private static final String ALIAS_CHAVE_IMAGEM =
            "controle_imagem_feedback_v1";

    static java.io.File arquivoImagemFeedback(Context ctx) {
        // captureId/cycleId sao metadata globais da ultima foto
        // persistida. Preferir o slot registrado nessa mesma
        // metadata evita anexar uma foto antiga de outro captureId.
        android.content.SharedPreferences prefs =
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String descricao = prefs.getString(KEY_IMAGEM_TIPO_OFERTA, "");
        String slotAtual = PoliticaCofreFotosV3.slotDaDescricao(descricao);
        if (!slotAtual.isEmpty()) {
            // Slot identificado e arquivo ausente: devolve o
            // caminho ausente (leitura null). NUNCA parear
            // foto de outro slot/captureId com este metadado.
            return arquivoSlotFoto(ctx, slotAtual);
        }
        // Compatibilidade so com instalacoes cujo metadata
        // ainda nao identifica slot (legado sem slot).
        for (String slot : PoliticaCofreFotosV3.PRIORIDADE_PACOTE) {
            java.io.File f = arquivoSlotFoto(ctx, slot);
            if (f.exists()) return f;
        }
        return new java.io.File(ctx.getFilesDir(),
                ARQUIVO_IMAGEM_FEEDBACK);
    }

    static java.io.File arquivoSlotFoto(Context ctx, String slot) {
        String safe = PoliticaCofreFotosV3.slotValido(slot)
                ? slot : PoliticaCofreFotosV3.SLOT_OFERTA_UBER;
        return new java.io.File(ctx.getFilesDir(),
                "feedback/slot_" + safe + ".jpg.enc");
    }

    static String resumoSlotsCofreFotos(Context ctx) {
        StringBuilder b = new StringBuilder();
        long total = 0;
        int qtd = 0;
        for (String slot : PoliticaCofreFotosV3.SLOTS) {
            java.io.File f = arquivoSlotFoto(ctx, slot);
            if (f.exists()) {
                qtd++;
                total += f.length();
                if (b.length() > 0) b.append(", ");
                b.append(slot).append('(').append(f.length())
                        .append("B)");
            }
        }
        if (qtd == 0) return "cofre V3 vazio (0/4 slots)";
        return "cofre V3 " + qtd + "/"
                + PoliticaCofreFotosV3.MAX_FOTOS
                + " slots, " + total + "/"
                + PoliticaCofreFotosV3.MAX_BYTES_TOTAL
                + "B: " + b;
    }

    static void apagarImagemFeedback(Context ctx) {
        try {
            for (String slot : PoliticaCofreFotosV3.SLOTS) {
                java.nio.file.Files.deleteIfExists(
                        arquivoSlotFoto(ctx, slot).toPath());
            }
            java.nio.file.Files.deleteIfExists(new java.io.File(
                    ctx.getFilesDir(), ARQUIVO_IMAGEM_FEEDBACK)
                    .toPath());
            java.nio.file.Files.deleteIfExists(new java.io.File(
                    ctx.getFilesDir(), ARQUIVO_IMAGEM_LEGADO)
                    .toPath());
            SharedPreferences.Editor ed = ctx
                    .getSharedPreferences(PREFS,
                            Context.MODE_PRIVATE).edit()
                    .remove(KEY_IMAGEM_VERSAO)
                    .remove(KEY_IMAGEM_MS)
                    .remove(KEY_IMAGEM_CAPTURE_ID)
                    .remove(KEY_IMAGEM_CYCLE_ID)
                    .remove(KEY_IMAGEM_CYCLE_PENDENTE)
                    .remove(KEY_IMAGEM_PACOTE)
                    .remove(KEY_IMAGEM_TIPO_OFERTA);
            for (String slot : PoliticaCofreFotosV3.SLOTS) {
                ed.remove(PoliticaCofreFotosV3.chaveMetadado(
                        KEY_IMAGEM_VERSAO, slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(KEY_IMAGEM_MS,
                                        slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(
                                        KEY_IMAGEM_CAPTURE_ID,
                                        slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(
                                        KEY_IMAGEM_CYCLE_ID,
                                        slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(
                                        KEY_IMAGEM_CYCLE_PENDENTE,
                                        slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(KEY_IMAGEM_PACOTE,
                                        slot))
                        .remove(PoliticaCofreFotosV3
                                .chaveMetadado(
                                        KEY_IMAGEM_TIPO_OFERTA,
                                        slot));
            }
            ed.apply();
        } catch (Throwable ignored) {
        }
    }

    static void apagarImagemFeedbackExpirada(Context ctx) {
        try {
            // Legado JPEG bruto sem cifra: apaga sempre.
            java.io.File legado = new java.io.File(
                    ctx.getFilesDir(), ARQUIVO_IMAGEM_LEGADO);
            if (legado.exists()) {
                java.nio.file.Files.deleteIfExists(
                        legado.toPath());
            }
            // Motor V3: cofre de 4 slots nao expira por 30 min;
            // limpeza ocorre na rotina de 10 s pos-envio.
        } catch (Throwable ignored) {
        }
    }

    private static javax.crypto.SecretKey chaveImagemFeedback(
            boolean criar) throws Exception {
        java.security.KeyStore ks =
                java.security.KeyStore.getInstance(
                        "AndroidKeyStore");
        ks.load(null);
        java.security.Key chave = ks.getKey(
                ALIAS_CHAVE_IMAGEM, null);
        if (chave instanceof javax.crypto.SecretKey) {
            return (javax.crypto.SecretKey) chave;
        }
        if (!criar) return null;
        javax.crypto.KeyGenerator gerador =
                javax.crypto.KeyGenerator.getInstance(
                        KeyProperties.KEY_ALGORITHM_AES,
                        "AndroidKeyStore");
        gerador.init(new KeyGenParameterSpec.Builder(
                ALIAS_CHAVE_IMAGEM,
                KeyProperties.PURPOSE_ENCRYPT
                        | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(
                        KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build());
        return gerador.generateKey();
    }

    /** Decifra em memoria; null se ausente/expirada/corrompida
     *  (corrompida e apagada, nunca entregue parcial). */
    static byte[] lerImagemFeedbackBytes(Context ctx) {
        return lerImagemBytesDeArquivo(ctx,
                arquivoImagemFeedback(ctx));
    }

    /** Foto de UM slot do cofre, decifrada em memoria. */
    static byte[] lerImagemSlotBytes(Context ctx, String slot) {
        if (!PoliticaCofreFotosV3.slotValido(slot)) return null;
        return lerImagemBytesDeArquivo(ctx,
                arquivoSlotFoto(ctx, slot));
    }

    /** Metadado do slot: [versao, ms, captureId, cycleId,
     *  cyclePendente, pacote, tipo]. Cycle so o real. */
    static String[] metadadoImagemSlot(Context ctx, String slot) {
        SharedPreferences prefs = ctx.getSharedPreferences(
                PREFS, Context.MODE_PRIVATE);
        String captureId = prefs.getString(
                PoliticaCofreFotosV3.chaveMetadado(
                        KEY_IMAGEM_CAPTURE_ID, slot), "");
        String cycleId = prefs.getString(
                PoliticaCofreFotosV3.chaveMetadado(
                        KEY_IMAGEM_CYCLE_ID, slot), "");
        if (!LeitorDecisoes.cycleIdReal(cycleId, captureId)) {
            cycleId = "";
        }
        return new String[]{
                prefs.getString(PoliticaCofreFotosV3
                        .chaveMetadado(KEY_IMAGEM_VERSAO, slot),
                        ""),
                String.valueOf(prefs.getLong(
                        PoliticaCofreFotosV3.chaveMetadado(
                                KEY_IMAGEM_MS, slot), 0)),
                captureId,
                cycleId,
                String.valueOf(cycleId.isEmpty()),
                prefs.getString(PoliticaCofreFotosV3
                        .chaveMetadado(KEY_IMAGEM_PACOTE, slot),
                        ""),
                prefs.getString(PoliticaCofreFotosV3
                        .chaveMetadado(KEY_IMAGEM_TIPO_OFERTA,
                                slot), "")
        };
    }

    private static byte[] lerImagemBytesDeArquivo(Context ctx,
            java.io.File f) {
        try {
            apagarImagemFeedbackExpirada(ctx);
            if (!f.exists() || f.length() <= 12) return null;
            byte[] bruto = java.nio.file.Files
                    .readAllBytes(f.toPath());
            byte[] iv = java.util.Arrays.copyOfRange(
                    bruto, 0, 12);
            javax.crypto.Cipher cifra =
                    javax.crypto.Cipher.getInstance(
                            "AES/GCM/NoPadding");
            cifra.init(javax.crypto.Cipher.DECRYPT_MODE,
                    chaveImagemFeedback(false),
                    new javax.crypto.spec.GCMParameterSpec(
                            128, iv));
            return cifra.doFinal(bruto, 12, bruto.length - 12);
        } catch (Throwable e) {
            // Corrompida apaga so este arquivo; os outros
            // slots do cofre continuam prova valida.
            try {
                java.nio.file.Files.deleteIfExists(f.toPath());
            } catch (Throwable ignored) {
            }
            return null;
        }
    }

    private void guardarImagemFeedback(Bitmap bitmap,
            String captureId, String pacote, String tipoOferta) {
        guardarImagemFeedback(bitmap, captureId, pacote,
                tipoOferta, "oferta");
    }

    private void guardarImagemFeedback(Bitmap bitmap,
            String captureId, String pacote, String tipoOferta,
            String categoriaCaptura) {
        // Sem vinculo nao persiste: imagem orfa nao prova ciclo.
        if (captureId == null || captureId.isEmpty()
                || bitmap == null || bitmap.isRecycled()) {
            return;
        }
        String slot = PoliticaCofreFotosV3.escolherSlot(
                pacote, categoriaCaptura);
        Bitmap reduzida = bitmap;
        try {
            int[] dim = PoliticaCofreFotosV3.calcularDimensoes(
                    bitmap.getWidth(), bitmap.getHeight());
            if (dim[0] != bitmap.getWidth()
                    || dim[1] != bitmap.getHeight()) {
                reduzida = Bitmap.createScaledBitmap(
                        bitmap, dim[0], dim[1], true);
            }
            byte[] jpegBytes = null;
            int[] qualidades = {
                    PoliticaCofreFotosV3.JPEG_QUALIDADE, 45, 35, 25
            };
            for (int q : qualidades) {
                java.io.ByteArrayOutputStream jpeg =
                        new java.io.ByteArrayOutputStream();
                if (!reduzida.compress(
                        Bitmap.CompressFormat.JPEG, q, jpeg)) {
                    return;
                }
                jpegBytes = jpeg.toByteArray();
                if (jpegBytes.length
                        <= PoliticaCofreFotosV3.MAX_BYTES_FOTO) {
                    break;
                }
            }
            if (jpegBytes == null || jpegBytes.length == 0
                    || jpegBytes.length
                            > PoliticaCofreFotosV3.MAX_BYTES_FOTO) {
                // Ultimo recurso: reduz para 540 px e q=35.
                int w = Math.min(540, reduzida.getWidth());
                int h = Math.max(1, Math.round(
                        reduzida.getHeight() * (w
                                / (float) Math.max(1,
                                        reduzida.getWidth()))));
                Bitmap menor = Bitmap.createScaledBitmap(
                        reduzida, w, h, true);
                try {
                    java.io.ByteArrayOutputStream jpeg =
                            new java.io.ByteArrayOutputStream();
                    if (!menor.compress(
                            Bitmap.CompressFormat.JPEG, 35, jpeg)) {
                        return;
                    }
                    jpegBytes = jpeg.toByteArray();
                } finally {
                    if (menor != reduzida && menor != bitmap
                            && !menor.isRecycled()) {
                        menor.recycle();
                    }
                }
            }
            if (jpegBytes == null
                    || jpegBytes.length
                            > PoliticaCofreFotosV3.MAX_BYTES_FOTO) {
                return;
            }
            javax.crypto.Cipher cifra =
                    javax.crypto.Cipher.getInstance(
                            "AES/GCM/NoPadding");
            cifra.init(javax.crypto.Cipher.ENCRYPT_MODE,
                    chaveImagemFeedback(true));
            byte[] iv = cifra.getIV();
            byte[] cifrado = cifra.doFinal(jpegBytes);
            java.io.File destino = arquivoSlotFoto(this, slot);
            int totalOutros = 0;
            for (String outro : PoliticaCofreFotosV3.SLOTS) {
                if (outro.equals(slot)) continue;
                java.io.File fo = arquivoSlotFoto(this, outro);
                if (fo.exists()) totalOutros += fo.length();
            }
            if (!PoliticaCofreFotosV3.tamanhoPermitido(
                    jpegBytes.length,
                    totalOutros + iv.length + cifrado.length)) {
                return;
            }
            java.io.File dir = destino.getParentFile();
            if (dir != null && !dir.exists()) dir.mkdirs();
            java.io.File tmp = new java.io.File(dir,
                    "slot_" + slot + ".tmp.enc");
            try (java.io.FileOutputStream saida =
                    new java.io.FileOutputStream(tmp)) {
                saida.write(iv);
                saida.write(cifrado);
            }
            java.nio.file.Files.move(tmp.toPath(),
                    destino.toPath(),
                    java.nio.file.StandardCopyOption
                            .REPLACE_EXISTING);
            destino.setLastModified(System.currentTimeMillis());
            long agoraFoto = System.currentTimeMillis();
            String tipoFoto = (tipoOferta == null
                    ? "" : tipoOferta) + " [slot=" + slot + "]";
            // Global = ultima foto (compat); slot = verdade
            // desta foto (Imediato 6).
            getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putString(KEY_IMAGEM_VERSAO,
                            MarcaVersao.etiqueta(this))
                    .putLong(KEY_IMAGEM_MS, agoraFoto)
                    .putString(KEY_IMAGEM_CAPTURE_ID, captureId)
                    .remove(KEY_IMAGEM_CYCLE_ID)
                    .putBoolean(KEY_IMAGEM_CYCLE_PENDENTE, true)
                    .putString(KEY_IMAGEM_PACOTE,
                            appCurto(pacote))
                    .putString(KEY_IMAGEM_TIPO_OFERTA, tipoFoto)
                    .putString(PoliticaCofreFotosV3
                                    .chaveMetadado(
                                            KEY_IMAGEM_VERSAO,
                                            slot),
                            MarcaVersao.etiqueta(this))
                    .putLong(PoliticaCofreFotosV3.chaveMetadado(
                            KEY_IMAGEM_MS, slot), agoraFoto)
                    .putString(PoliticaCofreFotosV3
                                    .chaveMetadado(
                                            KEY_IMAGEM_CAPTURE_ID,
                                            slot),
                            captureId)
                    .remove(PoliticaCofreFotosV3.chaveMetadado(
                            KEY_IMAGEM_CYCLE_ID, slot))
                    .putBoolean(PoliticaCofreFotosV3
                                    .chaveMetadado(
                                            KEY_IMAGEM_CYCLE_PENDENTE,
                                            slot),
                            true)
                    .putString(PoliticaCofreFotosV3
                                    .chaveMetadado(
                                            KEY_IMAGEM_PACOTE,
                                            slot),
                            appCurto(pacote))
                    .putString(PoliticaCofreFotosV3
                                    .chaveMetadado(
                                            KEY_IMAGEM_TIPO_OFERTA,
                                            slot),
                            tipoFoto)
                    .apply();
        } catch (Throwable e) {
            registrarErro(e);
            TaxonomiaFalha.registrar(this, "ENT", pacote, true,
                    "imagem-feedback-sem-protecao", captureId);
        } finally {
            if (reduzida != bitmap && !reduzida.isRecycled()) {
                reduzida.recycle();
            }
        }
    }

    /** Imediato 7: encerrada suspeita fotografa para o
     *  slot encerrada_suspeita (prova de feedback, cifrada,
     *  sem OCR e sem valor enfileirado). Throttle 60 s por
     *  pacote. Sem identidade de ciclo, a foto nasce com id
     *  de prova declarado (prova-encerrada-*), nunca com
     *  captureId de card/ciclo inventado (parcial 2). */
    private void capturarFotoEncerradaSuspeita(String pacote,
            String captureId, long quando) {
        try {
            if (!monitoramentoLigado(this)) {
                return;
            }
            synchronized (travaCapturas) {
                long ultima = ultimaFotoEncerradaSuspeitaMs
                        .getOrDefault(pacote, 0L);
                if (quando - ultima < 60000) return;
                ultimaFotoEncerradaSuspeitaMs.put(pacote,
                        quando);
            }
            final String idFoto = PoliticaCofreFotosV3
                    .idProvaEncerradaSuspeita(captureId,
                            novoCaptureId());
            if (PoliticaCofreFotosV3
                    .ehIdProvaDeclarado(idFoto)) {
                registrarLogMascarado(
                        "foto encerrada-suspeita sem identidade ("
                        + appCurto(pacote)
                        + "): id prova declarado");
            }
            takeScreenshot(Display.DEFAULT_DISPLAY, executorOcr,
                    new TakeScreenshotCallback() {
                @Override
                public void onSuccess(ScreenshotResult resultado) {
                    Bitmap bitmap = null;
                    HardwareBuffer buffer =
                            resultado.getHardwareBuffer();
                    try {
                        Bitmap hardware = Bitmap
                                .wrapHardwareBuffer(buffer,
                                        resultado.getColorSpace());
                        if (hardware != null) {
                            bitmap = hardware.copy(
                                    Bitmap.Config.ARGB_8888,
                                    false);
                            hardware.recycle();
                        }
                    } catch (Throwable e) {
                        registrarErro(e);
                    } finally {
                        if (buffer != null) buffer.close();
                    }
                    if (bitmap == null) return;
                    try {
                        // Revalida a fase no callback (parcial
                        // 2): tela que virou oferta/aceite/
                        // outro app entre disparo e foto nao
                        // vira prova de encerrada.
                        String faseAgora = faseAtualPacote(
                                pacote);
                        if (monitoramentoLigado(
                                CorridaAccessibilityService
                                        .this)
                                && "encerrada".equals(
                                        faseAgora)) {
                            guardarImagemFeedback(bitmap,
                                    idFoto, pacote,
                                    "encerrada", "encerrada");
                        } else {
                            registrarLogMascarado(
                                    "foto encerrada-suspeita "
                                    + "descartada ("
                                    + appCurto(pacote)
                                    + "): fase no callback="
                                    + faseAgora);
                        }
                    } finally {
                        if (!bitmap.isRecycled()) {
                            bitmap.recycle();
                        }
                    }
                }

                @Override
                public void onFailure(int codigoErro) {
                    registrarLogMascarado(
                            "foto encerrada-suspeita falhou ("
                                    + appCurto(pacote)
                                    + ") codigo " + codigoErro);
                }
            });
        } catch (Throwable e) {
            registrarErro(e);
        }
    }

    /** cycleId real da imagem: presente, nao vazio e diferente
     *  do captureId. Legado com cycleId == captureId (disfarce
     *  da v90) e tratado como pendente, nunca como ciclo. */
    static String cycleIdImagemReal(SharedPreferences prefs) {
        String captureId = prefs.getString(
                KEY_IMAGEM_CAPTURE_ID, "");
        String cycleId = prefs.getString(KEY_IMAGEM_CYCLE_ID, "");
        return LeitorDecisoes.cycleIdReal(cycleId, captureId)
                ? cycleId : "";
    }

    /** Dart propaga o cycleId REAL do ciclo/retrato que nasceu
     *  do captureId desta imagem. So vincula com captureId
     *  identico ao da imagem guardada e cycleId real (diferente
     *  do captureId); qualquer divergencia nao vincula nada —
     *  imagem de outro ciclo nao herda identidade. */
    static boolean vincularCycleIdImagem(Context ctx,
            String captureId, String cycleId) {
        try {
            if (!LeitorDecisoes.cycleIdReal(cycleId, captureId)) {
                return false;
            }
            apagarImagemFeedbackExpirada(ctx);
            SharedPreferences prefs = ctx.getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            // Vincula no slot dono do captureId (Imediato 6);
            // global so acompanha se for a mesma foto.
            String slotDono = null;
            for (String slot : PoliticaCofreFotosV3.SLOTS) {
                if (captureId.equals(prefs.getString(
                        PoliticaCofreFotosV3.chaveMetadado(
                                KEY_IMAGEM_CAPTURE_ID, slot),
                        ""))
                        && arquivoSlotFoto(ctx, slot).exists()) {
                    slotDono = slot;
                    break;
                }
            }
            String guardado = prefs.getString(
                    KEY_IMAGEM_CAPTURE_ID, "");
            if (slotDono == null
                    && (!captureId.equals(guardado)
                            || !arquivoImagemFeedback(ctx)
                                    .exists())) {
                return false;
            }
            if (slotDono != null) {
                String atualSlot = prefs.getString(
                        PoliticaCofreFotosV3.chaveMetadado(
                                KEY_IMAGEM_CYCLE_ID, slotDono),
                        "");
                if (LeitorDecisoes.cycleIdReal(atualSlot,
                        captureId)
                        && !atualSlot.equals(cycleId)) {
                    return false;
                }
            }
            SharedPreferences.Editor ed = prefs.edit();
            if (slotDono != null) {
                ed.putString(PoliticaCofreFotosV3.chaveMetadado(
                        KEY_IMAGEM_CYCLE_ID, slotDono), cycleId)
                        .putBoolean(PoliticaCofreFotosV3
                                        .chaveMetadado(
                                                KEY_IMAGEM_CYCLE_PENDENTE,
                                                slotDono),
                                false);
            }
            if (captureId.equals(guardado)) {
                String atual = cycleIdImagemReal(prefs);
                if (!atual.isEmpty() && !atual.equals(cycleId)) {
                    return false;
                }
                ed.putString(KEY_IMAGEM_CYCLE_ID, cycleId)
                        .putBoolean(KEY_IMAGEM_CYCLE_PENDENTE,
                                false);
            }
            ed.apply();
            return true;
        } catch (Throwable ignored) {
            return false;
        }
    }

    static final String KEY_DIAG_COBERTURA = "leitura_diag_cobertura";
    // v70 marca d'agua de versao: base dos contadores na
    // troca de versao (delta por versao) e versao de origem
    // da imagem de feedback.
    static final String KEY_CONT_BASE_VERSAO =
            "leitura_cont_base_versao";
    static final String KEY_CONT_BASE_JSON =
            "leitura_cont_base_json";
    static final String KEY_IMAGEM_VERSAO =
            "leitura_imagem_feedback_versao";
    static final String KEY_IMAGEM_MS =
            "leitura_imagem_feedback_ms";
    static final String KEY_IMAGEM_CAPTURE_ID =
            "leitura_imagem_feedback_capture_id";
    static final String KEY_IMAGEM_CYCLE_ID =
            "leitura_imagem_feedback_cycle_id";
    static final String KEY_IMAGEM_CYCLE_PENDENTE =
            "leitura_imagem_feedback_cycle_pendente";
    static final String KEY_IMAGEM_PACOTE =
            "leitura_imagem_feedback_pacote";
    static final String KEY_IMAGEM_TIPO_OFERTA =
            "leitura_imagem_feedback_tipo_oferta";
    // Marcador tecnico do candidato OCR conferir (sem
    // discriminador): atravessa a mascara de saida como
    // proveniencia, sem dado pessoal. Contrato com o Dart:
    // candidato fora do bruto ate prova de aceite/casamento.
    static final String MARCADOR_OCR_CONFERIR =
            "OCR sem discriminador - conferir";
    static final String KEY_CAPTURAS_RESUMO =
            "leitura_capturas_resumo_v1";
    private long contDiagRepetidas = 0;
    // v71 capacidade triplicada (Marcus 22:05): depurador
    // 300 -> 900 snapshots, retencao 48h -> 144h,
    // 6 MiB -> 18 MiB. Custo maximo em disco: ~18 MiB de
    // dump local temporario + 36 mil caracteres de log.
    static final int DIAG_MAX_SNAPSHOTS = 900;
    static final long DIAG_RETENCAO_MS = 144L * 60 * 60 * 1000;
    static final int DIAG_MAX_BYTES = 18 * 1024 * 1024;

    private static final Set<String> PACOTES = new HashSet<>();
    static {
        PACOTES.add("com.ubercab.driver");
        // v25: pacote REAL do 99 Motorista e Entregador.
        PACOTES.add("com.app99.driver");
        PACOTES.add("com.taxis99.driver");
        PACOTES.add("com.didiglobal.driver");
    }

    private static final Pattern RE_RUA = Pattern.compile(
            "(?i)(\\b(rua|avenida|av\\.|rodovia|estrada|alameda|travessa)\\b"
            + "|^(r\\.|rod\\.|av\\.)\\s"
            + "|^(sa[ií]da|embarque|destino|coleta|entrega)\\s*:\\s*\\S)");
    // Numero de endereco apos virgula: com espaco (", 191")
    // ou 3+ digitos colados (",191"). Decimal monetario
    // (",50" de R$ 18,50) NAO e numero de casa — o padrao
    // antigo omitia valor do depurador como endereco.
    private static final Pattern RE_NUMERO_ENDERECO =
            Pattern.compile(",\\s+\\d{1,6}\\b|,\\d{3,6}\\b");
    private static final Pattern RE_NOME = Pattern.compile(
            "^[A-ZÀ-Ú][a-zà-ú]+( [A-ZÀ-Ú][a-zà-ú]+){1,2}$");
    // v19: vocabulario ampliado — telas reais da Uber/99 variam
    // ("Ganhos da viagem", "Cheguei ao local", "Finalizar", tarifa,
    // preco, total...). Linha sem palavra de interesse era descartada
    // aqui e o parser Dart nunca via a tela.
    private static final Pattern RE_INTERESSE = Pattern.compile(
            "(?i)(r\\$|\\br[§s5]\\s*\\d|\\bkm\\b|\\bmin\\b|parada|aceitar|recusar|"
            + "a caminho|embarque|destino|passageiro|corrida|viagem|"
            + "conclu[ií]da|finaliz|encerrar|iniciar|cheguei|chegando|"
            + "ganho|recebid|coleta|entrega|solicita|tarifa|pre[çc]o|"
            + "total|aguardando|confirmar|resumo|avalie|obrigado|"
            + "solicita[çc][õo]es pausadas|interromper|comfort|uberx|"
            + "99pop|99plus|[úu]ltima viagem|atualizando ganhos|"
            + "como foi a viagem|destino de|"
            // v27: sinais reais do log 23/12 a noite.
            + "corrida aceita|viagem aceita|km/h|grava|encontro com|"
            // v40 pesquisa motoristas: card Radar/lista, fases
            // 99 exatas e tela de detalhes final.
            + "selecionar|escolher|radar de viagens|"
            + "embarcando passageiro|chegue antes de|"
            + "detalhes da corrida|seus ganhos|duracao|distancia|"
            + "op[çc][õo]es de corridas|definir meu destino|"
            + "prefer[êe]ncias de solicita[çc][õo]es|status da solicita[çc][ãa]o|"
            + "pico de ganhos|pre[çc]o din[âa]mico|conclua|ganhe|"
            // v61 agendada: reserva/agendamento/fique online.
            + "reserva|agendada|agendamento|fique online|cancelad|"
            // v62: nota/selos so pra casar candidato x aceite
            // na fila transitoria; fora do log/registro.
            + "verificado|★)");

    // Fases (espelho simplificado do parser Dart, so para o aviso
    // visual imediato; o registro final e sempre do parser Dart).
    // Fonte unica RegrasV3 (paridade Java/Dart/JSON).
    private static final String[] FASE_ENCERRADA =
            RegrasV3.FRASES_ENCERRADA;
    // v20: so frases fortes. "finalizar"/"encerrar"/"iniciar" como
    // substring e "embarque"/"coleta" soltos disparavam fase em
    // menu/notificacao sem corrida; botao exato e tratado a parte.
    private static final String[] FASE_ANDAMENTO = {
            "a caminho do destino", "encerrar corrida",
            "finalizar corrida", "finalizar viagem",
            "encerrar viagem", "confirmar chegada",
            "chegando ao destino", "destino final",
            "passageiro a bordo", "viagem em andamento",
            "corrida em andamento", "em corrida"};
    private static final String[] FASE_ACEITA = {
            // v27: texto real da 99 ao aceitar.
            "corrida aceita", "viagem aceita",
            "a caminho do passageiro", "ir ate o passageiro",
            "buscar o passageiro", "buscar passageiro",
            "iniciar corrida", "iniciar viagem",
            "aguardando passageiro",
            "passageiro aguardando", "confirmar embarque",
            "aguardando usuario", "aguardando o passageiro",
            "a caminho do local de embarque", "chegou ao local",
            "embarcando passageiro", "chegue antes de",
            // v61: "Encontro com [nome]" (Uber, nome mascarado
            // na coleta) e embarque/aceita.
            "encontro com [nome]",
            // v61: aceite de agendada grava agendamento
            // (parser Dart), nao corrida feita. Cancelamento
            // de agendada NAO e aceite (Imediato 5): mora em
            // FASE_CANCELADA.
            "reserva aceita", "agendamento confirmado",
            "reserva confirmada",
            "solicitacoes pausadas",
            "interromper novas solicitacoes"};
    // Imediato 5: cancelada e fase propria de desfecho.
    // Espelho de RegrasV3.FRASES_CANCELADA (paridade).
    private static final String[] FASE_CANCELADA =
            RegrasV3.FRASES_CANCELADA;
    // Telas que nunca sao corrida (cortina de notificacoes,
    // tendencias, compartilhamento): nem fila, so log.
    private static final String[] TELA_IGNORADA = {
            "leitor de corridas ativo",
            "monitoramento desligado",
            "esperando a proxima corrida", "corrida anotada",
            "tendencias de ganhos",
            "status da viagem compartilhado", "compartilhado com",
            "compartilhar status", "compartilhar viagem",
            // v27: espera/online da 99 e demanda da Uber.
            // v42: "opcoes de corridas" saiu daqui (lista 99).
            // Motor V3 (id 13): "pico de ganhos" e "preco dinamico"
            // sairam daqui — card dinamico Uber/99 com botao nunca
            // morre sem OCR; filtro sem botao mora em RegrasV3.
            "definir meu destino"};

    // v59 (rua 26/12): OCR le o "R$" grande do card como RS, R5
    // ou R§, e o decimal com ponto. O Dart ja normalizava, mas
    // o filtro nativo descartava a linha ANTES — valor nunca
    // chegava. Padrao degradado vale nos dois lados agora.
    private static final Pattern RE_VALOR = Pattern.compile(
            "(?i)(?<![a-z])r\\s*(?:\\$|§|s|5)\\s*"
            + "(\\d{1,3}(?:\\.\\d{3})+,\\d{2}|\\d+,\\d{2}"
            + "|\\d+\\.\\d{2}|\\d+)");
    private static final Pattern RE_DECIMAL_SOLTO = Pattern.compile(
            "^\\+?(\\d{1,3})[.,](\\d{2})$");
    private static final Pattern RE_SIMBOLO_SOLTO = Pattern.compile(
            "(?i)^r\\s*(?:\\$|§|s|5)?$");
    private static final Pattern RE_KM =
            Pattern.compile("(?i)([\\d]+(?:[.,]\\d+)?)\\s*km\\b(?!\\s*/\\s*h\\b)");

    // v24: dump/fila fora da thread principal.
    private final java.util.concurrent.ExecutorService executor =
            java.util.concurrent.Executors.newSingleThreadExecutor();
    // Motor novo 31/12 (A6): foto/OCR em executor proprio -
    // fila/dump nao atrasam a foto a ponto de ela sair na
    // tela do aceite, nem o OCR segura a fila do ciclo.
    private final java.util.concurrent.ExecutorService
            executorOcr = java.util.concurrent.Executors
                    .newSingleThreadExecutor();
    private long ultimaPersistenteMs = 0;
    private long contEventos = -1;
    private long contUber = 0;
    private long cont99 = 0;
    private long contOutros = 0;
    private long contDumps = 0;
    private long contJanelasApp = 0;
    private long contJanelasOverlay = 0;
    private long contFaseAceita = 0;
    private long contFaseAndamento = 0;
    private long contFaseEncerrada = 0;
    private long contFaseEspera = 0;
    private long contFaseFraca = 0;
    private long contFaseSem = 0;
    private long contFaseOferta = 0;
    private long contOfertaVista = 0;
    private long contOfertaArvore = 0;
    private long contOfertaOcr = 0;
    private long contOfertaOcrValor = 0;
    private long contOfertaSemCaptura = 0;
    private long contOfertaExclusiva = 0;
    private long contOfertaRadar = 0;
    private long contOfertaLista = 0;
    private long contOfertaAgendada = 0;
    private String ultimoSinalForte = "";
    private long ultimoSinalForteMs = 0;
    private long ultimoFlushContadoresMs = 0;
    private String ultimoDescarteChave = "";
    private long ultimoDescarteMs = 0;

    // v26 throttle: ultima coleta por pacote + teto por segundo
    // + executor sem fila infinita (ocupado = descarta o evento,
    // a proxima mudanca de tela recoletada).
    private final java.util.Map<String, Long> ultimaColetaPacote =
            new java.util.HashMap<>();
    private final java.util.Map<String, String> ultimaChaveJanela =
            new java.util.HashMap<>();
    // v82 (feedback id2: teto-coletas 34 no Uber): teto POR
    // PACOTE — inundacao da 99 nao consome o teto da Uber
    // (nem o contrario). 3/s por pacote continua teto serio.
    private final java.util.Map<String, Long> janelaTetoInicioMs =
            new java.util.HashMap<>();
    private final java.util.Map<String, Integer> coletasNaJanela =
            new java.util.HashMap<>();
    // Motor V3: controle anti-throttle por pacote (Uber/99)
    // e detector de deriva de layout (5 falhas seguidas).
    private final java.util.Map<String, Integer> retriesThrottlePorPacote =
            new java.util.HashMap<>();
    private final DetectorDerivaLayoutV3 derivaLayout =
            new DetectorDerivaLayoutV3();

    static String resumoDerivaLayout() {
        CorridaAccessibilityService s = instancia;
        return s == null ? "" : s.derivaLayout.resumoFlags();
    }
    private final java.util.concurrent.atomic.AtomicBoolean
            executorOcupado =
            new java.util.concurrent.atomic.AtomicBoolean(false);
    private String ultimoHash = "";
    private long ultimoEventoMs = 0;
    // v61 (rua 26/12 08:23): a fila "so a mais recente"
    // sobrescrevia tarefa forte ainda nao executada quando o
    // executor estava ocupado (dump/OCR) — encerrada-forte
    // podia sumir antes de enfileirar. Forte entra em fila
    // FIFO e nunca e sobrescrita; so fraca/sem-fase coalesce
    // (a mais recente vence, teto de 1 pendente).
    private static class TarefaProcessamento {
        final Runnable tarefa;
        final boolean forte;
        final boolean oferta;
        final long sequencia;
        TarefaProcessamento(Runnable tarefa, boolean forte,
                            boolean oferta, long sequencia) {
            this.tarefa = tarefa;
            this.forte = forte;
            this.oferta = oferta;
            this.sequencia = sequencia;
        }
    }
    // v70 duas filas, dois relogios: oferta (segundos,
    // descartavel) separada do ciclo (aceite->fim). Drenagem
    // pela sequencia global: separacao nunca reordena a ponto
    // de aceite passar na frente do retrato da oferta. Fraca
    // coalesce so dentro da propria fila; forte nunca cai.
    private final java.util.ArrayDeque<TarefaProcessamento>
            filaOferta = new java.util.ArrayDeque<>();
    private final java.util.ArrayDeque<TarefaProcessamento>
            filaCiclo = new java.util.ArrayDeque<>();
    private long sequenciaTarefa = 0;

    private void agendarProcessamento(Runnable tarefa, boolean forte) {
        agendarProcessamento(tarefa, forte, false);
    }

    private void agendarProcessamento(Runnable tarefa, boolean forte,
                                      boolean oferta) {
        synchronized (filaCiclo) {
            java.util.ArrayDeque<TarefaProcessamento> fila =
                    oferta ? filaOferta : filaCiclo;
            if (!forte) {
                fila.removeIf(t -> !t.forte);
            }
            fila.add(new TarefaProcessamento(
                    tarefa, forte, oferta, sequenciaTarefa++));
            if (executorOcupado.get()) return;
            executorOcupado.set(true);
        }
        try {
            executor.execute(() -> {
                try {
                    while (true) {
                        TarefaProcessamento t;
                        synchronized (filaCiclo) {
                            TarefaProcessamento o = filaOferta.peek();
                            TarefaProcessamento ciclo = filaCiclo.peek();
                            if (o == null && ciclo == null) {
                                executorOcupado.set(false);
                                return;
                            }
                            if (ciclo == null || (o != null
                                    && o.sequencia < ciclo.sequencia)) {
                                t = filaOferta.poll();
                            } else {
                                t = filaCiclo.poll();
                            }
                        }
                        try {
                            t.tarefa.run();
                        } catch (Throwable e) {
                            registrarErro(e);
                        }
                    }
                } catch (Throwable e) {
                    synchronized (filaCiclo) {
                        executorOcupado.set(false);
                    }
                    registrarErro(e);
                }
            });
        } catch (java.util.concurrent.RejectedExecutionException e) {
            // A flag foi armada antes do submit. Se o executor rejeitar,
            // ela precisa voltar a false; caso contrário nenhuma captura
            // futura tentará drenar as filas novamente.
            synchronized (filaCiclo) {
                executorOcupado.set(false);
            }
            registrarErro(e);
        }
    }

    private static String nomeEvento(int tipo) {
        switch (tipo) {
            case AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED:
                return "window-state";
            case AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED:
                return "window-content";
            case AccessibilityEvent.TYPE_WINDOWS_CHANGED:
                return "windows-changed";
            default:
                return "evento-" + tipo;
        }
    }

    /** v39: identidade da janela para o dump provar onde a
     *  tela de aceite/fim vive (tipo/id/foco/camada/limites). */
    private static String descricaoJanela(
            AccessibilityWindowInfo janela, AccessibilityEvent event) {
        String tipo;
        switch (janela.getType()) {
            case AccessibilityWindowInfo.TYPE_APPLICATION:
                tipo = "app"; break;
            case AccessibilityWindowInfo.TYPE_ACCESSIBILITY_OVERLAY:
                tipo = "overlay"; break;
            case AccessibilityWindowInfo.TYPE_SYSTEM:
                tipo = "sistema"; break;
            case AccessibilityWindowInfo.TYPE_INPUT_METHOD:
                tipo = "teclado"; break;
            default:
                tipo = "tipo-" + janela.getType(); break;
        }
        Rect limites = new Rect();
        janela.getBoundsInScreen(limites);
        return "janela tipo=" + tipo + " id=" + janela.getId()
                + (janela.isActive() ? " ativa" : "")
                + (janela.isFocused() ? " focada" : "")
                + " camada=" + janela.getLayer()
                + " limites=" + limites.width() + "x"
                + limites.height()
                + " evento=" + nomeEvento(event.getEventType())
                + " janela-do-evento=" + event.getWindowId();
    }
    // v23: throttle da gravacao do sinal de vida.
    private long ultimoSinalVidaMs = 0;
    // v75: estado do aviso "corrida anotada" mora em prefs
    // por app (identidade app+quandoMs do card ou do aceite,
    // snapshot do card, sem-valor/corrigido) — sobrevive a
    // restart do servico. Campos em memoria da v60 removidos:
    // eram escritos e nunca lidos (auditoria 28/12).
    private final java.util.Map<String, Long> ultimoAndamentoFilaMs =
            new java.util.HashMap<>();
    private BroadcastReceiver receptorTela;
    // v65: rechecagem curta apos evento alvo — card Uber pode
    // nascer como overlay/contentChanged entre eventos e o
    // throttle cego o perdia (dump 26/12 11:17-11:18: espera
    // Uber, oferta 99, embarque Uber sem nenhuma oferta Uber).
    // v82: rechecagem POR PACOTE (antes global 1/2s: evento
    // da 99 consumia a vaga e o card Uber bloqueado no
    // throttle nunca era recoletado — feedback id2,
    // throttle-sem-sinal-forte 112 no Uber).
    private final java.util.Map<String, Long> ultimaRechecagemMs =
            new java.util.HashMap<>();
    private final java.util.Set<String> rechecagemPendente =
            new java.util.HashSet<>();
    // v22: assinatura da ultima tela fotografada por pacote
    // (textos mascarados com digitos normalizados): km/min
    // contando nao gera snapshot novo, tela nova gera.
    private final java.util.Map<String, String> ultimaAssinaturaDiag =
            new java.util.HashMap<>();
    private final java.util.Map<String, Long> ultimaAmostraDiag =
            new java.util.HashMap<>();

    private final android.os.Handler heartbeatHandler =
            new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable heartbeatRunnable = new Runnable() {
        @Override public void run() {
            gravarHeartbeat();
            heartbeatHandler.postDelayed(this, 60000);
        }
    };

    private void gravarHeartbeat() {
        try {
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putLong(KEY_HEARTBEAT_MS,
                            System.currentTimeMillis())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected void onServiceConnected() {
        super.onServiceConnected();
        conectado = true;
        instancia = this;
        try {
            carregarContadores();
            apagarImagemFeedbackExpirada(this);
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putBoolean(KEY_CONECTADO, true)
                    .putLong(KEY_CONECTADO_MS,
                            System.currentTimeMillis())
                    .putLong(KEY_HEARTBEAT_MS,
                            System.currentTimeMillis())
                    .apply();
            heartbeatHandler.removeCallbacks(heartbeatRunnable);
            heartbeatHandler.postDelayed(heartbeatRunnable, 60000);
            if (!monitoramentoLigado(this)) {
                // Desligado de verdade (30/12/2026): servico
                // conectado mas quieto — sem persistente, sem
                // vigia, sem bolinha. Heartbeat continua so
                // como prova interna de vinculo pra religar
                // na hora, sem conceder acessibilidade de novo.
                NotificacoesLeitor.cancelarTodasLeitor(this);
                BolinhaService.esconder(this);
                LeitorWatchdogJobService.cancelarJobs(this);
            } else {
                // v71 observabilidade: fecha episodio aberto do
                // vigia (linha do tempo), sem mudar aviso/regra.
                LinhaTempoWatchdog.registrarVolta(this);
                // v69: religou de verdade — some o aviso de sem
                // sinal e o vigia volta a conferir em segundo
                // plano.
                NotificacoesLeitor.cancelarSemSinal(this);
                LeitorWatchdogJobService.agendarPeriodico(this);
                NotificacoesLeitor.mostrarPersistente(this);
            }
            // v60 desenho final (Marcus 26/12 07:23):
            // "cronometro + acorda com a tela". Tela ligando e
            // gatilho real de observacao: limpa o throttle de
            // andamento pra primeira tela apos acordar entrar
            // na fila na hora (embarque/oferta encadeada/fim).
            // Fora das janelas, andamento nao processa nem
            // notifica; acessibilidade nao hiberna de verdade.
            if (receptorTela == null) {
                receptorTela = new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context c, Intent i) {
                        ultimoAndamentoFilaMs.clear();
                    }
                };
                registerReceiver(receptorTela,
                        new IntentFilter(Intent.ACTION_SCREEN_ON));
            }
        } catch (Throwable t) {
            // Conectar nunca pode derrubar o servico.
            registrarErro(t);
        }
    }

    private void marcarDesconectado(String motivo) {
        conectado = false;
        if (monitoramentoLigado(this)) {
            // v71 observabilidade: abre episodio na linha do
            // tempo do vigia (causa fechada), sem mudar aviso.
            LinhaTempoWatchdog.registrarQueda(this, motivo);
            // v69: caiu — verificacao em 2 min. Se o sistema
            // religar sozinho, silencio; se nao, aviso de um
            // toque em vez de turno perdido sem saber.
            LeitorWatchdogJobService.agendarVerificacao(
                    this, 120000);
            LeitorWatchdogJobService.agendarPeriodico(this);
        } else {
            // Desligado por escolha: queda nao vira episodio
            // nem alerta; limpa qualquer resto na gaveta.
            NotificacoesLeitor.cancelarTodasLeitor(this);
            BolinhaService.esconder(this);
            LeitorWatchdogJobService.cancelarJobs(this);
        }
        heartbeatHandler.removeCallbacks(heartbeatRunnable);
        if (instancia == this) instancia = null;
        try {
            flushContadores(true);
            // v26: registra a queda (motivo provavel + hora) para
            // a Conta mostrar; morte sem onUnbind/onDestroy (kill
            // do sistema) aparece como heartbeat velho.
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putBoolean(KEY_CONECTADO, false)
                    .putLong(KEY_CONECTADO_MS,
                            System.currentTimeMillis())
                    .putString(KEY_MORTE_MOTIVO, motivo)
                    .putLong(KEY_MORTE_MS,
                            System.currentTimeMillis())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    private void carregarContadores() {
        if (contEventos >= 0) return;
        SharedPreferences prefs =
                getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        contEventos = prefs.getLong(KEY_CONT_EVENTOS, 0);
        contUber = prefs.getLong(KEY_CONT_UBER, 0);
        cont99 = prefs.getLong(KEY_CONT_99, 0);
        contOutros = prefs.getLong(KEY_CONT_OUTROS, 0);
        contDumps = prefs.getLong(KEY_CONT_DUMPS, 0);
        contJanelasApp = prefs.getLong(KEY_CONT_JANELAS_APP, 0);
        contJanelasOverlay = prefs.getLong(KEY_CONT_JANELAS_OVERLAY, 0);
        contFaseAceita = prefs.getLong(KEY_CONT_FASE_ACEITA, 0);
        contFaseAndamento = prefs.getLong(KEY_CONT_FASE_ANDAMENTO, 0);
        contFaseEncerrada = prefs.getLong(KEY_CONT_FASE_ENCERRADA, 0);
        contFaseEspera = prefs.getLong(KEY_CONT_FASE_ESPERA, 0);
        contFaseFraca = prefs.getLong(KEY_CONT_FASE_FRACA, 0);
        contFaseSem = prefs.getLong(KEY_CONT_FASE_SEM, 0);
        contFaseOferta = prefs.getLong(KEY_CONT_FASE_OFERTA, 0);
        contOfertaVista = prefs.getLong(KEY_CONT_OFERTA_VISTA, 0);
        contOfertaArvore = prefs.getLong(KEY_CONT_OFERTA_ARVORE, 0);
        contOfertaOcr = prefs.getLong(KEY_CONT_OFERTA_OCR, 0);
        contOfertaOcrValor =
                prefs.getLong(KEY_CONT_OFERTA_OCR_VALOR, 0);
        contOfertaSemCaptura =
                prefs.getLong(KEY_CONT_OFERTA_SEM_CAPTURA, 0);
        contOfertaExclusiva =
                prefs.getLong(KEY_CONT_OFERTA_EXCLUSIVA, 0);
        contOfertaRadar = prefs.getLong(KEY_CONT_OFERTA_RADAR, 0);
        contOfertaLista = prefs.getLong(KEY_CONT_OFERTA_LISTA, 0);
        contOfertaAgendada =
                prefs.getLong(KEY_CONT_OFERTA_AGENDADA, 0);
        ultimoSinalForte = prefs.getString(KEY_ULTIMO_SINAL_FORTE, "");
        ultimoSinalForteMs = prefs.getLong(KEY_ULTIMO_SINAL_FORTE_MS, 0);
    }

    /** v39: registra fase reconhecida numa janela lida. Sinal
     *  forte = aceita/andamento/encerrada/espera (o que cria,
     *  atualiza ou fecha corrida); fraco/sem-fase so conta. */
    private void registrarFase(String fase, String pacote, long quando) {
        registrarFase(fase, pacote, quando, null);
    }

    /** captureIdResolvido: identidade resolvida NO EVENTO
     *  (coleta), antes da fila assincrona e antes de fechar
     *  captura (Imediatos 2-4). Null = sem identidade
     *  provada para esta janela; nunca herdar depois. */
    private void registrarFase(String fase, String pacote, long quando,
            String captureIdResolvido) {
        carregarContadores();
        switch (fase) {
            case "aceita": case "embarque": contFaseAceita++; break;
            case "andamento": contFaseAndamento++; break;
            case "encerrada": case "cancelada":
                contFaseEncerrada++; break;
            case "espera": contFaseEspera++; break;
            case "andamento-fraco": contFaseFraca++; break;
            case "oferta": contFaseOferta++; break;
            default: contFaseSem++; break;
        }
        if ("aceita".equals(fase) || "embarque".equals(fase)
                || "andamento".equals(fase)
                || "encerrada".equals(fase)
                || "cancelada".equals(fase)
                || "espera".equals(fase)) {
            // Marca no proprio evento, antes da fila assincrona:
            // uma oferta seguinte nao pode herdar o cooldown da
            // captura anterior enquanto o executor ainda processa
            // o aceite/andamento.
            marcarFaseForteDesdeCaptura(pacote);
            ultimoSinalForte = fase + " (" + pacote + ")";
            ultimoSinalForteMs = quando;
        }
        // Integridade: fase forte fecha/marca SOMENTE a
        // captura resolvida no evento, ja na coleta, antes
        // da fila assincrona — OCR atrasado nao pousa depois
        // do ciclo encerrado e card encadeado novo nao morre
        // pelo encerramento da corrida anterior.
        aoVerFaseForte(pacote, fase, quando, captureIdResolvido);
        ultimaFasePorPacote.put(pacote, fase);
        flushContadores(false);
    }

    private void flushContadores(boolean forcar) {
        long agora = System.currentTimeMillis();
        if (!forcar && agora - ultimoFlushContadoresMs < 2000) return;
        ultimoFlushContadoresMs = agora;
        carregarContadores();
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putLong(KEY_CONT_EVENTOS, contEventos)
                .putLong(KEY_CONT_UBER, contUber)
                .putLong(KEY_CONT_99, cont99)
                .putLong(KEY_CONT_OUTROS, contOutros)
                .putLong(KEY_CONT_DUMPS, contDumps)
                .putLong(KEY_CONT_JANELAS_APP, contJanelasApp)
                .putLong(KEY_CONT_JANELAS_OVERLAY, contJanelasOverlay)
                .putLong(KEY_CONT_FASE_ACEITA, contFaseAceita)
                .putLong(KEY_CONT_FASE_ANDAMENTO, contFaseAndamento)
                .putLong(KEY_CONT_FASE_ENCERRADA, contFaseEncerrada)
                .putLong(KEY_CONT_FASE_ESPERA, contFaseEspera)
                .putLong(KEY_CONT_FASE_FRACA, contFaseFraca)
                .putLong(KEY_CONT_FASE_SEM, contFaseSem)
                .putLong(KEY_CONT_FASE_OFERTA, contFaseOferta)
                .putLong(KEY_CONT_OFERTA_VISTA, contOfertaVista)
                .putLong(KEY_CONT_OFERTA_ARVORE, contOfertaArvore)
                .putLong(KEY_CONT_OFERTA_OCR, contOfertaOcr)
                .putLong(KEY_CONT_OFERTA_OCR_VALOR,
                        contOfertaOcrValor)
                .putLong(KEY_CONT_OFERTA_SEM_CAPTURA,
                        contOfertaSemCaptura)
                .putLong(KEY_CONT_OFERTA_EXCLUSIVA,
                        contOfertaExclusiva)
                .putLong(KEY_CONT_OFERTA_RADAR, contOfertaRadar)
                .putLong(KEY_CONT_OFERTA_LISTA, contOfertaLista)
                .putLong(KEY_CONT_OFERTA_AGENDADA, contOfertaAgendada)
                .putString(KEY_ULTIMO_SINAL_FORTE, ultimoSinalForte)
                .putLong(KEY_ULTIMO_SINAL_FORTE_MS, ultimoSinalForteMs)
                .apply();
    }

    /** Todo descarte do caminho do depurador registra motivo
     *  (com throttle para nao inundar as preferencias). */
    private void registrarDescarte(String motivo, String pacote) {
        long agora = System.currentTimeMillis();
        String chave = motivo + "|" + pacote;
        if (chave.equals(ultimoDescarteChave)
                && agora - ultimoDescarteMs < 5000) {
            flushContadores(false);
            return;
        }
        ultimoDescarteChave = chave;
        ultimoDescarteMs = agora;
        // v71 ENT: descarte de entrega ja existente ganha
        // sigla; descarte de escolha/dedupe nao vira falha.
        switch (motivo) {
            case "janela-de-outro-app":
            case "arvore-vazia":
            case "sem-pacote":
            case "erro-interno":
            case "erro-ao-gravar":
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        false,
                        "erro-ao-gravar".equals(motivo)
                                ? "erro-interno" : motivo,
                        chave);
                break;
            default:
                break;
        }
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_DESCARTE_MOTIVO, motivo)
                .putLong(KEY_DESCARTE_MS, agora)
                .putString(KEY_DESCARTE_PACOTE,
                        pacote == null ? "" : pacote)
                .apply();
        flushContadores(true);
    }

    private void registrarErro(Throwable e) {
        String detalhe = e.getClass().getSimpleName()
                + (e.getMessage() == null ? "" : ": " + e.getMessage());
        if (detalhe.length() > 200) detalhe = detalhe.substring(0, 200);
        try {
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putString(KEY_ULTIMO_ERRO, detalhe)
                    .putLong(KEY_ULTIMO_ERRO_MS,
                            System.currentTimeMillis())
                    .apply();
        } catch (Exception ignored) {
        }
    }

    @Override
    public boolean onUnbind(Intent intent) {
        marcarDesconectado("onUnbind");
        NotificacoesLeitor.cancelarPersistente(this);
        return super.onUnbind(intent);
    }

    @Override
    public void onDestroy() {
        marcarDesconectado("onDestroy");
        NotificacoesLeitor.cancelarPersistente(this);
        super.onDestroy();
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent event) {
        try {
            // v25 PORTAO NA PRIMEIRA LINHA (bateria): desligado =
            // retorno imediato, sem coleta, dump, contador pesado
            // nem escrita em disco por evento. Heartbeat de 60s
            // continua so para provar que o servico esta vivo.
            if (!monitoramentoLigado(this)) return;
            carregarContadores();
            if (event == null || event.getPackageName() == null) {
                registrarDescarte("sem-pacote", "");
                return;
            }
            String pacote = event.getPackageName().toString();
            contEventos++;
            if (pacote.equals(getPackageName())) {
                // Proprio app: conta, mas nao e descarte do leitor.
                contOutros++;
                flushContadores(false);
                return;
            }
            if (!PACOTES.contains(pacote)) {
                // v24: sem packageNames no XML, evento de outro
                // app chega aqui. So o NOME do pacote e contado
                // (revela pacote real diferente do esperado);
                // conteudo de outro app NUNCA e lido.
                contOutros++;
                registrarDescarte("pacote-fora-da-lista", pacote);
                return;
            }
            boolean ehUber = pacote.contains("uber");
            if (ehUber) contUber++; else cont99++;
            long agoraEvento = System.currentTimeMillis();
            // v26 THROTTLE: mesma janela do mesmo pacote em janela
            // curta nao recoletada (contentChanged dispara sem
            // parar em tela de mapa); teto de coletas por segundo;
            // mudanca de janela (fase nova) sempre passa. Contador
            // em memoria continua; escrita segue com throttle.
            boolean mudancaJanela = event.getEventType()
                    == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED;
            String chaveJanela = pacote + "|" + event.getWindowId()
                    + "|" + event.getClassName();
            // v39: throttle POR JANELA. Antes era por pacote: o
            // overlay de gravacao/km/h inundando eventos fazia a
            // janela principal (aceite/fim) cair no throttle.
            Long ultimaColeta = ultimaColetaPacote.get(chaveJanela);
            // v65 causa do card Uber sem valor (dump 11:31):
            // nenhuma tela de oferta Uber entre espera 11:17:35
            // e embarque 11:18:03. O card transitorio podia cair
            // no throttle cego de 1 s da mesma janela (bottom
            // sheet = contentChanged, nao window-state) ou
            // nascer como overlay enquanto a 99 estava na frente
            // (evento de um app so lia janelas dele). Sinal forte
            // na subarvore do evento fura throttle/teto; a coleta
            // abaixo varre janelas dos DOIS alvos.
            boolean sinalForteEvento = eventoTemSinalForte(event);
            boolean arvoreMinimaEvento =
                    (event.getText() == null
                            || event.getText().isEmpty())
                    && event.getContentDescription() == null;
            long deltaColeta = ultimaColeta == null
                    ? Long.MAX_VALUE : agoraEvento - ultimaColeta;
            long tetoInicio = janelaTetoInicioMs
                    .getOrDefault(pacote, 0L);
            int coletasPacote = coletasNaJanela
                    .getOrDefault(pacote, 0);
            if (agoraEvento - tetoInicio >= 1000) {
                janelaTetoInicioMs.put(pacote, agoraEvento);
                coletasPacote = 0;
            }
            int retriesFeitos = retriesThrottlePorPacote
                    .getOrDefault(pacote, 0);
            PortaoColetaV3.Decisao portao = PortaoColetaV3.avaliar(
                    mudancaJanela, sinalForteEvento,
                    arvoreMinimaEvento, deltaColeta,
                    coletasPacote, retriesFeitos);
            if (portao.acao != PortaoColetaV3.Acao.COLETAR_DIRETO) {
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        false, portao.motivo, chaveJanela);
                if (portao.acao
                        == PortaoColetaV3.Acao.THROTTLE_COM_RETRY) {
                    // So consome a cota quando a tarefa foi
                    // realmente enfileirada no Handler. Rechecagem
                    // ja pendente/na janela minima nao conta como retry.
                    if (agendarRechecagemComAtraso(
                            pacote, portao.delayMs, true)) {
                        retriesThrottlePorPacote.put(
                                pacote, retriesFeitos + 1);
                    }
                } else {
                    agendarRechecagem(pacote);
                }
                flushContadores(false);
                return;
            }
            retriesThrottlePorPacote.put(pacote, 0);
            coletasNaJanela.put(pacote, coletasPacote + 1);
            // Window IDs/classes podem mudar ao longo da sessão. O throttle
            // só consulta o último segundo; retenção maior que 60 s não agrega
            // precisão e deixa o mapa crescer sem necessidade.
            java.util.Iterator<java.util.Map.Entry<String, Long>> coletasIt =
                    ultimaColetaPacote.entrySet().iterator();
            while (coletasIt.hasNext()) {
                if (agoraEvento - coletasIt.next().getValue() >= 60000L) {
                    coletasIt.remove();
                }
            }
            if (ultimaColetaPacote.size() >= 128
                    && !ultimaColetaPacote.containsKey(chaveJanela)) {
                String chaveMaisAntiga = null;
                long menorMs = Long.MAX_VALUE;
                for (java.util.Map.Entry<String, Long> entrada
                        : ultimaColetaPacote.entrySet()) {
                    if (entrada.getValue() < menorMs) {
                        menorMs = entrada.getValue();
                        chaveMaisAntiga = entrada.getKey();
                    }
                }
                if (chaveMaisAntiga != null) {
                    ultimaColetaPacote.remove(chaveMaisAntiga);
                }
            }
            ultimaColetaPacote.put(chaveJanela, agoraEvento);
            ultimaChaveJanela.put(pacote, chaveJanela);
            if (agoraEvento - ultimoSinalVidaMs >= 5000) {
                ultimoSinalVidaMs = agoraEvento;
                getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                        .edit()
                        .putLong(KEY_ULTIMO_EVENTO_MS, agoraEvento)
                        .putString(KEY_ULTIMO_EVENTO_PACOTE, pacote)
                        .putLong(ehUber ? KEY_ULTIMO_UBER_MS
                                : KEY_ULTIMO_99_MS, agoraEvento)
                        .putLong(KEY_HEARTBEAT_MS, agoraEvento)
                        .apply();
            }
            coletarEProcessarJanelas(pacote, event);
            agendarRechecagem(pacote);
        } catch (Throwable e) {
            registrarErro(e);
            registrarDescarte("erro-interno", "");
        }
    }

    /** v65: varredura curta (450 ms) depois de evento alvo,
     *  no maximo 1 pendente e 1 a cada 2 s. Pega card que
     *  assentou depois do evento/throttle sem vigiar a tela
     *  o turno todo. So janelas Uber/99, nunca outro app. */
    private void agendarRechecagem(String pacoteEvento) {
        agendarRechecagemComAtraso(pacoteEvento, 450);
    }

    private boolean agendarRechecagemComAtraso(String pacoteEvento,
            long delayMs) {
        return agendarRechecagemComAtraso(pacoteEvento, delayMs,
                false);
    }

    /** Retry do portao e GARANTIDO (Imediato 9): rechecagem
     *  ja pendente satisfaz o retry (retorna true, cota so
     *  conta porque ha tarefa enfileirada); janela minima
     *  de 1 s nao descarta — reagenda para depois dela. */
    private boolean agendarRechecagemComAtraso(String pacoteEvento,
            long delayMs, boolean garantir) {
        long agora = System.currentTimeMillis();
        if (rechecagemPendente.contains(pacoteEvento)) {
            return garantir;
        }
        long desdeUltima = agora - ultimaRechecagemMs
                .getOrDefault(pacoteEvento, 0L);
        if (desdeUltima < 1000) {
            if (!garantir) return false;
            delayMs = Math.max(delayMs, 1000 - desdeUltima + 50);
        }
        rechecagemPendente.add(pacoteEvento);
        heartbeatHandler.postDelayed(() -> {
            rechecagemPendente.remove(pacoteEvento);
            ultimaRechecagemMs.put(pacoteEvento,
                    System.currentTimeMillis());
            try {
                if (!monitoramentoLigado(this)) return;
                coletarEProcessarJanelas(pacoteEvento, null);
            } catch (Throwable e) {
                registrarErro(e);
            }
        }, Math.max(150L, delayMs));
        return true;
    }

    /** Sinal forte na subarvore do evento (oferta/aceite/
     *  embarque/fim), leitura em memoria com teto — so para
     *  furar throttle, nada e gravado daqui. */
    private boolean eventoTemSinalForte(AccessibilityEvent event) {
        try {
            List<String> linhas = new ArrayList<>();
            for (CharSequence t : event.getText()) {
                if (t != null) linhas.add(t.toString());
            }
            if (event.getContentDescription() != null) {
                linhas.add(event.getContentDescription().toString());
            }
            AccessibilityNodeInfo fonte = event.getSource();
            if (fonte != null) {
                java.util.ArrayDeque<AccessibilityNodeInfo> pilha =
                        new java.util.ArrayDeque<>();
                List<AccessibilityNodeInfo> reciclar = new ArrayList<>();
                pilha.push(fonte);
                int visitados = 0;
                while (!pilha.isEmpty() && visitados < 300) {
                    AccessibilityNodeInfo no = pilha.pop();
                    visitados++;
                    if (no.getText() != null) {
                        linhas.add(no.getText().toString());
                    }
                    if (no.getContentDescription() != null) {
                        linhas.add(no.getContentDescription().toString());
                    }
                    for (int i = no.getChildCount() - 1; i >= 0; i--) {
                        AccessibilityNodeInfo filho = no.getChild(i);
                        if (filho != null) {
                            reciclar.add(filho);
                            pilha.push(filho);
                        }
                    }
                }
                for (AccessibilityNodeInfo n : reciclar) {
                    try { n.recycle(); } catch (Throwable ignored) {}
                }
                try { fonte.recycle(); } catch (Throwable ignored) {}
            }
            // v70 detector barato isolado: farejo de oferta
            // provavel ou ciclo forte fura throttle; sem
            // farejo, a leitura pesada dorme neste evento.
            return DetectorOferta.furaThrottle(linhas);
        } catch (Throwable e) {
            return false;
        }
    }

    private void coletarEProcessarJanelas(String pacote,
            AccessibilityEvent event) {
        // Desligou no meio do caminho: nada le, nada anota.
        if (!monitoramentoLigado(this)) return;
        try {
            // v39: le TODAS as janelas do pacote, nao so a ativa.
            // Rua 24/12: a janela ativa era o overlay de
            // navegacao/gravacao da propria 99 (mesmo pacote,
            // 19 nos, km/h) e a janela principal da corrida
            // (aceite/fim/valor) nunca era enumerada — turno
            // inteiro sem anotar. Cada janela e coletada,
            // avaliada e enfileirada SEPARADA: oferta numa
            // janela nao contamina a principal e vice-versa.
            // Pacote continua exigido em toda raiz (trava v20).
            // Coleta de telas obrigatoria sempre ativa
            // (motor novo 31/12): sem depender de flag.
            boolean diagLigado = true;
            long agora = System.currentTimeMillis();
            List<Object[]> janelas = new ArrayList<>();
            // {raiz, descricao}
            java.util.Set<Integer> idsVistos = new java.util.HashSet<>();
            try {
                for (AccessibilityWindowInfo janela : getWindows()) {
                    AccessibilityNodeInfo r = janela.getRoot();
                    if (r == null) continue;
                    CharSequence pj = r.getPackageName();
                    // v65: evento de um alvo varre janelas dos
                    // DOIS alvos — card Uber sobre a 99 (e vice-
                    // versa) nao depende de evento do dono.
                    // Outro app continua nunca lido.
                    if (pj == null
                            || !PACOTES.contains(pj.toString())) {
                        r.recycle();
                        continue;
                    }
                    idsVistos.add(janela.getId());
                    Rect limitesJanela = new Rect();
                    janela.getBoundsInScreen(limitesJanela);
                    janelas.add(new Object[]{r,
                            event == null
                                    ? "rechecagem janela tipo="
                                            + janela.getType()
                                            + " id=" + janela.getId()
                                    : descricaoJanela(janela, event),
                            limitesJanela, janela.getType(),
                            pj.toString(),
                            janela.isActive()
                                    || janela.isFocused()});
                }
            } catch (Throwable e) {
                registrarErro(e);
            }
            if (janelas.isEmpty()) {
                AccessibilityNodeInfo raiz = getRootInActiveWindow();
                CharSequence pr = raiz == null ? null
                        : raiz.getPackageName();
                if (raiz != null && pr != null
                        && pacote.equals(pr.toString())) {
                    janelas.add(new Object[]{raiz,
                            "janela-ativa evento="
                                    + (event == null ? "rechecagem"
                                            : nomeEvento(
                                                    event.getEventType())),
                            null,
                            AccessibilityWindowInfo.TYPE_APPLICATION,
                            pacote, true});
                } else {
                    if (raiz != null) raiz.recycle();
                    AccessibilityNodeInfo fonte = event == null
                            ? null : event.getSource();
                    CharSequence pf = fonte == null ? null
                            : fonte.getPackageName();
                    if (fonte != null && pf != null
                            && pacote.equals(pf.toString())) {
                        janelas.add(new Object[]{fonte,
                                "subarvore-do-evento evento="
                                        + nomeEvento(
                                                event.getEventType()),
                                null,
                                AccessibilityWindowInfo
                                        .TYPE_APPLICATION,
                                pacote, false});
                    } else {
                        if (fonte != null) fonte.recycle();
                        registrarDescarte("janela-de-outro-app",
                                pr == null ? pacote : pr.toString());
                        return;
                    }
                }
            }
            // Coleta na thread do servico (arvore morre se
            // adiar); dump/fila vao para o executor.
            final List<Object[]> lidas = new ArrayList<>();
            for (Object[] item : janelas) {
                AccessibilityNodeInfo raiz =
                        (AccessibilityNodeInfo) item[0];
                String descricao = (String) item[1];
                Rect limitesJanela = item.length > 2
                        ? (Rect) item[2] : null;
                int tipoJanela = item.length > 3
                        ? (Integer) item[3]
                        : AccessibilityWindowInfo.TYPE_APPLICATION;
                List<String> linhas = new ArrayList<>();
                List<String> arvore = new ArrayList<>();
                List<String> textosArvore = new ArrayList<>();
                Rect[] boundsCard = new Rect[1];
                String pacoteJanela = item.length > 4
                        ? (String) item[4] : pacote;
                boolean janelaAtiva = item.length > 5
                        && Boolean.TRUE.equals(item[5]);
                long[] estrutura = new long[5];
                coletar(raiz, linhas, new int[]{0}, 0,
                        diagLigado ? arvore : null, textosArvore,
                        boundsCard,
                        pacoteJanela.contains("uber")
                                && tipoJanela
                                        == AccessibilityWindowInfo
                                                .TYPE_SYSTEM,
                        estrutura);
                raiz.recycle();
                // Arvore vazia de texto mas com superficie
                // desenhada grande nao some aqui: e candidata
                // a captura alternativa segura (sem depender
                // do id broad_order_container).
                boolean desenhadaSemTexto = estrutura[1] <= 2
                        && estrutura[2] >= 35
                        && estrutura[0] >= 3;
                if (linhas.isEmpty() && arvore.isEmpty()
                        && !desenhadaSemTexto) continue;
                if (descricao.contains("tipo=overlay")) {
                    contJanelasOverlay++;
                } else {
                    contJanelasApp++;
                }
                // Imediato 1 + parcial 4: uma so classificacao
                // com o olho do app dono, reusada no evento,
                // em enfileirarInterno e na prioridade da fila.
                String fase = classificarFaseComOlho(
                        pacoteJanela, linhas);
                String faseAnterior = ultimaFasePorPacote
                        .get(pacoteJanela);
                // Captura alternativa segura (v90): sem o id
                // broad_order_container, arvore desenhada sem
                // texto so vira candidata com conjuncao
                // estrita — 99 em primeiro plano, janela de
                // aplicacao ativa, superficie grande sem texto,
                // transicao de espera/oferta/sem-fase e
                // assinatura estrutural nova. OCR depois exige
                // discriminador forte; sem ele descarta e a
                // assinatura fica conhecida sem card. Nada de
                // OCR indiscriminado em tela vazia qualquer.
                boolean alternativa = false;
                {
                    String assinaturaAlt = pacoteJanela + "|"
                            + estrutura[0] + "|" + estrutura[2]
                            + "|" + estrutura[3] + "|"
                            + estrutura[4];
                    Long semCardAte = alternativaSemCardAteMs
                            .get(assinaturaAlt);
                    long ultimaAlt = ultimaCapturaAlternativaMs
                            .getOrDefault(pacoteJanela, 0L);
                    // Prova estrutural sem broad_order_container:
                    // conjuncao pura em LeitorDecisoes (testavel
                    // em JVM); o que ela NAO prova — que a
                    // superficie desenhada e mesmo um card da 99
                    // neste aparelho/layout — so o OCR com
                    // discriminador forte e a rua decidem.
                    if (LeitorDecisoes
                            .alternativaEstruturalAprovada(
                                    fase, estrutura[0],
                                    estrutura[1], estrutura[2],
                                    pacoteJanela.contains("uber"),
                                    tipoJanela
                                            == AccessibilityWindowInfo
                                                    .TYPE_APPLICATION,
                                    janelaAtiva,
                                    pacoteJanela.equals(pacote),
                                    maiorValor(linhas),
                                    faseAnterior,
                                    !assinaturaAlt.equals(
                                            ultimaAssinaturaAlternativa
                                                    .get(pacoteJanela)),
                                    semCardAte == null
                                            ? 0 : semCardAte,
                                    agora, ultimaAlt)) {
                        alternativa = true;
                        ultimaAssinaturaAlternativa.put(
                                pacoteJanela, assinaturaAlt);
                        ultimaCapturaAlternativaMs.put(
                                pacoteJanela, agora);
                        if (!linhas.contains(
                                "Card desenhado sem texto exposto")) {
                            linhas.add(
                                    "Card desenhado sem texto exposto");
                        }
                        fase = "oferta";
                    }
                }
                // Janela do outro alvo so entra com fase forte
                // (oferta/aceite/embarque/fim): espera/andamento
                // em segundo plano nao duplica nem contamina.
                if (!pacoteJanela.equals(pacote)
                        && !"oferta".equals(fase)
                        && !"aceita".equals(fase)
                        && !"embarque".equals(fase)
                        && !"encerrada".equals(fase)
                        && !"cancelada".equals(fase)) {
                    continue;
                }
                // Imediatos 2-5: identidade resolvida AGORA,
                // no evento, com fase/idade/tipo checados.
                // Oferta abre a propria captura mais abaixo;
                // ciclo herda so com prova, ou cunha
                // intencao/encerrada-sem-card declarada.
                String captureIdEvento = "oferta".equals(fase)
                        ? null
                        : resolverIdentidadeCiclo(pacoteJanela,
                                fase, agora, linhas);
                registrarFase(fase, pacoteJanela, agora,
                        captureIdEvento);
                if ("encerrada".equals(fase)
                        && (captureIdEvento == null
                                || valorSecaoUltimaViagem(linhas)
                                        <= 0)) {
                    // Imediato 7: encerrada suspeita (sem
                    // identidade provada ou sem valor da
                    // secao) fotografa para o slot proprio;
                    // foto so prova, nao enfileira valor.
                    capturarFotoEncerradaSuspeita(pacoteJanela,
                            captureIdEvento, agora);
                }
                Object[] itemLido = new Object[12];
                itemLido[0] = linhas;
                itemLido[1] = arvore;
                itemLido[2] = textosArvore;
                itemLido[3] = descricao;
                itemLido[4] = fase;
                itemLido[5] = boundsCard[0];
                itemLido[6] = limitesJanela;
                itemLido[7] = tipoJanela;
                itemLido[8] = pacoteJanela;
                itemLido[9] = estrutura;
                itemLido[10] = alternativa;
                itemLido[11] = captureIdEvento;
                lidas.add(itemLido);
            }
            if (lidas.isEmpty()) {
                registrarDescarte("arvore-vazia", pacote);
                // v82 (feedback id2: arvore-vazia 18 no Uber):
                // transicao de janela nao e fim — recheca em
                // 450 ms. So de evento real: rechecagem nao
                // reagenda a si mesma (sem loop de coleta).
                if (event != null) agendarRechecagem(pacote);
                return;
            }
            // v44: arvore primeiro — captura + OCR so quando o
            // card/lista aparece e a arvore vem sem valor.
            // v56: rede de seguranca — "Aceitar" sem valor na
            // arvore dispara OCR mesmo se a fase nao fechou
            // como oferta (layout novo nao pode esconder o
            // valor de novo). Card visto conta 1x por aparicao
            // (assinatura estavel), com o destino do valor.
            // Cada janela de oferta tenta: so a primeira por
            // pacote escondia o card da segunda janela (v90).
            // Dedupe e por assinatura da aparicao, nao por app.
            java.util.Set<String> ofertaTratada =
                    new java.util.HashSet<>();
            for (int idxItem = 0; idxItem < lidas.size();
                    idxItem++) {
                Object[] item = lidas.get(idxItem);
                @SuppressWarnings("unchecked")
                List<String> linhasC = (List<String>) item[0];
                String pacoteOferta = item.length > 8
                        ? (String) item[8] : pacote;
                boolean alternativaItem = item.length > 10
                        && Boolean.TRUE.equals(item[10]);
                String assinaturaItem = assinaturaCard(
                        pacoteOferta, linhasC, (Rect) item[5]);
                String faseItem = (String) item[4];
                DetectorOferta.Farejo farejo =
                        DetectorOferta.farejar(linhasC);
                // Motor novo 31/12 (A2/A3): card na tela =
                // coleta obrigatoria. Botao Aceitar/Selecionar/
                // Escolher (fonte unica) + sinal de card promove
                // a janela a oferta mesmo se a fase nao fechou
                // (layout novo), e o farejo NUNCA bloqueia foto/
                // OCR de janela ja classificada oferta - sniff
                // nao e portao. Telas de ciclo/ignorada nao
                // promovem: aceite/andamento nao vira oferta.
                boolean botaoOferta =
                        DetectorOferta.temBotaoOferta(linhasC);
                boolean sinalCard = botaoOferta
                        || alternativaItem
                        || (sinalDeCard(linhasC)
                                && discriminadorCard(linhasC));
                boolean fasePromovivel = "sem-fase".equals(faseItem)
                        || "andamento-fraco".equals(faseItem);
                if (!"oferta".equals(faseItem) && fasePromovivel
                        && botaoOferta && sinalDeCard(linhasC)) {
                    faseItem = "oferta";
                    item[4] = "oferta";
                    registrarPortaoOferta(pacoteOferta, linhasC,
                            (Rect) item[5],
                            "promovida-botao-aceitar-sem-fase");
                }
                boolean oferta = "oferta".equals(faseItem)
                        && ofertaTratada.add(pacoteOferta + "|"
                                + assinaturaItem);
                if (!oferta) {
                    // Descarte sempre com motivo nomeado: farejo
                    // de oferta fora de fase de ciclo prova em
                    // qual portao parou; mesma assinatura na
                    // mesma varredura e a mesma aparicao em
                    // outra janela (a primeira ja coleta, A4).
                    if ("oferta".equals(faseItem)) {
                        registrarPortaoOferta(pacoteOferta,
                                linhasC, (Rect) item[5],
                                "janela-duplicada-mesma-aparicao");
                    } else if (farejo == DetectorOferta.Farejo
                                    .OFERTA_PROVAVEL
                            && fasePromovivel) {
                        registrarPortaoOferta(pacoteOferta,
                                linhasC, (Rect) item[5],
                                "farejo-oferta-sem-fase-oferta:"
                                        + faseItem);
                    }
                    continue;
                }
                if (!sinalCard
                        && farejo != DetectorOferta.Farejo
                                .OFERTA_PROVAVEL) {
                    // Fase oferta sem nenhum sinal de card nem
                    // farejo: descarte nomeado e contado, nunca
                    // retorno silencioso.
                    TaxonomiaFalha.registrar(this, "ENT",
                            pacoteOferta, false,
                            "fase-oferta-sem-sinal-card",
                            assinaturaItem);
                    registrarPortaoOferta(pacoteOferta, linhasC,
                            (Rect) item[5],
                            "fase-oferta-sem-sinal-card:"
                                    + farejo);
                    continue;
                }
                // v67: gap ANTES de registrar a vista — registrar
                // zerava ultimaOfertaVistaMs e toda lista nova da
                // 99 (14:55, 15:06) caia em mesma-aparicao sem OCR.
                long gapOferta = registrarOfertaVista(pacoteOferta,
                        linhasC, (Rect) item[5], agora);
                // captureId nasce aqui, antes de foto/OCR, e
                // acompanha arvore, OCR, payload e feedback.
                Captura captura = abrirCaptura(pacoteOferta,
                        assinaturaItem, agora,
                        tipoOferta(linhasC), alternativaItem);
                if (alternativaItem && item.length > 9
                        && item[9] instanceof long[]) {
                    long[] est = (long[]) item[9];
                    captura.chaveAlternativa = pacoteOferta + "|"
                            + est[0] + "|" + est[2] + "|" + est[3]
                            + "|" + est[4];
                }
                Object[] expandido = java.util.Arrays.copyOf(
                        item, 12);
                expandido[11] = captura.id;
                lidas.set(idxItem, expandido);
                // R$ residual sem sinal de card nao bloqueia a
                // foto: so valor COM discriminador dispensa OCR.
                boolean valorProvadoNaArvore =
                        maiorValor(linhasC) > 0
                        && sinalDeCard(linhasC)
                        && discriminadorCard(linhasC)
                        && !"desconhecida".equals(
                                tipoOferta(linhasC));
                Set<String> locaisNaArvore = new HashSet<>();
                for (String linha : linhasC) {
                    String local = extrairLocalTrecho(linha);
                    if (local != null) locaisNaArvore.add(local);
                }
                boolean uberPrecisaComplemento =
                        LeitorDecisoes.uberPrecisaComplementoOcr(
                                pacoteOferta.contains("uber"),
                                valorProvadoNaArvore,
                                !categoriaDaTela(linhasC).isEmpty(),
                                quantidadeLinhasComKm(linhasC) >= 2,
                                quantidadeLinhasComTempo(linhasC) >= 2,
                                locaisNaArvore.size() >= 2);
                if (!valorProvadoNaArvore || uberPrecisaComplemento) {
                    // Uber: valor na arvore nao encerra a leitura
                    // quando categoria, distancia ou duracao faltam.
                    // OCR complementa a mesma captura/captureId; o
                    // aceite continua associado a esse retrato, sem
                    // aceitar um campo ausente como zero confirmado.
                    tentarCapturarCard(pacoteOferta, linhasC,
                            (Rect) item[5], agora, gapOferta,
                            item.length > 6 ? (Rect) item[6] : null,
                            item.length > 7 ? (Integer) item[7]
                                    : AccessibilityWindowInfo
                                            .TYPE_APPLICATION,
                            captura);
        } else {
            derivaLayout.registrarTentativaCard(pacoteOferta, true);
            registrarMotivoOferta(pacoteOferta,
                    "valor-na-arvore", agora, false);
        }
            }
            // v39: executor ocupado nao descarta mais a tela —
            // guarda a tarefa mais recente e roda em seguida.
            // Aceite/fim sao transitorios; descartar era perder
            // a corrida.
            // v70: cada janela entra na fila do seu relogio —
            // oferta na fila da oferta, resto na fila do ciclo
            // — drenando na ordem global (sequencia).
            for (Object[] item : lidas) {
                String f = (String) item[4];
                boolean forteItem = !f.equals("sem-fase")
                        && !f.equals("ignorada")
                        && !f.equals("andamento-fraco");
                boolean ofertaItem = f.equals("oferta");
                final Object[] itemFila = item;
                agendarProcessamento(() -> {
                    Object[] itemUm = itemFila;
                    @SuppressWarnings("unchecked")
                    List<String> linhasF = (List<String>) itemUm[0];
                    @SuppressWarnings("unchecked")
                    List<String> arvoreF = (List<String>) itemUm[1];
                    @SuppressWarnings("unchecked")
                    List<String> textosF = (List<String>) itemUm[2];
                    String descricaoF = (String) itemUm[3];
                    String pacoteF = itemUm.length > 8
                            ? (String) itemUm[8] : pacote;
                    if (diagLigado && !arvoreF.isEmpty()) {
                        String resultado = capturarDiagnostico(pacoteF,
                                linhasF, arvoreF, textosF, agora,
                                descricaoF);
                        if ("gravado".equals(resultado)) {
                            contDumps++;
                            flushContadores(true);
                        } else if ("repetida".equals(resultado)) {
                            registrarDescarte("tela-repetida", pacoteF);
                        }
                    }
                    String captureIdF = itemUm.length > 11
                            ? (String) itemUm[11] : null;
                    // Imediato 4: NENHUM fallback no executor.
                    // captureId foi resolvido no evento (oferta
                    // abre a sua; ciclo resolve com prova ou
                    // cunha intencao). Janela sem id aqui e
                    // sem-fase/ignorada/amostra: vai sem id,
                    // nunca herda a ativa de outra corrida.
                    boolean alternativaF = itemUm.length > 10
                            && Boolean.TRUE.equals(itemUm[10]);
                    enfileirar(pacoteF, linhasF, agora,
                            captureIdF,
                            "oferta".equals(itemUm[4])
                                    ? tipoOferta(linhasF) : null,
                            alternativaF
                                    ? "estrutural-alternativa"
                                    : "arvore");
                }, forteItem, ofertaItem);
            }
            flushContadores(false);
        } catch (Throwable e) {
            // v24: nada some em silencio — erro vira contador/ultimo
            // erro visivel na Conta. Leitura nunca quebra o app de
            // corrida nem este.
            registrarErro(e);
            registrarDescarte("erro-interno", "");
        }
    }

    /** Coleta ITERATIVA com teto de profundidade (v24): a
     *  recursao em arvore profunda de mapa podia estourar a
     *  pilha (StackOverflowError, fora do catch Exception) e
     *  matar o servico — "este servico esta com problemas". */
    // estrutura: [nos, nosComTexto, maiorAreaSemTextoPct,
    // clicaveisGrandes, assinaturaEstrutural]
    private void coletar(AccessibilityNodeInfo raiz,
                         List<String> linhas, int[] visitados,
                         int profundidadeInicial, List<String> arvore,
                         List<String> textosArvore, Rect[] boundsCard,
                         boolean janelaSistemaUber,
                         long[] estrutura) {
        Rect boundsRaiz = new Rect();
        if (raiz != null) raiz.getBoundsInScreen(boundsRaiz);
        long areaRaiz = Math.max(1L,
                (long) boundsRaiz.width() * boundsRaiz.height());
        final int PROFUNDIDADE_MAX = 60;
        java.util.ArrayDeque<Object[]> pilha =
                new java.util.ArrayDeque<>();
        List<AccessibilityNodeInfo> paraReciclar = new ArrayList<>();
        // Lens (Marcus 10:54): posicao de cada texto; linhas
        // saem ordenadas como na tela (topo->baixo), nao na
        // ordem de travessia da arvore.
        List<Object[]> posicoes = new ArrayList<>();
        pilha.push(new Object[]{raiz, profundidadeInicial});
        while (!pilha.isEmpty()) {
            Object[] item = pilha.pop();
            AccessibilityNodeInfo no = (AccessibilityNodeInfo) item[0];
            int profundidade = (Integer) item[1];
            if (no == null || visitados[0] > 2000
                    || profundidade > PROFUNDIDADE_MAX) {
                continue;
            }
            CharSequence pacoteNo = no.getPackageName();
            if (pacoteNo != null
                    && !PACOTES.contains(pacoteNo.toString())) {
                continue;
            }
            visitados[0]++;
            if (estrutura != null) {
                estrutura[0]++;
                boolean temTexto = (no.getText() != null
                        && no.getText().length() > 0)
                        || (no.getContentDescription() != null
                        && no.getContentDescription()
                                .length() > 0);
                Rect bn = new Rect();
                no.getBoundsInScreen(bn);
                long areaPct = (long) bn.width() * bn.height()
                        * 100 / areaRaiz;
                if (temTexto) {
                    estrutura[1]++;
                } else if (areaPct > estrutura[2]) {
                    estrutura[2] = areaPct;
                }
                if (no.isClickable() && areaPct >= 8) {
                    estrutura[3]++;
                }
                // Assinatura so de forma: contagem, areas em
                // faixas e profundidade — nenhum conteudo.
                estrutura[4] = estrutura[4] * 31
                        + (areaPct / 10) * 7 + profundidade;
            }
            // v43 (dump 24/12 18:04:47): a lista de corridas da
            // 99 e Flutter (broad_order_container) sem semantica
            // exposta — 0 textos na arvore, valor/km nao existem
            // para a acessibilidade. O id estrutural vira sinal
            // de card pendente sem valor (presenca registrada,
            // valor pendente editavel, nunca inventado).
            String idNo = no.getViewIdResourceName();
            CharSequence classeNo = no.getClassName();
            // Assinatura estreita do overlay Uber observada no dump:
            // CardView + primary_touch_area + clicavel desabilitado,
            // dentro de janela SYSTEM. Nao depende do depurador estar
            // ligado e nao fotografa janelas comuns do app.
            if (janelaSistemaUber && idNo != null
                    && idNo.endsWith("primary_touch_area")
                    && classeNo != null
                    && classeNo.toString().contains("CardView")
                    && no.isClickable() && !no.isEnabled()
                    && !linhas.contains(
                            "Card Uber sem texto exposto")) {
                linhas.add("Card Uber sem texto exposto");
                // Mantem linhas e posicoes alinhadas para que a
                // ordenacao visual da arvore continue funcionando.
                Rect posicaoMarcador = new Rect();
                no.getBoundsInScreen(posicaoMarcador);
                posicoes.add(new Object[]{posicaoMarcador.top,
                        posicaoMarcador.left});
            }
            if (idNo != null && idNo.endsWith("broad_order_container")
                    && !linhas.contains(
                            "Lista de corridas sem texto exposto")) {
                linhas.add("Lista de corridas sem texto exposto");
                Rect bp = new Rect();
                no.getBoundsInScreen(bp);
                posicoes.add(new Object[]{bp.top, bp.left});
                // v44: regiao do card para recortar a captura.
                if (boundsCard != null && boundsCard[0] == null) {
                    Rect b = new Rect();
                    no.getBoundsInScreen(b);
                    if (b.width() > 0 && b.height() > 0) {
                        boundsCard[0] = b;
                    }
                }
            }
            // v62 (Marcus 09:22): coleta BRUTA, tela inteira
            // sem mascarar/filtrar antes de classificar e
            // extrair. Mascara e regra de saida (fila/log/
            // registro), aplicada em linhasParaSaida().
            if (linhas.size() < 300) {
                int antes = linhas.size();
                adicionarBruta(no.getText(), linhas);
                adicionarBruta(no.getContentDescription(), linhas);
                if (linhas.size() > antes) {
                    Rect bp = new Rect();
                    no.getBoundsInScreen(bp);
                    for (int k = antes; k < linhas.size(); k++) {
                        posicoes.add(new Object[]{bp.top, bp.left});
                    }
                }
            }
            if (arvore != null && arvore.size() < 2000) {
                arvore.add(linhaArvore(no, profundidade, textosArvore));
            }
            // Filhos em ordem reversa para manter a ordem da tela.
            for (int i = no.getChildCount() - 1; i >= 0; i--) {
                AccessibilityNodeInfo filho = no.getChild(i);
                if (filho != null) {
                    paraReciclar.add(filho);
                    pilha.push(new Object[]{filho, profundidade + 1});
                }
            }
        }
        for (AccessibilityNodeInfo n : paraReciclar) {
            try {
                n.recycle();
            } catch (Throwable ignored) {
            }
        }
        if (posicoes.size() == linhas.size()
                && linhas.size() > 1) {
            List<Integer> ordem = new ArrayList<>();
            for (int i = 0; i < linhas.size(); i++) ordem.add(i);
            ordem.sort((a, b) -> {
                int ta = (Integer) posicoes.get(a)[0];
                int tb = (Integer) posicoes.get(b)[0];
                // Mesma faixa visual (40px): esquerda->direita.
                if (Math.abs(ta - tb) > 40) {
                    return Integer.compare(ta, tb);
                }
                return Integer.compare(
                        (Integer) posicoes.get(a)[1],
                        (Integer) posicoes.get(b)[1]);
            });
            List<String> ordenadas = new ArrayList<>();
            for (int i : ordem) ordenadas.add(linhas.get(i));
            linhas.clear();
            linhas.addAll(ordenadas);
        }
    }

    /** Uma linha do "desenho" da tela: indentacao pela
     *  profundidade, classe, posicao/tamanho, flags, id e textos
     *  mascarados. */
    private String linhaArvore(AccessibilityNodeInfo no, int profundidade,
                               List<String> textosArvore) {
        String classe = no.getClassName() == null
                ? "?" : no.getClassName().toString();
        int ponto = classe.lastIndexOf('.');
        if (ponto >= 0) classe = classe.substring(ponto + 1);
        Rect r = new Rect();
        no.getBoundsInScreen(r);
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < profundidade; i++) b.append("  ");
        b.append(classe).append(" [").append(r.left).append(",")
                .append(r.top).append(" ").append(r.width())
                .append("x").append(r.height()).append("]");
        if (no.isClickable()) b.append(" clicavel");
        if (!no.isEnabled()) b.append(" desabilitado");
        String id = no.getViewIdResourceName();
        if (id != null && !id.isEmpty()) {
            int barra = id.lastIndexOf('/');
            String curto = barra >= 0
                    ? id.substring(barra + 1) : id;
            // Id tecnico curto [a-z0-9_]; qualquer outra forma
            // (pode embutir dado) vira forma, nao conteudo.
            b.append(" id=").append(
                    curto.matches("[a-z][a-z0-9_]{0,63}")
                            ? curto : "[id omitido]");
        }
        // Privacidade (v90): depurador persiste SOMENTE
        // allowlist tecnica. Nome, endereco e nota do
        // passageiro nunca entram no arquivo — nem mascarados
        // depois: nascem fora. Texto fora da allowlist vira
        // forma (tamanho/digitos), que diagnostica estrutura
        // sem guardar conteudo.
        String texto = no.getText() == null ? ""
                : textoTecnicoDepurador(
                        no.getText().toString());
        String desc = no.getContentDescription() == null ? ""
                : textoTecnicoDepurador(
                        no.getContentDescription().toString());
        if (!texto.isEmpty()) {
            b.append(" texto=\"").append(texto.replace("\"", "'"))
                    .append("\"");
            textosArvore.add(texto);
        }
        if (!desc.isEmpty() && !desc.equals(texto)) {
            b.append(" desc=\"").append(desc.replace("\"", "'"))
                    .append("\"");
            textosArvore.add(desc);
        }
        return b.toString();
    }

    private static final String[] VOCABULARIO_DEPURADOR = {
            "aceitar", "recusar", "selecionar", "escolher",
            "radar de viagens", "opcoes de corridas",
            "toque para selecionar", "nova solicitacao",
            "solicitacao de corrida", "viagem encontrada",
            "corrida encontrada", "corrida aceita",
            "viagem aceita", "embarcando passageiro",
            "chegue antes de", "cheguei", "iniciar",
            "finalizar", "encerrar", "a caminho do passageiro",
            "a caminho do destino", "aguardando passageiro",
            "aguardando o passageiro", "aguardando usuario",
            "aguardando o usuario", "passageiro a bordo",
            "solicitacoes pausadas",
            "interromper novas solicitacoes",
            "corrida concluida", "viagem concluida",
            "corrida finalizada", "viagem finalizada",
            "corrida encerrada", "viagem encerrada",
            "voce ganhou", "ultima viagem", "ultima corrida",
            "ganhos da viagem", "ganhos da corrida",
            "total da viagem", "seus ganhos",
            "atualizando ganhos", "como foi a viagem",
            "detalhes da corrida", "detalhes da viagem",
            "solicitacao de agendamento",
            "solicitacao de reserva", "corridas agendadas",
            "corrida agendada", "reserva aceita",
            "agendamento confirmado", "fique online ate",
            "uber reserve", "exclusivo",
            "comfort", "uberx", "uber x", "99pop", "99 pop",
            "99plus", "99 plus", "black", "entrega",
            "lista de corridas sem texto exposto",
            "card uber sem texto exposto",
            "card desenhado sem texto exposto",
            "valor lido da tela", "km/h"};

    // Fragmento de endereco sem rua: numero na frente com
    // separador, unidade habitacional, s/n. Sobre texto norm.
    private static final Pattern RE_FRAGMENTO_ENDERECO =
            Pattern.compile("^\\d{1,6}\\s*[-,/]"
                    + "|\\b(apto|apartamento|bloco|casa|lote|quadra"
                    + "|sala|andar|numero)\\s*\\w+"
                    + "|\\bs/n\\b");
    // Telefone (com/sem DDD, com/sem separador) e CEP.
    private static final Pattern RE_TELEFONE_CEP =
            Pattern.compile("\\d{5}-\\d{3}"
                    + "|(?:\\+?55\\s*)?(?:\\(?\\d{2}\\)?\\s*)?"
                    + "9\\d{4}[-\\s]\\d{4}"
                    + "|\\d{8,}");

    /** Token(s) numerico(s) tecnico(s) fechado(s): valor com
     *  formato monetario plausivel, R$/km ou R$/min, numero
     *  com unidade (km/min/h/s/%) de magnitude plausivel,
     *  "N min (M km)" e relogio/contagem. Digito solto,
     *  telefone e fragmento nao casam. Sobre texto norm. */
    static boolean restoTecnicoDepurador(String resto) {
        String valor = "[+\\-]?r\\$\\s*"
                + "(?:\\d{1,3}(?:\\.\\d{3})+,\\d{2}"
                + "|\\d{1,4},\\d{2}|\\d{1,4}\\.\\d{2}"
                + "|\\d{1,4})"
                + "(?:\\s*(?:/km|por km|/min|por min))?";
        String unidade = "\\d{1,4}(?:[.,]\\d{1,3})?"
                + "\\s*(?:km|min|h|s|%)";
        String minKm = "\\d{1,3}\\s*min\\s*"
                + "\\(\\d{1,4}(?:[.,]\\d{1,3})?\\s*km\\)";
        String relogio = "\\d{1,2}:\\d{2}";
        String token = "(?:" + valor + "|" + minKm + "|"
                + unidade + "|" + relogio + ")";
        return resto.matches(token + "(?:\\s+" + token + ")*");
    }

    /** Allowlist tecnica do depurador: vocabulario fechado de
     *  fase/botao/categoria, numeros de valor/km/tempo e
     *  marcadores. Nota (estrela/decimal de avaliacao),
     *  nome e endereco ficam fora; o resto vira forma. */
    static String textoTecnicoDepurador(String bruto) {
        if (bruto == null) return "";
        String t = bruto.trim().replaceAll("\\s+", " ");
        if (t.isEmpty()) return "";
        String n = norm(t);
        // Nome apos rotulo: so o rotulo tecnico persiste.
        if (n.startsWith("encontro com ")) {
            return "Encontro com [nome]";
        }
        if (n.startsWith("destino de ")) {
            return "Destino de [nome]";
        }
        // Nota/selos de avaliacao: nunca persiste.
        if (t.contains("★") || n.contains("avaliacao")
                || n.matches(".*\\b\\d[.,]\\d{1,2}\\s*\\(.*viagens.*")) {
            return "[nota omitida]";
        }
        // Endereco: rua/numero nunca persiste. Bairro/cidade
        // tambem fica fora do depurador (allowlist estrita).
        // Fragmento tambem nao: numero isolado e numero de
        // casa, "191 - Centro" e endereco sem rua, apto/bloco/
        // sala localizam, CEP e telefone sao dado pessoal —
        // nenhum passa, nem como resto de vocabulario tecnico
        // (reauditoria GPT 30/12: a v1 deixava os tres passar).
        if (RE_RUA.matcher(t).find()
                || RE_NUMERO_ENDERECO.matcher(t).find()
                || RE_FRAGMENTO_ENDERECO.matcher(n).find()
                || RE_TELEFONE_CEP.matcher(t).find()) {
            return "[endereco omitido len=" + t.length() + "]";
        }
        for (String v : VOCABULARIO_DEPURADOR) {
            if (n.equals(v) || n.startsWith(v + " ")
                    || n.startsWith(v + " •")
                    || n.startsWith(v + " -")) {
                // Linha composta com vocabulario + resto livre
                // so persiste se o resto for numero/tecnico.
                String resto = n.substring(v.length()).trim()
                        .replaceAll("^[•\\-|:]+\\s*", "");
                // Resto so persiste se for token tecnico fechado
                // (valor, R$/km, numero COM unidade, relogio).
                // Digito solto/telefone/fragmento no resto derruba
                // a linha inteira pro vocabulario seco.
                if (resto.isEmpty() || restoTecnicoDepurador(resto)) {
                    return t.length() <= 80 ? t
                            : t.substring(0, 80);
                }
                return v;
            }
        }
        // Numeros tecnicos puros: valor, km, tempo, R$/km,
        // contagem regressiva, percentual — sempre COM
        // contexto (R$, unidade ou relogio) e magnitude
        // plausivel. Numero isolado NUNCA passa: e numero de
        // casa/telefone/fragmento ate prova em contrario.
        if (t.length() <= 40 && restoTecnicoDepurador(n)) {
            return t;
        }
        if (RE_VALOR.matcher(t).find() && temMinKm(
                java.util.Collections.singletonList(t))
                && t.length() <= 60
                && !RE_NOME.matcher(t).matches()) {
            // Linha tecnica composta valor+tempo/km sem rua:
            // extrai so os numeros, descarta palavras livres.
            StringBuilder numeros = new StringBuilder();
            Matcher mv = RE_VALOR.matcher(t);
            while (mv.find()) {
                numeros.append("R$ ").append(mv.group(1))
                        .append(' ');
            }
            Matcher mk = RE_KM.matcher(t);
            while (mk.find()) {
                numeros.append(mk.group(1)).append(" km ");
            }
            Matcher mm = RE_MIN.matcher(t);
            while (mm.find()) {
                numeros.append(mm.group()).append(' ');
            }
            return numeros.toString().trim();
        }
        int digitos = 0;
        for (int i = 0; i < t.length(); i++) {
            if (Character.isDigit(t.charAt(i))) digitos++;
        }
        return "[texto omitido len=" + t.length()
                + " digitos=" + digitos + "]";
    }

    /** Expurga blocos legados sem marcador seguro (podem ter
     *  texto bruto). Retorna quantos blocos sobraram. */
    static int expurgarDepuradorLegado(Context ctx) {
        try {
            java.io.File arquivo = new java.io.File(
                    ctx.getFilesDir(), ARQUIVO_LOG_DEPURADOR);
            if (!arquivo.exists()) return 0;
            List<String> blocos = lerBlocosLog(arquivo);
            List<String> seguros = new ArrayList<>();
            for (String bloco : blocos) {
                if (bloco.contains(MARCADOR_DEPURADOR_SEGURO)) {
                    seguros.add(bloco);
                }
            }
            if (seguros.size() != blocos.size()) {
                escreverBlocosLog(arquivo, seguros);
            }
            return seguros.size();
        } catch (Throwable ignored) {
            return 0;
        }
    }

    /** Guarda o dump no arquivo de log se a tela e nova
     *  (assinatura diferente da ultima do mesmo pacote), com
     *  rotacao: retencao 144h (v71 3x), maximo de snapshots e de tamanho.
     *  Arquivo local apenas: nunca banco, nunca sincroniza. */
    /** Retorna "gravado", "repetida" ou "erro". */
    private String capturarDiagnostico(String pacote, List<String> linhas,
                                     List<String> arvore,
                                     List<String> textosArvore,
                                     long quando, String origemRaiz) {
        try {
            java.util.TreeSet<String> assinatura = new java.util.TreeSet<>();
            for (String t : textosArvore) {
                assinatura.add(t.replaceAll("\\d", "#"));
            }
            String chave = String.join("|", assinatura);
            String chaveJanelaDiag = pacote + "|" + origemRaiz;
            if (chave.equals(ultimaAssinaturaDiag.get(chaveJanelaDiag))) {
                return "repetida";
            }
            String fase = faseDaTela(linhas);
            // v59 (dump 26/12: 33 andamento-fraco + 57 sem-fase
            // em 100 telas): repeticao nao lota o depurador nem
            // expulsa card/encerramento. Fraca/sem-fase/
            // ignorada: no maximo 1 por minuto por pacote;
            // oferta/aceita/andamento/encerrada/espera sempre.
            // v61: andamento forte repetido tambem amostra
            // 1/min (como na fila) — km/min descendo nao lota
            // o depurador nem expulsa oferta/fim.
            if (fase.equals("andamento")
                    || fase.equals("andamento-fraco")
                    || fase.equals("sem-fase")
                    || fase.equals("ignorada")) {
                String chaveAmostra = pacote + "|" + fase;
                Long ultima = ultimaAmostraDiag.get(chaveAmostra);
                if (ultima != null && quando - ultima < 60000) {
                    contDiagRepetidas++;
                    return "repetida";
                }
                ultimaAmostraDiag.put(chaveAmostra, quando);
            }
            // A assinatura diagnóstica é apenas cache de dedupe. IDs de
            // raiz/janela transitórios não podem acumular indefinidamente.
            if (ultimaAssinaturaDiag.size() >= 128
                    && !ultimaAssinaturaDiag.containsKey(chaveJanelaDiag)) {
                java.util.Iterator<String> assinaturasIt =
                        ultimaAssinaturaDiag.keySet().iterator();
                if (assinaturasIt.hasNext()) {
                    assinaturasIt.next();
                    assinaturasIt.remove();
                }
            }
            ultimaAssinaturaDiag.put(chaveJanelaDiag, chave);
            // v65: contador de oferta NAO mora mais aqui —
            // depurador amostrado/repetido fazia fase oferta=8
            // com cards vistos=1. Fonte unica e enfileirar
            // (mesmo ponto do log com sufixo card).
            String carimbo = new SimpleDateFormat(
                    "dd/MM HH:mm:ss", Locale.getDefault())
                    .format(new Date(quando));
            // v70 marca d'agua: snapshot etiquetado com a
            // versao da captura; snapshot antigo sem etiqueta
            // e anterior a v70 (sem carimbo retroativo).
            String bloco = "=== " + quando + " " + carimbo + " "
                    + MarcaVersao.etiqueta(this) + " " + pacote
                    + " [" + fase + "] (" + arvore.size() + " nos, "
                    + origemRaiz + ", "
                    + MARCADOR_DEPURADOR_SEGURO + ") ===\n"
                    + String.join("\n", arvore);
            java.io.File arquivo = new java.io.File(
                    getFilesDir(), ARQUIVO_LOG_DEPURADOR);
            List<String> blocos = lerBlocosLog(arquivo);
            // Legado sem marcador seguro nao volta pro arquivo.
            blocos.removeIf(b -> !b.contains(
                    MARCADOR_DEPURADOR_SEGURO));
            blocos.add(bloco);
            List<String> antesDaPoda = new ArrayList<>(blocos);
            blocos = podarBlocosLog(blocos, quando);
            // v71: truncamento nunca silencioso — conta os
            // snapshots que a poda derrubou e o periodo deles.
            {
                java.util.Map<String, Integer> restantes =
                        new java.util.HashMap<>();
                for (String b : blocos) {
                    restantes.merge(b, 1, Integer::sum);
                }
                int descartados = 0;
                long inicioDesc = 0;
                long fimDesc = 0;
                for (String b : antesDaPoda) {
                    Integer n = restantes.get(b);
                    if (n != null && n > 0) {
                        restantes.put(b, n - 1);
                    } else {
                        descartados++;
                        long q = quandoDoBloco(b);
                        if (q > 0 && (inicioDesc == 0
                                || q < inicioDesc)) {
                            inicioDesc = q;
                        }
                        if (q > fimDesc) fimDesc = q;
                    }
                }
                CapacidadeDiagnostico
                        .registrarSnapshotsDescartados(
                                this, descartados,
                                inicioDesc, fimDesc);
            }
            escreverBlocosLog(arquivo, blocos);
            // v59: resumo de cobertura por fase — a proxima rua
            // mostra de relance se oferta/aceite/fim entraram,
            // sem abrir o dump. Repetidas colapsadas contam.
            java.util.Map<String, Integer> porFase =
                    new java.util.TreeMap<>();
            for (String b : blocos) {
                java.util.regex.Matcher mf = Pattern.compile(
                        "\\[([a-z-]+)\\]").matcher(b);
                if (mf.find()) {
                    porFase.merge(mf.group(1), 1, Integer::sum);
                }
            }
            StringBuilder cob = new StringBuilder()
                    .append(blocos.size()).append("/" + DIAG_MAX_SNAPSHOTS + " telas");
            for (java.util.Map.Entry<String, Integer> e
                    : porFase.entrySet()) {
                cob.append(", ").append(e.getKey()).append(' ')
                        .append(e.getValue());
            }
            cob.append(", repetidas colapsadas ")
                    .append(contDiagRepetidas);
            getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit().putString(KEY_DIAG_COBERTURA,
                            cob.toString()).apply();
            return "gravado";
        } catch (Throwable e) {
            registrarErro(e);
            registrarDescarte("erro-ao-gravar", pacote);
            return "erro";
        }
    }

    /** Blocos do log separados pelo cabecalho "=== <epochMs> ...". */
    static List<String> lerBlocosLog(java.io.File arquivo)
            throws java.io.IOException {
        List<String> blocos = new ArrayList<>();
        if (!arquivo.exists()) return blocos;
        String conteudo = new String(java.nio.file.Files
                .readAllBytes(arquivo.toPath()),
                java.nio.charset.StandardCharsets.UTF_8);
        for (String parte : conteudo.split("(?m)(?=^=== \\d+ )")) {
            String bloco = parte.trim();
            if (!bloco.isEmpty()) blocos.add(bloco);
        }
        return blocos;
    }

    static long quandoDoBloco(String bloco) {
        try {
            String[] partes = bloco.split("\\s+");
            return Long.parseLong(partes[1]);
        } catch (Exception e) {
            return 0;
        }
    }

    /** Rotacao: fora blocos com mais de 144h, no maximo
     *  DIAG_MAX_SNAPSHOTS e DIAG_MAX_BYTES (os mais recentes). */
    static List<String> podarBlocosLog(List<String> blocos, long agora) {
        long corte = agora - DIAG_RETENCAO_MS;
        List<String> recentes = new ArrayList<>();
        for (String bloco : blocos) {
            if (quandoDoBloco(bloco) >= corte) recentes.add(bloco);
        }
        // v39: rotacao preserva sinal forte — o teto de 100
        // apagou o inicio do turno 24/12 (so sobrou overlay e
        // Abastece). Evicta fraco/sem-fase/ignorada primeiro.
        // v59: cota por fase fraca — mesmo abaixo do teto,
        // repeticao nao ocupa o log inteiro.
        // v71: cotas por fase tambem triplicadas.
        recentes = podarCota(recentes, "[andamento]", 45);
        recentes = podarCota(recentes, "[andamento-fraco]", 45);
        recentes = podarCota(recentes, "[sem-fase]", 90);
        recentes = podarCota(recentes, "[ignorada]", 15);
        while (recentes.size() > DIAG_MAX_SNAPSHOTS) {
            int idx = 0;
            for (int i = 0; i < recentes.size(); i++) {
                String b = recentes.get(i);
                if (b.contains("[andamento]")
                        || b.contains("[andamento-fraco]")
                        || b.contains("[sem-fase]")
                        || b.contains("[ignorada]")) {
                    idx = i;
                    break;
                }
            }
            recentes.remove(idx);
        }
        int total = 0;
        for (String bloco : recentes) total += bloco.length() + 2;
        while (total > DIAG_MAX_BYTES && recentes.size() > 1) {
            total -= recentes.remove(0).length() + 2;
        }
        return recentes;
    }


    /** Mantem no maximo {@code cota} blocos da fase (os mais
     *  recentes); o resto sai, do mais antigo pro mais novo. */
    static List<String> podarCota(List<String> blocos,
            String marca, int cota) {
        int total = 0;
        for (String b : blocos) if (b.contains(marca)) total++;
        if (total <= cota) return blocos;
        List<String> saida = new ArrayList<>();
        int remover = total - cota;
        for (String b : blocos) {
            if (remover > 0 && b.contains(marca)) {
                remover--;
                continue;
            }
            saida.add(b);
        }
        return saida;
    }

    static void escreverBlocosLog(java.io.File arquivo,
                                  List<String> blocos)
            throws java.io.IOException {
        java.nio.file.Files.write(arquivo.toPath(),
                String.join("\n\n", blocos)
                        .getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    /** v62: linha bruta da tela, so em memoria para
     *  classificar/extrair. Nunca vai direto pra fila/log. */
    private void adicionarBruta(CharSequence texto,
            List<String> linhas) {
        if (texto == null) return;
        String linha = texto.toString().trim()
                .replaceAll("\\s+", " ");
        if (linha.isEmpty() || linha.length() > 500) return;
        if (!linhas.contains(linha)) linhas.add(linha);
    }

    private static final java.util.Set<String> UFS =
            new java.util.HashSet<>(java.util.Arrays.asList(
                    "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES",
                    "GO", "MA", "MT", "MS", "MG", "PA", "PB", "PR",
                    "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC",
                    "SP", "SE", "TO"));

    static String extrairLocalTrecho(String linha) {
        return extrairLocalTrecho(linha, false);
    }

    /** v62: trecho final "Bairro, Cidade - UF" de endereco
     *  completo — extrai o util e descarta rua/numero.
     *  Formatos da 99 ampliados (30/12, bairro vazio na rua):
     *  CEP/Brasil no fim, "Cidade/UF", UF minuscula, hifen no
     *  lugar da virgula ("123 - Centro - Campinas"), bairro
     *  com numero no nome ("Jardim 31 de Marco") e, so em tela
     *  de corrida ja classificada (contextoCorrida), a linha
     *  seca "Bairro, Cidade" sem endereco — texto livre fora
     *  de corrida continua fora (anti-lixo da v20). Nome de
     *  passageiro e endereco completo nunca saem daqui. */
    static String extrairLocalTrecho(String linha,
                                     boolean contextoCorrida) {
        String limpa = linha.trim()
                .replaceAll("[,\\s-]*\\d{5}-\\d{3}\\s*$", "")
                .replaceAll("(?i)[,\\s-]+brasil\\s*$", "")
                .trim();
        // Com UF: "Bairro, Cidade - UF", "Bairro, Cidade/UF",
        // "Bairro - Cidade/UF" (UF maiuscula ou minuscula).
        String[] padroesUf = {
            "([^,;|]{2,60}),\\s*([^,;|]{2,60})\\s*[-/]\\s*([A-Za-z]{2})\\b",
            "([^,;|]{2,60})\\s+-\\s+([^,;|]{2,60})/([A-Za-z]{2})\\b"};
        for (String padrao : padroesUf) {
            java.util.regex.Matcher m =
                    Pattern.compile(padrao).matcher(limpa);
            String achado = null;
            while (m.find()) {
                String bairro = m.group(1).trim()
                        .replaceAll("^.*[-•|]\\s*", "").trim();
                String cidade = m.group(2).trim();
                String uf = m.group(3).toUpperCase(Locale.ROOT);
                if (!UFS.contains(uf)
                        || !localPlausivel(bairro)
                        || !localPlausivel(cidade)) {
                    continue;
                }
                achado = bairro + ", " + cidade + " - " + uf;
            }
            if (achado != null) return achado;
        }
        // v75 (Marcus 28/12): endereco completo e usado no
        // processo e descartado em seguida. Card da 99 traz
        // endereco sem UF ("Rua X, 123 - Centro, Campinas" ou
        // "Rua X, 123, Centro, Campinas") e o bairro morria na
        // mascara. So de linha com cara de endereco (rua e/ou
        // numero) sai o trecho "Local: Bairro, Cidade" — o
        // prefixo marca pro parser Dart que veio de endereco,
        // nao de texto livre (anti-lixo da v20 preservado).
        // Rua/numero nunca saem daqui.
        boolean caraEndereco = RE_RUA.matcher(limpa).find()
                || limpa.matches(".*\\d.*")
                || limpa.toLowerCase().contains("s/n");
        if (caraEndereco || contextoCorrida) {
            java.util.regex.Matcher semUf = Pattern.compile(
                    "([^,;|]{2,40}),\\s*([^,;|]{2,40})$")
                    .matcher(limpa);
            if (semUf.find()) {
                String bairro = semUf.group(1).trim()
                        .replaceAll("^.*[-•|]\\s*", "").trim();
                String cidade = semUf.group(2).trim()
                        .replaceAll("\\s*[-•|].*$", "").trim();
                // Sem cara de endereco, so a linha seca inteira
                // "Bairro, Cidade" em tela de corrida entra;
                // linha longa com virgula continua fora.
                boolean linhaSeca = semUf.start() == 0
                        && limpa.length() <= 60;
                if ((caraEndereco || linhaSeca)
                        && localPlausivel(bairro)
                        && localPlausivel(cidade)) {
                    return "Local: " + bairro + ", " + cidade;
                }
            }
        }
        if (!caraEndereco) return null;
        // Hifen no lugar da virgula: "Rua X, 123 - Centro -
        // Campinas" (ultimos dois trechos sao bairro/cidade).
        String[] trechos = limpa.split("\\s+-\\s+");
        if (trechos.length >= 3) {
            String bairro = trechos[trechos.length - 2].trim()
                    .replaceAll("^.*,\\s*", "").trim();
            String cidade = trechos[trechos.length - 1].trim();
            if (localPlausivel(bairro) && localPlausivel(cidade)) {
                return "Local: " + bairro + ", " + cidade;
            }
        }
        // So bairro apos o numero: "Rua X, 123 - Centro".
        java.util.regex.Matcher soBairro = Pattern.compile(
                "\\d\\s*-\\s*([^,;|]{2,40})$").matcher(limpa);
        if (soBairro.find()) {
            String bairro = soBairro.group(1).trim();
            if (localPlausivel(bairro)) return "Local: " + bairro;
        }
        return null;
    }

    private static boolean localPlausivel(String trecho) {
        String t = trecho.trim();
        if (t.isEmpty() || t.split("\\s+").length > 5) return false;
        // Bairro com numero no nome entra ("Jardim 31 de
        // Marco"); numero de casa/CEP (3+ digitos seguidos ou
        // trecho comecando por numero) nao.
        if (!Character.isLetter(t.charAt(0))) return false;
        if (Pattern.compile("\\d{3,}").matcher(t).find()) {
            return false;
        }
        if (RE_RUA.matcher(t).find()) return false;
        // Palavra inteira: substring barraria bairro legitimo
        // ("Caminho das Arvores" contem "min").
        String l = " " + norm(t) + " ";
        return !l.contains(" aceitar ") && !l.contains(" cancelar ")
                && !l.contains(" corrida ") && !l.contains(" passageiro ")
                && !l.contains(" parada ") && !l.contains(" destino ")
                && !l.contains(" embarque ") && !l.contains(" min ")
                && !l.contains(" km ")
                // "Hoje, mais tarde" e data da tela, nao bairro
                // (print Marcus 30/12 11:53).
                && !l.contains(" hoje ") && !l.contains(" amanha ")
                && !l.contains(" ontem ") && !l.contains(" agora ")
                && !l.contains(" mais tarde ");
    }

    /** v62 mascara de SAIDA: o que vai pra fila/log/registro
     *  passa pelo filtro+mascara (adicionar) e ganha so o
     *  trecho bairro/cidade/UF extraido do endereco bruto.
     *  Nome/endereco completo morrem aqui, apos o uso. */
    private List<String> linhasParaSaida(List<String> brutas) {
        return linhasParaSaida(brutas, null);
    }

    /** [fase] ja classificada da tela: em tela de corrida
     *  (oferta/aceita/andamento/embarque/encerrada), a linha
     *  seca "Bairro, Cidade" sem endereco tambem e local —
     *  fora de corrida, texto livre continua fora (v20). */
    private List<String> linhasParaSaida(List<String> brutas,
                                         String fase) {
        List<String> saida = new ArrayList<>();
        boolean ocr = brutas.contains("Valor lido da tela");
        if (ocr) saida.add("Valor lido da tela");
        boolean contextoCorrida = fase != null
                && !"sem-fase".equals(fase)
                && !"ignorada".equals(fase)
                && !"espera".equals(fase)
                && !"andamento-fraco".equals(fase);
        for (String l : brutas) {
            if ("Valor lido da tela".equals(l)) continue;
            // Marcadores estruturais tecnicos atravessam a
            // mascara (sem dado pessoal, sao a proveniencia).
            if (MARCADOR_OCR_CONFERIR.equals(l)
                    || "Lista de corridas sem texto exposto".equals(l)
                    || "Card Uber sem texto exposto".equals(l)
                    || "Card desenhado sem texto exposto"
                            .equals(l)) {
                if (!saida.contains(l)) saida.add(l);
                continue;
            }
            adicionar(l, saida, ocr);
            String local = extrairLocalTrecho(l, contextoCorrida);
            if (local != null && !saida.contains(local)) {
                saida.add(local);
            }
        }
        return saida;
    }

    // ---- Localizacao precisa do leitor (opt-in) ----
    // Captura PONTUAL, so com monitoramento ligado + opt-in +
    // permissao precisa, e so no momento do embarque, da
    // parada ou do desembarque. Le a ultima posicao conhecida
    // fresca (a Uber/99 ja usam GPS na corrida; nao ligamos
    // rastreio nosso, nao ha background fora da leitura) e
    // converte com o Geocoder do Android (gratuito, no
    // aparelho). Sai daqui so "Embarque/Parada/Destino:
    // Bairro, Cidade - UF" pra fila; a coordenada vive numa
    // variavel local e nunca e gravada, logada ou enviada.
    // Posicao velha/imprecisa ou Geocoder sem bairro = nada
    // (nao inventa bairro), e recusar a permissao nao quebra
    // o leitor: os bairros seguem vindo da tela.
    private final java.util.Map<String, Long>
            ultimaCapturaBairroMs = new java.util.HashMap<>();

    /** Papel do bairro nesta tela, ou null fora dos momentos
     *  de captura. Encerrada revisitada ("ultima viagem" na
     *  tela inicial, ja longe do destino) NAO captura. */
    static String papelLocalizacao(List<String> linhas,
                                   String fase) {
        List<String> n = new ArrayList<>();
        for (String l : linhas) n.add(norm(l));
        if (contem(n, new String[]{
                "chegou a parada", "chegou na parada",
                "chegou ao local da parada", "confirmar parada",
                "aguardando na parada", "parada concluida"})) {
            return "parada";
        }
        if (contem(n, new String[]{
                "cheguei", "aguardando passageiro",
                "aguardando o passageiro", "aguardando usuario",
                "aguardando o usuario", "confirmar embarque",
                "chegou ao local", "embarcando passageiro",
                "encontro com "})) {
            return "embarque";
        }
        if ("encerrada".equals(fase) && contem(n, new String[]{
                "voce ganhou", "como foi a viagem",
                "corrida finalizada", "viagem finalizada",
                "corrida concluida", "viagem concluida",
                "corrida encerrada", "viagem encerrada",
                "avalie o passageiro", "obrigado por dirigir"})) {
            return "destino";
        }
        return null;
    }

    private static final java.util.Map<String, String> UF_POR_NOME =
            new java.util.HashMap<>();
    static {
        String[][] ufs = {
            {"acre", "AC"}, {"alagoas", "AL"}, {"amapa", "AP"},
            {"amazonas", "AM"}, {"bahia", "BA"}, {"ceara", "CE"},
            {"distrito federal", "DF"}, {"espirito santo", "ES"},
            {"goias", "GO"}, {"maranhao", "MA"},
            {"mato grosso", "MT"}, {"mato grosso do sul", "MS"},
            {"minas gerais", "MG"}, {"para", "PA"},
            {"paraiba", "PB"}, {"parana", "PR"},
            {"pernambuco", "PE"}, {"piaui", "PI"},
            {"rio de janeiro", "RJ"},
            {"rio grande do norte", "RN"},
            {"rio grande do sul", "RS"}, {"rondonia", "RO"},
            {"roraima", "RR"}, {"santa catarina", "SC"},
            {"sao paulo", "SP"}, {"sergipe", "SE"},
            {"tocantins", "TO"}};
        for (String[] uf : ufs) UF_POR_NOME.put(uf[0], uf[1]);
    }

    /** Linha rotulada do bairro atual, ou null. Nunca lanca. */
    private String capturarBairroAtual(String papel, long quando) {
        try {
            if (papel == null
                    || !localizacaoPrecisaLigada(this)
                    || !monitoramentoLigado(this)
                    || checkSelfPermission(
                            Manifest.permission.ACCESS_FINE_LOCATION)
                            != PackageManager.PERMISSION_GRANTED) {
                return null;
            }
            Long ultima = ultimaCapturaBairroMs.get(papel);
            if (ultima != null && quando - ultima < 90000) {
                return null;
            }
            LocationManager lm = (LocationManager)
                    getSystemService(Context.LOCATION_SERVICE);
            if (lm == null) return null;
            Location melhor = null;
            for (String provedor : new String[]{
                    LocationManager.GPS_PROVIDER,
                    LocationManager.NETWORK_PROVIDER,
                    LocationManager.PASSIVE_PROVIDER}) {
                try {
                    Location l = lm.getLastKnownLocation(provedor);
                    if (l == null) continue;
                    long idade = quando - l.getTime();
                    if (idade < 0 || idade > 180000) continue;
                    if (l.hasAccuracy() && l.getAccuracy() > 150f) {
                        continue;
                    }
                    if (melhor == null
                            || l.getTime() > melhor.getTime()) {
                        melhor = l;
                    }
                } catch (Exception ignored) {
                }
            }
            if (melhor == null) return null;
            ultimaCapturaBairroMs.put(papel, quando);
            List<Address> enderecos = new Geocoder(
                    this, Locale.forLanguageTag("pt-BR"))
                    .getFromLocation(melhor.getLatitude(),
                            melhor.getLongitude(), 1);
            // Coordenada morre aqui: so bairro/cidade/UF saem.
            if (enderecos == null || enderecos.isEmpty()) {
                return null;
            }
            Address a = enderecos.get(0);
            String bairro = a.getSubLocality();
            String cidade = a.getLocality();
            if (bairro == null || cidade == null
                    || !localPlausivel(bairro.trim())
                    || !localPlausivel(cidade.trim())) {
                return null;
            }
            String uf = a.getAdminArea() == null ? ""
                    : UF_POR_NOME.getOrDefault(
                            norm(a.getAdminArea()), "");
            String rotulo = "embarque".equals(papel) ? "Embarque"
                    : "parada".equals(papel) ? "Parada" : "Destino";
            return rotulo + ": " + bairro.trim() + ", "
                    + cidade.trim()
                    + (uf.isEmpty() ? "" : " - " + uf);
        } catch (Exception e) {
            return null;
        }
    }

    private void adicionar(CharSequence texto, List<String> linhas) {
        adicionar(texto, linhas, false);
    }

    /** v59: no OCR, parcial monetario ("R$" solto, "18,50" sem
     *  simbolo, "RS 18,50") nao pode cair no filtro de
     *  interesse — era assim que o valor do card sumia antes
     *  do parser. Privacidade igual: rua/nome continuam fora. */
    /** v61: linha composta com valor/km/min ("R$ 37,08,
     *  16.6 km Comfort", card real Uber 26/12 07:53) nao pode
     *  cair no filtro anti-endereco: ", 16" casava com numero
     *  de endereco e a oferta inteira virava sem-fase. Mesmo
     *  padrao de furo ja mordeu em "hoje", banner e degradado:
     *  filtro de privacidade nao decide sobre linha monetaria;
     *  ele mascara o trecho pessoal e preserva o sinal. */
    private static boolean linhaComSinalCorrida(String linha) {
        return RE_VALOR.matcher(linha).find()
                || RE_KM.matcher(linha).find()
                || Pattern.compile("(?i)\\d+\\s*min\\b")
                        .matcher(linha).find();
    }

    /** Remove trecho de rua/numero de linha composta,
     *  preservando valor/km/min e categoria. Sem sinal, o
     *  chamador descarta a linha inteira como antes. */
    private static String sanitizarComposta(String linha) {
        String saida = linha;
        // Endereco antes do sinal: corta ate o sinal.
        Matcher sinal = Pattern.compile(
                "(?i)(r\\s*(?:\\$|§|s|5)\\s*\\d|\\d+(?:[.,]\\d+)?\\s*(?:km|min)\\b)")
                .matcher(saida);
        if (RE_RUA.matcher(saida).find() && sinal.find()
                && sinal.start() > 0) {
            saida = saida.substring(sinal.start()).trim();
        }
        // Endereco depois do sinal: corta a partir da rua.
        Matcher rua = Pattern.compile(
                "(?i)\\b(rua|avenida|av\\.|rodovia|estrada|alameda|travessa)\\b")
                .matcher(saida);
        if (rua.find() && rua.start() > 0
                && linhaComSinalCorrida(saida.substring(0, rua.start()))) {
            saida = saida.substring(0, rua.start())
                    .replaceAll("[\\s,•|\\-]+$", "").trim();
        }
        // Rotulo com endereco ("Embarque: Rua X, 2 min"):
        // fica so o sinal, sem rotulo nem endereco.
        if (Pattern.compile(
                "(?i)^(saida|embarque|destino|coleta|entrega)\\s*:")
                .matcher(saida).find()) {
            Matcher s2 = Pattern.compile(
                    "(?i)(r\\s*(?:\\$|§|s|5)\\s*\\d.*|\\d+(?:[.,]\\d+)?\\s*(?:km|min)\\b.*)")
                    .matcher(saida);
            if (s2.find()) saida = s2.group(1).trim();
        }
        return saida;
    }

    private void adicionar(CharSequence texto, List<String> linhas,
                           boolean ocr) {
        if (texto == null) return;
        String linha = texto.toString().trim().replaceAll("\\s+", " ");
        if (linha.isEmpty()) return;
        boolean sinalCorrida = linhaComSinalCorrida(linha);
        if (linha.length() > 140) {
            // v61 auditoria: no composto longo com valor/km
            // nao some inteiro; janela em torno do sinal.
            if (!sinalCorrida) return;
            Matcher sinal = Pattern.compile(
                    "(?i)(r\\s*(?:\\$|§|s|5)\\s*\\d|\\d+(?:[.,]\\d+)?\\s*(?:km|min)\\b)")
                    .matcher(linha);
            if (!sinal.find()) return;
            int ini = Math.max(0, sinal.start() - 40);
            int fim = Math.min(linha.length(), sinal.start() + 100);
            linha = linha.substring(ini, fim).trim();
            sinalCorrida = linhaComSinalCorrida(linha);
        }
        // v21 PRIVACIDADE: "Destino de <nome>" e afins sao
        // mascarados AQUI, na origem — o nome nunca entra na
        // fila, no log nem em qualquer exibicao. v61: tambem
        // "Encontro com <nome>" (Uber); sufixo com km/min/R$
        // sobrevive a mascara.
        linha = linha.replaceAll(
                "(?i)^(destino|embarque|coleta|entrega)\\s+de\\s+"
                + ".+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)",
                "$1 de [nome]");
        linha = linha.replaceAll(
                "(?i)^(encontro)\\s+com\\s+"
                + ".+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)",
                "$1 com [nome]");
        linha = linha.replaceAll(
                "(?i)(compartilhad[oa] com)\\s+.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)",
                "$1 [nome]");
        linha = linha.replaceAll(
                "(?i)^passageiro\\s*:\\s*.+?(?=\\s*[•|]\\s*(?:\\d|R\\$)|$)",
                "Passageiro: [nome]");
        sinalCorrida = linhaComSinalCorrida(linha);
        // Privacidade: endereco completo e nome nunca sao gravados.
        // v28: abreviacao (R./Rod.), rotulo de saida com endereco e
        // padrao "rua, bairro, cidade" (2+ virgulas) tambem caem;
        // so "Bairro, Cidade - UF" validado fica.
        // v61: linha com R$/km/min e isenta da queda — o trecho
        // de endereco e sanitizado e o sinal fica.
        boolean localValidado = linha.matches("^[^,]+,\\s*[^,]+ - [A-Z]{2}$");
        long virgulas = linha.chars().filter(c -> c == ',').count();
        String ln = norm(linha);
        // v68 (feedback 16:39): endereco OCR "<logradouro>,
        // s/n - <bairro>" escapava da mascara — sem prefixo
        // de rua e "parada" no nome casava palavra de
        // interesse. s/n apos virgula e endereco.
        boolean pareceEndereco = RE_RUA.matcher(linha).find()
                || RE_NUMERO_ENDERECO.matcher(linha).find()
                || Pattern.compile("(?i),\\s*s/n\\b")
                        .matcher(linha).find()
                || (virgulas >= 2 && !ln.contains("r$")
                        && !ln.contains("km") && !ln.contains("min"));
        if (!localValidado && pareceEndereco) {
            if (!sinalCorrida) return;
            linha = sanitizarComposta(linha);
            if (linha.isEmpty() || !linhaComSinalCorrida(linha)) return;
            // Sanitizada ainda com rua/numero solto nao entra:
            // privacidade vence sinal parcial.
            if (RE_RUA.matcher(linha).find()
                    || Pattern.compile(",\\s+\\d{1,6}\\s*$")
                            .matcher(linha).find()) return;
            localValidado = linha.matches("^[^,]+,\\s*[^,]+ - [A-Z]{2}$");
        }
        if (!RE_INTERESSE.matcher(linha).find()) {
            boolean parcialMonetario = ocr
                    && (RE_SIMBOLO_SOLTO.matcher(linha).matches()
                        || RE_DECIMAL_SOLTO.matcher(linha).matches());
            boolean possivelLocal = localValidado;
            if (!possivelLocal && !parcialMonetario) return;
        }
        if (RE_NOME.matcher(linha).matches()
                && !RE_INTERESSE.matcher(linha).find()) return;
        if (!linhas.contains(linha)) linhas.add(linha);
    }

    private static String norm(String s) {
        return s.toLowerCase(Locale.getDefault())
                .replaceAll("[áàâã]", "a").replaceAll("[éê]", "e")
                .replaceAll("[í]", "i").replaceAll("[óôõ]", "o")
                .replaceAll("[ú]", "u").replace("ç", "c").trim();
    }

    private static boolean contem(List<String> linhasNorm, String[] chaves) {
        for (String l : linhasNorm) {
            for (String c : chaves) if (l.contains(c)) return true;
        }
        return false;
    }

    private static final Pattern RE_MIN =
            Pattern.compile("(?i)\\d+\\s*min\\b");
    private static final Pattern RE_MIN_KM = Pattern.compile(
            "(?i)(\\d+\\s*min\\b.*\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b)"
            + "|\\d+(?:[.,]\\d+)?\\s*km\\b(?!\\s*/\\s*h\\b).*\\d+\\s*min\\b)");

    static boolean temAceitar(List<String> linhas) {
        // Fonte unica do vocabulario (DetectorOferta, A3):
        // "Aceitar Comfort"/"Aceitar - R$" e botao de oferta
        // aqui, na fase e no farejo; "Aceitar dinheiro"
        // (preferencias) nao e em nenhum dos tres.
        return DetectorOferta.temBotaoAceitar(linhas);
    }

    /** v56: sinal de card alem do botao — valor, "N min (M km)",
     *  R$/km ou categoria. Espelho do Dart (ehCard). */
    static boolean sinalDeCard(List<String> linhas) {
        if (maiorValor(linhas) > 0) return true;
        boolean temMin = false, temKm = false;
        for (String l : linhas) {
            String n = norm(l);
            if ((n.contains("/km") || n.contains("por km"))
                    && n.contains("r$")) return true;
            if (RE_MIN_KM.matcher(l).find()) return true;
            if (RE_MIN.matcher(l).find()) temMin = true;
            if (RE_KM.matcher(l).find()) temKm = true;
        }
        if (temMin && temKm) return true;
        return !categoriaDaTela(linhas).isEmpty();
    }

    /** v62 mapa de cards (oficial 99): exclusiva 99 NAO tem
     *  botao Aceitar — tocar no cartao aceita, recusar e o X.
     *  Sinal sem botao: valor + "por km" + tempo/km colado
     *  ("5Min (2,5km)"). Aceite confirma na fase seguinte. */
    static boolean temMinKm(List<String> linhas) {
        boolean min = false, km = false;
        for (String l : linhas) {
            if (RE_MIN_KM.matcher(l).find()) return true;
            if (RE_MIN.matcher(l).find()) min = true;
            if (RE_KM.matcher(l).find()) km = true;
        }
        return min && km;
    }

    static boolean card99SemBotao(List<String> linhas) {
        return RegrasV3.ehCard99SemBotao(linhas);
    }

    /** v66: discriminador de card sem botao — selo
     *  Exclusivo/Radar, R$/km, padrao colado "N min (M km)",
     *  agendada/lista. Espelho do Dart. */
    static boolean discriminadorCard(List<String> linhas) {
        for (String l : linhas) {
            String n = norm(l);
            if ((n.contains("/km") || n.contains("por km"))
                    && n.contains("r$")) return true;
            if (RE_MIN_KM.matcher(l).find()) return true;
            if (n.contains("exclusivo")
                    || n.contains("radar de viagens")
                    || n.contains("opcoes de corridas")
                    || n.contains("toque para selecionar")
                    || n.contains("lista de corridas sem texto")
                    || n.contains("valor lido da tela")
                    || n.contains("nova solicitacao")
                    || n.contains("solicitacao de corrida")
                    || n.contains("viagem encontrada")
                    || n.contains("corrida encontrada")
                    || n.contains("solicitacao de agendamento")
                    || n.contains("solicitacao de reserva")
                    || n.contains("corridas agendadas")
                    || n.contains("fique online ate")
                    || n.contains("uber reserve")) {
                return true;
            }
        }
        return false;
    }

    /** v66: valor da secao ultima viagem/voce ganhou — o
     *  primeiro R$ DEPOIS do rotulo, nunca o total do dia que
     *  vem antes dele na tela (R$ 82,23 total x R$ 28,95
     *  ultima viagem, feedback 13:58). Espelho do Dart. */
    static double valorSecaoUltimaViagem(List<String> linhas) {
        // Motor V3 (ids 16/17/18): tela de missao/bonus nunca
        // fornece valor de corrida, mesmo contendo "voce ganhou".
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) return 0;
        boolean secao = false;
        for (String l : linhas) {
            String n = norm(l);
            if (n.contains("ultima viagem")
                    || n.contains("ultima corrida")
                    || n.contains("voce ganhou")
                    || n.contains("ganhos da viagem")
                    || n.contains("ganhos da corrida")
                    || n.contains("total da viagem")) {
                secao = true;
            } else if (n.contains("ganhos do dia")
                    || n.contains("total do dia")
                    || n.contains("ganhos de hoje")
                    || n.contains("total de hoje")
                    || n.contains("atualizando ganhos")
                    || n.contains("viagens concluidas")) {
                secao = false;
            }
            if (!secao) continue;
            java.util.regex.Matcher m = RE_VALOR.matcher(l);
            while (m.find()) {
                String depois = l.substring(m.end())
                        .trim().toLowerCase();
                if (LeitorDecisoes.ehSufixoTaxa(depois)) continue;
                if (RegrasV3.tokenValorExcluido(l, m.start(),
                        m.end())) continue;
                double v = parseValor(m.group(1));
                if (v > 0 && v <= RegrasV3.VALOR_MAX_ENCERRADA) {
                    return v;
                }
            }
        }
        return 0;
    }

    /** Tipo da oferta SO com prova positiva (v90 +
     *  reauditoria GPT 30/12): exclusiva exige o selo
     *  "Exclusivo" explicito com valor e tempo/km do card.
     *  Botao Aceitar NAO prova exclusiva (tambem aparece em
     *  outros fluxos/telas) e card99SemBotao NAO prova
     *  exclusiva (valor+por-km+tempo/km prova card, nao que
     *  ele e unico — lista cujo OCR perdeu o Escolher tem a
     *  mesma forma). Os dois sao "desconhecida": nao dispensam
     *  margem no casamento nem alimentam snapshot/notificacao
     *  de exclusiva. */
    static String tipoOferta(List<String> linhas) {
        List<String> n = new ArrayList<>();
        for (String l : linhas) n.add(norm(l));
        // v61: agendada e tipo proprio, separado de
        // exclusiva/radar/lista.
        for (String l : n) {
            if (l.contains("solicitacao de agendamento")
                    || l.contains("nova solicitacao de agendamento")
                    || l.contains("solicitacao de reserva")
                    || l.contains("corridas agendadas")
                    || l.contains("corrida agendada")
                    || l.contains("fique online ate")
                    || l.contains("uber reserve")
                    || l.matches("^aceitar\\s*[•|\\-]\\s*r\\$.*")) {
                return "agendada";
            }
        }
        for (String l : n) {
            if (l.contains("card uber sem texto exposto")
                    || l.contains(
                            "card desenhado sem texto exposto")) {
                return "estrutural";
            }
        }
        for (String l : n) {
            if (l.equals("selecionar")
                    || l.contains("radar de viagens")) {
                return "radar";
            }
        }
        for (String l : n) {
            if (l.equals("escolher") || l.startsWith("escolher ")
                    || l.contains("opcoes de corridas")
                    || l.contains("toque para selecionar")
                    || l.contains("lista de corridas sem texto")) {
                return "lista";
            }
        }
        for (String l : n) {
            // Selo explicito da 99; "exclusivo" solto sem
            // valor/min-km nao prova card (banner/menu).
            if ((l.equals("exclusivo")
                    || l.startsWith("exclusivo "))
                    && maiorValor(linhas) > 0
                    && temMinKm(linhas)) {
                return "exclusiva";
            }
        }
        return "desconhecida";
    }

    /** v56 assinatura estavel da aparicao: contagem regressiva
     *  ("0:12", "12 s", numero solto) nao muda a assinatura —
     *  mesmo card nao recaptura; card novo (valor/km/destino
     *  diferentes) muda e captura. */
    static String assinaturaCard(String pacote, List<String> linhas) {
        return assinaturaCard(pacote, linhas, null);
    }

    /** v61: lista 99 tem linhas identicas entre aparicoes
     *  (so o marcador estrutural) — bounds da janela entram
     *  na assinatura quando conhecidos. */
    static String assinaturaCard(String pacote, List<String> linhas,
                                 Rect bounds) {
        StringBuilder b = new StringBuilder(pacote);
        if (bounds != null) {
            b.append("|b=").append(bounds.left).append(',')
                    .append(bounds.top).append(',')
                    .append(bounds.width()).append('x')
                    .append(bounds.height());
        }
        for (String l : linhas) {
            // v62 mapa de cards: contagem regressiva (barra
            // amarela 99 / preenchimento do botao Uber) muda
            // a foto a cada instante — fora da assinatura.
            String n = norm(l)
                    .replaceAll("\\b\\d{1,2}:\\d{2}\\b", "")
                    .replaceAll("\\b\\d+\\s*(s|seg|segundos)\\b", "")
                    .replaceAll("\\b(expira|restam?|faltam?)\\s*(em\\s*)?\\d*\\b", "")
                    .trim();
            if (n.isEmpty() || n.matches("\\d+")) continue;
            b.append('|').append(n);
        }
        // v62: assinatura e hash — texto bruto (nome/
        // endereco) nao fica retido em campo do servico.
        return Integer.toHexString(b.toString().hashCode())
                + "-" + b.length();
    }

    /**
     * Classificacao VIVA com o olho do app dono (Imediato 1
     * + parcial 4): missao rebaixa oferta/encerrada;
     * cancelada/encerrada/aceita/andamento do olho vencem
     * oferta legada; oferta do olho com sinal promove
     * sem-fase/andamento-fraco. Sem sinal do olho, a fase
     * legada continua (fallback declarado, nao dois olhos
     * falsos). Unico dono: evento, enfileirarInterno e
     * prioridade da fila usam ESTA fase, nunca faseDaTela
     * crua divergente da identidade resolvida no evento.
     */
    static String classificarFaseComOlho(String pacote,
            List<String> linhas) {
        String fase = faseDaTela(linhas);
        OlhosV3.LeituraOlho olho = OlhosV3.avaliar(pacote,
                linhas, temMinKm(linhas),
                !categoriaDaTela(linhas).isEmpty(),
                maiorValor(linhas), linhas.isEmpty());
        if ("ignorada".equals(olho.fase)
                && ("oferta".equals(fase)
                        || "encerrada".equals(fase))) {
            return "ignorada";
        }
        if (("cancelada".equals(olho.fase)
                || "encerrada".equals(olho.fase)
                || "aceita".equals(olho.fase)
                || "andamento".equals(olho.fase))
                && !"espera".equals(fase)
                && !"embarque".equals(fase)) {
            return olho.fase;
        }
        if ("oferta".equals(olho.fase) && olho.sinalCard
                && ("sem-fase".equals(fase)
                        || "andamento-fraco".equals(fase))) {
            return "oferta";
        }
        return fase;
    }

    /** "oferta"|"aceita"|"andamento"|"encerrada"|"cancelada"|"sem-fase"|"ignorada". */
    static String faseDaTela(List<String> linhas) {
        List<String> n = new ArrayList<>();
        for (String l : linhas) n.add(norm(l));
        boolean aceitar = false, recusar = false, selecionar = false;
        for (String l : n) {
            // Fonte unica (DetectorOferta, A3): o mesmo
            // vocabulario do farejo e de temAceitar.
            if (DetectorOferta.ehBotaoAceitar(l)) aceitar = true;
            if (l.equals("recusar") || l.startsWith("recusar ")) recusar = true;
            // Radar de Viagens ("Selecionar") e lista 99
            // ("Escolher"): primeiro card, nao aceite.
            if (DetectorOferta.ehBotaoSelecionar(l)) {
                selecionar = true;
            }
        }
        // Motor novo 31/12: OCR com valor plausivel + km/tempo
        // sem discriminador pousa como candidato conferir
        // (marcador tecnico nosso, pos-OCR); fase oferta para
        // nao cair na amostra sem-fase da fila nem sumir.
        if (linhas.contains(MARCADOR_OCR_CONFERIR)) {
            return "oferta";
        }
        // v28: retorno a espera (menu 99 real) fecha corrida aberta
        // no parser Dart; aqui so entra na fila, sem aviso visual.
        if (contem(n, new String[]{"preferencias de solicitacoes"})
                && contem(n, new String[]{"definir meu destino"})
                && contem(n, new String[]{"status da solicitacao"})) {
            return "espera";
        }
        // Motor V3 (ids 16/17/18): missao/bonus/parabens/X de Y
        // viagens NUNCA e encerrada de corrida, mesmo com
        // "voce ganhou". Card de oferta com botao+min/km nao cai.
        if (RegrasV3.ehTelaMissaoOuPromocao(linhas)) {
            return "ignorada";
        }
        // Imediato 5: cancelada e desfecho proprio, antes
        // de oferta/aceita. Taxa de cancelamento com valor
        // e encerrada com taxa (ganho), nao cancelada seca.
        // Historico/ultima viagem com linha cancelada antiga
        // nao e desfecho da corrida aberta.
        if (contem(n, FASE_CANCELADA)
                && !contem(n, new String[]{
                        "taxa de cancelamento"})
                && !contem(n, new String[]{
                        "historico", "viagens anteriores",
                        "corridas anteriores"})) {
            return "cancelada";
        }
        if (contem(n, new String[]{"taxa de cancelamento"})
                && contem(n, FASE_CANCELADA)) {
            return "encerrada";
        }
        // v55 (rua 25/12 20:00): "Ultima viagem R$ X" na tela
        // inicial vem junto do carrossel "Tendencias de ganhos"
        // — encerramento forte vence a tela ignorada, senao o
        // valor real da ultima corrida nunca entra na fila.
        if (contem(n, new String[]{"ultima viagem", "ultima corrida",
                "voce ganhou", "como foi a viagem"})) {
            return "encerrada";
        }
        // v68 (feedback 16:39, campanha 99): tela "Ganho
        // Garantido" traz "Detalhes da corrida" + valores das
        // fases e virava encerrada. Campanha nao e fase.
        if (contem(n, new String[]{"ganho garantido",
                "proxima fase", "taxa de finalizacao"})) {
            return "ignorada";
        }
        if (contem(n, TELA_IGNORADA)) return "ignorada";
        if (RegrasV3.ehTelaIgnoradaSemBotao(n,
                aceitar || selecionar)) {
            return "ignorada";
        }
        // v62 tela inteira bruta: preferencias/filtros com
        // interruptor "Aceitar dinheiro" nao e oferta.
        if (contem(n, new String[]{"filtros de viagem"})
                || (contem(n, new String[]{"preferencias"})
                        && contem(n, new String[]{
                                "aceitar dinheiro"}))) {
            return "sem-fase";
        }
        // v66 (feedback 26/12 13:58): embarque/andamento Uber
        // mostra TOTAL DO DIA no topo + min/km de navegacao —
        // "Encontro com <nome>", "Aguardando o usuario",
        // "Destino de <nome>", "Solicitacoes pausadas" viravam
        // oferta exclusiva com o total como valor. Sem botao
        // Aceitar, essas telas sao aceite/andamento, nunca
        // oferta. ("encontro com [nome]" literal nao casava o
        // nome real; prefixo casa.)
        if (!aceitar && !selecionar) {
            for (String l : n) {
                if (l.startsWith("encontro com ")
                        || l.contains("aguardando o usuario")
                        || l.contains("aguardando usuario")
                        || l.contains("solicitacoes pausadas")
                        || l.contains(
                                "interromper novas solicitacoes")) {
                    return "aceita";
                }
                if (l.startsWith("destino de ")) {
                    return "andamento";
                }
            }
        }
        // v56: card azul Uber / card individual 99 so tem
        // "Aceitar" (recusa e o X). Aceitar + sinal de card ja
        // e oferta; card sozinho nunca vira corrida (parser
        // Dart so confirma no aceite).
        if ((aceitar && recusar)
                || (aceitar && sinalDeCard(linhas))
                // v62 arquitetura (Marcus 09:29): escrever
                // tudo que a arvore expoe, sem portao de
                // fase — candidato guardado; aceite extrai o
                // util. v66: sem botao exige discriminador de
                // card (selo/R$/km/padrao colado/agendada);
                // valor+min+km soltos sao total do dia +
                // navegacao.
                || (maiorValor(linhas) > 0 && sinalDeCard(linhas)
                        && temMinKm(linhas)
                        && discriminadorCard(linhas)
                        && !contem(n, FASE_ACEITA)
                        && !contem(n, FASE_ANDAMENTO)
                        && !contem(n, FASE_ENCERRADA))
                // v62: 99 exclusiva sem botao (toque no cartao).
                || card99SemBotao(linhas)
                || selecionar
                || contem(n, new String[]{"nova solicitacao",
                        "solicitacao de corrida",
                        "viagem encontrada", "corrida encontrada",
                        "radar de viagens",
                        // v42: lista real da 99.
                        "opcoes de corridas",
                        "toque para selecionar",
                        // v43: container Flutter sem texto.
                        "lista de corridas sem texto",
                        "card uber sem texto exposto",
                        "card desenhado sem texto exposto",
                        // v44: card lido por captura + OCR.
                        "valor lido da tela",
                        // v61/v62: card agendado (reserva/aba
                        // 99/notificacao real 08:31).
                        "solicitacao de agendamento",
                        "nova solicitacao de agendamento",
                        "solicitacao de reserva",
                        "corridas agendadas",
                        "fique online ate",
                        "uber reserve"})) {
            return "oferta";
        }
        if (contem(n, FASE_ENCERRADA)) return "encerrada";
        if (contem(n, FASE_ANDAMENTO)) return "andamento";
        for (String l : n) {
            if (l.startsWith("destino de ")) return "andamento";
        }
        for (String l : n) {
            if (l.equals("finalizar") || l.equals("encerrar")) {
                return "andamento";
            }
        }
        if (contem(n, FASE_ACEITA)) return "aceita";
        // v27: sinal fraco de corrida ativa (km/h, aviso de
        // gravacao). Entra na fila e o parser Dart decide: so
        // atualiza registro aberto, nunca cria sozinho. Sem
        // aviso visual proprio.
        if (contem(n, new String[]{"km/h", "a gravacao inicia",
                "pode gravar por seguranca",
                "gravacao por seguranca"})) {
            return "andamento-fraco";
        }
        // v43: "Cheguei" e embarque da corrida ja aceita, nao
        // aceite novo — fase propria no log/fila.
        for (String l : n) {
            if (l.equals("cheguei") || l.startsWith("cheguei ")
                    || l.contains("embarcando passageiro")
                    || l.startsWith("encontro com ")
                    || l.contains("chegue antes de")) {
                return "embarque";
            }
        }
        for (String l : n) {
            if (l.equals("iniciar")
                    || l.startsWith("iniciar uber")
                    || l.startsWith("iniciar comfort")
                    || l.startsWith("iniciar 99")) {
                return "aceita";
            }
        }
        return "sem-fase";
    }

    private static double maiorValor(List<String> linhas) {
        // Motor V3: fonte unica (RegrasV3) com filtro de
        // missao e exclusoes de parcela por token (tarifa base,
        // parada, espera, R$/km, +R$) sem matar card dinamico.
        return RegrasV3.maiorValorPrincipal(linhas);
    }


    /** v59: "1.234,56" | "18,50" | "18.50" (ponto decimal do
     *  OCR) | "18" -> double; 0 se nao parsear. */
    static double parseValor(String bruto) {
        try {
            String t = bruto.trim();
            if (t.contains(",")) {
                t = t.replace(".", "").replace(",", ".");
            }
            return Double.parseDouble(t);
        } catch (Exception e) {
            return 0;
        }
    }

    private static double maiorKm(List<String> linhas) {
        double maior = 0;
        for (String l : linhas) {
            Matcher m = RE_KM.matcher(l);
            while (m.find()) {
                // v27: "32 km/h" e velocidade, nao distancia.
                if (l.substring(m.end()).startsWith("/h")) continue;
                try {
                    double v = Double.parseDouble(
                            m.group(1).replace(",", "."));
                    if (v > 0 && v <= 500 && v > maior) maior = v;
                } catch (Exception ignored) {
                }
            }
        }
        return maior;
    }

    private static String categoriaDaTela(List<String> linhas) {
        // Vocabulario da fonte unica RegrasV3 (paridade);
        // ordem = prioridade de exibicao.
        String[][] mapa = {
                {"99plus", "99Plus"}, {"99 plus", "99Plus"},
                {"tipo de corrida plus", "99Plus"},
                {"99pop", "99Pop"}, {"99 pop", "99Pop"},
                {"tipo de corrida pop", "99Pop"},
                {"comfort", "Comfort"},
                {"uberx", "UberX"}, {"uber x", "UberX"},
                {"black", "Black"}, {"entrega", "Entrega"}
        };
        for (String l : linhas) {
            String n = norm(l);
            for (String[] par : mapa) {
                boolean conhecida = RegrasV3.contemQualquer(n,
                        RegrasV3.CATEGORIAS_UBER)
                        || RegrasV3.contemQualquer(n,
                                RegrasV3.CATEGORIAS_99);
                if (conhecida && n.contains(par[0])) {
                    return par[1];
                }
            }
        }
        return "";
    }

    private static String brl(double v) {
        return String.format(Locale.forLanguageTag("pt-BR"),
                "R$ %.2f", v).replace(".", ",");
    }

    private final java.util.Map<String, Long> ultimoEnfileirado =
            new java.util.HashMap<>();

    // v42: fila lida/escrita sob a mesma trava do drenar
    // atomico (LeituraCorridaChannel) — evento nao some entre
    // drenar e limpar.
    static final Object TRAVA_FILA = new Object();

    private void enfileirar(String pacote, List<String> linhas, long quando) {
        enfileirar(pacote, linhas, quando, null, null, null);
    }

    private void enfileirar(String pacote, List<String> linhas,
            long quando, String captureId, String tipoOferta,
            String origemCaptura) {
        // Fila assincrona/OCR que pousa depois do desligar
        // nao anota nem notifica (30/12/2026).
        if (!monitoramentoLigado(this)) return;
        synchronized (TRAVA_FILA) {
            enfileirarInterno(pacote, linhas, quando, captureId,
                    tipoOferta, origemCaptura);
        }
    }

    private int prioridadeEventoFila(JSONObject evento) {
        JSONArray textos = evento.optJSONArray("textos");
        List<String> linhas = new ArrayList<>();
        if (textos != null) {
            for (int i = 0; i < textos.length(); i++) {
                String texto = textos.optString(i, "");
                if (!texto.isEmpty()) linhas.add(texto);
            }
        }
        // Mesma fase com olho do enfileirarInterno (parcial
        // 4): prioridade nao diverge da classificacao viva.
        String fase = classificarFaseComOlho(
                evento.optString("pacote", ""), linhas);
        if ("andamento".equals(fase)) return 1;
        if ("oferta".equals(fase) || "aceita".equals(fase)
                || "embarque".equals(fase) || "encerrada".equals(fase)
                || "cancelada".equals(fase)
                || "espera".equals(fase)) return 2;
        return 0;
    }

    private void enfileirarInterno(String pacote, List<String> linhas,
                                   long quando, String captureId,
                                   String tipoOfertaPayload,
                                   String origemCaptura) {
        // v39: varias janelas x eventos repetidos nao podem
        // inundar a fila (300) e expulsar o aceite antes de o
        // app abrir. Mesma tela/fase em 8s entra uma vez.
        // v60 cronometro (Marcus 26/12 07:18): andamento e so
        // confirmacao — na fila entra no maximo 1 por minuto
        // por app. Oferta/aceite/embarque/encerrada sempre
        // entram (janelas do embarque e dos ~7 min finais,
        // quando a oferta encadeada aparece). O servico de
        // acessibilidade nao "dorme" de verdade: eventos
        // continuam chegando e a arvore e coletada; a economia
        // real e fila/parser/log/notificacao, nao a coleta.
        // Parcial 4: fase classificada COM o olho do app
        // dono (a mesma do evento que resolveu a identidade),
        // nunca faseDaTela crua — dedupe/amostra/snapshot/
        // contagem/log nao divergem da classificacao viva.
        String faseAtual = classificarFaseComOlho(pacote,
                linhas);
        // v72 (item B): aceite/fase forte entre capturas marca
        // aparicao nova — proximo card fotografa mesmo com
        // assinatura igual (lista 99 sem texto).
        if ("aceita".equals(faseAtual) || "andamento".equals(faseAtual)
                || "encerrada".equals(faseAtual)
                || "cancelada".equals(faseAtual)
                || "espera".equals(faseAtual)) {
            marcarFaseForteDesdeCaptura(pacote);
        }
        // v75 (Marcus 28/12): snapshot do card ao enfileirar a
        // oferta — o aviso de aceite usa valor/km DO CARD, sem
        // trabalho duplicado e sem ler valor da tela do aceite
        // (que normalmente nao mostra valor). So oferta
        // exclusiva: radar/lista nao sao aceite e o card da
        // lista pode nao ser o escolhido; agendada e compromisso
        // futuro. Sem PII: valor, km, categoria, quandoMs, app.
        // OCR atrasado tambem passa aqui (quando = hora do card)
        // e pode corrigir um aviso ja postado sem valor.
        // Notificacao so de projecao aprovada: exclusiva
        // provada (selo) + captureId vinculado e ainda aberto.
        // Desconhecida/estrutural/lista/radar nunca alimentam
        // o snapshot do aviso.
        if ("oferta".equals(faseAtual)
                && !linhas.contains(MARCADOR_OCR_CONFERIR)
                && "exclusiva".equals(tipoOferta(linhas))
                && captureId != null && !captureId.isEmpty()
                && motivoDescarteCaptura(captureId, pacote)
                        == null) {
            salvarSnapshotCard(pacote, linhas, quando, captureId);
        }
        // v65 fonte unica de verdade: conta a oferta onde o
        // log registra o card (aqui), por tipo, 1x por
        // aparicao. Arvore sem valor -> OCR com valor da
        // mesma aparicao (mesmo pacote/tipo em 10 s) nao
        // conta duas vezes; valor diferente conta de novo.
        if ("oferta".equals(faseAtual)) {
            String tipoContado = linhas.contains(
                    MARCADOR_OCR_CONFERIR)
                    ? "desconhecida" : tipoOferta(linhas);
            double valorContado = maiorValor(linhas);
            String assinaturaContada = assinaturaCard(pacote, linhas);
            boolean mesmaAparicao =
                    assinaturaContada.equals(ultimaAssinaturaContada)
                    || (pacote.equals(ultimoPacoteContado)
                            && tipoContado.equals(ultimoTipoContado)
                            && quando - ultimaContagemOfertaMs
                                    < SILENCIO_NOVA_APARICAO_MS
                            && (ultimoValorContado <= 0
                                    || valorContado <= 0
                                    || Math.abs(ultimoValorContado
                                            - valorContado) < 0.01));
            if (!mesmaAparicao) {
                carregarContadores();
                contOfertaVista++;
                if ("agendada".equals(tipoContado)) {
                    contOfertaAgendada++;
                } else if ("radar".equals(tipoContado)) {
                    contOfertaRadar++;
                } else if ("lista".equals(tipoContado)) {
                    contOfertaLista++;
                } else if ("estrutural".equals(tipoContado)
                        || "desconhecida".equals(tipoContado)) {
                    // Candidato sem tipo provado: conta como
                    // vista, sem inflar exclusiva.
                    if ("desconhecida".equals(tipoContado)) {
                        TaxonomiaFalha.registrar(this, "CLS",
                                pacote, linhas.contains(
                                        "Valor lido da tela"),
                                "tipo-oferta-desconhecida",
                                assinaturaContada);
                    }
                } else {
                    contOfertaExclusiva++;
                }
                if (valorContado > 0
                        && !linhas.contains("Valor lido da tela")) {
                    contOfertaArvore++;
                }
                ultimaAssinaturaContada = assinaturaContada;
                ultimoTipoContado = tipoContado;
                ultimoPacoteContado = pacote;
                ultimoValorContado = valorContado;
                ultimaContagemOfertaMs = quando;
                flushContadores(true);
            } else if (valorContado > 0) {
                ultimoValorContado = valorContado;
            }
        }
        // v62 arquitetura: escrita continua sem portao de
        // fase — sem-fase/ignorada tambem sao escritas
        // (saida mascarada), amostradas 1/min por app pra
        // continuar leve; parser decide e descarta.
        String chaveAmostraPendente = null;
        if ("andamento".equals(faseAtual)
                || "andamento-fraco".equals(faseAtual)
                || "sem-fase".equals(faseAtual)
                || "ignorada".equals(faseAtual)) {
            chaveAmostraPendente = pacote + "|" + faseAtual;
            Long ultimo = ultimoAndamentoFilaMs.get(chaveAmostraPendente);
            if (ultimo != null && quando - ultimo < 60000) return;
        }
        // v62: classificacao/extracao acima usaram a tela
        // bruta; daqui pra frente (fila/log/aviso) so saida
        // mascarada — sensivel descartado apos o uso.
        List<String> saida = linhasParaSaida(linhas, faseAtual);
        // Localizacao precisa opt-in: bairro do embarque/
        // parada/desembarque entra rotulado na mesma fila;
        // desligada ou sem permissao, nada muda.
        String bairroAtual = capturarBairroAtual(
                papelLocalizacao(linhas, faseAtual), quando);
        if (bairroAtual != null && !saida.contains(bairroAtual)) {
            saida.add(bairroAtual);
        }
        String chaveDedupe = pacote + "|" + faseAtual + "|"
                + (captureId == null ? "" : captureId) + "|"
                + saida.hashCode();
        Long ultimo = ultimoEnfileirado.get(chaveDedupe);
        if (ultimo != null && quando - ultimo < 8000) {
            // v61: desfecho da encerrada-forte no log mascarado
            // (so app/valor) — dedupe nao some em silencio.
            if ("encerrada".equals(faseAtual)
                    && valorSecaoUltimaViagem(linhas) > 0) {
                registrarLogMascarado("encerrada-forte ("
                        + appCurto(pacote) + ") "
                        + brl(valorSecaoUltimaViagem(linhas))
                        + ": dedupe-8s, ja enfileirada");
            }
            return;
        }
        // A deduplicação só precisa reter chaves durante a janela de 8 s.
        // Sem poda, cada tela inédita acrescentava uma entrada permanente
        // ao serviço, mesmo depois de a chave deixar de ter utilidade.
        java.util.Iterator<java.util.Map.Entry<String, Long>> it =
                ultimoEnfileirado.entrySet().iterator();
        while (it.hasNext()) {
            if (quando - it.next().getValue() >= 8000) it.remove();
        }
        if (ultimoEnfileirado.size() >= 512) {
            String maisAntiga = null;
            long menorTimestamp = Long.MAX_VALUE;
            for (java.util.Map.Entry<String, Long> entrada
                    : ultimoEnfileirado.entrySet()) {
                if (entrada.getValue() < menorTimestamp) {
                    menorTimestamp = entrada.getValue();
                    maisAntiga = entrada.getKey();
                }
            }
            if (maisAntiga != null) ultimoEnfileirado.remove(maisAntiga);
        }
        SharedPreferences prefs =
                getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String sufixoEncerradaForte = "";
        try {
            // Mesma fase com olho ja classificada acima.
            String fase = faseAtual;
            JSONArray fila = new JSONArray(
                    prefs.getString(KEY_FILA, "[]"));
            // v40: o primeiro card (oferta) entra na fila como
            // pendente — valor/km/tempo/destino vem dele; so o
            // aceite/fase seguinte confirma corrida no parser
            // Dart, card recusado/expirado e descartado la.
            // v62: escrita continua; parser Dart guarda
            // candidato e descarta o que nao for aceito.
            if (true) { // v62: sem portao de fase na escrita
                JSONObject evento = new JSONObject();
                // ID estavel durante a vida do evento na fila:
                // timestamp/pacote/textos nao distinguem duas
                // ocorrencias identicas recebidas em paralelo.
                evento.put("id", java.util.UUID.randomUUID().toString());
                evento.put("quando", quando);
                evento.put("pacote", pacote);
                // Fase classificada pelo proprio servico, usando o contexto
                // do app dono. Dart nao deve inferir aceite pelo texto cru.
                evento.put("fase", fase);
                evento.put("textos", new JSONArray(saida));
                // Integridade: captureId nascido antes do OCR
                // propagado no payload. cycleId NAO vai daqui:
                // o ciclo real nasce no Dart (retrato) e volta
                // pelo canal para vincular a imagem de feedback;
                // captureId disfarcado de cycleId era identidade
                // inventada (reauditoria GPT 30/12).
                // tipoOferta e o classificado com prova positiva
                // (desconhecida sem prova).
                if (captureId != null && !captureId.isEmpty()) {
                    evento.put("captureId", captureId);
                    // Origem declarada da identidade cunhada
                    // (parcial 3): card provado x intencao-
                    // aceite x encerrada-sem-card viaja no
                    // payload Java->Dart; Dart nao adivinha.
                    // Captura desconhecida neste processo nao
                    // declara origem (campo ausente = legado).
                    Captura capturaPayload = capturaPorId(
                            captureId);
                    if (capturaPayload != null
                            && capturaPayload.origemIdentidade
                                    != null
                            && !capturaPayload.origemIdentidade
                                    .isEmpty()) {
                        evento.put("origemIdentidade",
                                capturaPayload
                                        .origemIdentidade);
                    }
                    if (capturaPayload != null
                            && "card".equals(
                                    capturaPayload.origemIdentidade)
                            && capturaPayload.appearanceId != null
                            && !capturaPayload.appearanceId.isEmpty()) {
                        evento.put("appearanceId",
                                capturaPayload.appearanceId);
                    }
                }
                if (tipoOfertaPayload != null
                        && !tipoOfertaPayload.isEmpty()) {
                    evento.put("tipoOferta", tipoOfertaPayload);
                }
                if (origemCaptura != null
                        && !origemCaptura.isEmpty()) {
                    evento.put("origemCaptura", origemCaptura);
                }
                fila.put(evento);
                if ("encerrada".equals(fase)
                        && valorSecaoUltimaViagem(linhas) > 0) {
                    // Gravado junto com a fila abaixo via log:
                    // marca no resumo mascarado o desfecho.
                    // v66: valor da secao, nao o total do dia.
                    sufixoEncerradaForte = " || encerrada-forte "
                            + brl(valorSecaoUltimaViagem(linhas))
                            + " enfileirada";
                }
                // Fila limitada: guarda os 300 eventos mais recentes.
                // Descarte por capacidade precisa ficar visivel no log:
                // sem isso, o motorista/a auditoria nao distinguem
                // ausencia de captura de perda por saturacao da fila.
                int descartadosFracos = 0;
                int descartadosAndamento = 0;
                int descartadosFortes = 0;
                while (fila.length() > 300) {
                    // Primeiro expulsa a captura mais antiga sem fase
                    // reconhecida/fraca. Oferta, aceite, embarque,
                    // andamento e encerramento são preservados enquanto
                    // houver qualquer evento de baixa prioridade.
                    int menorPrioridade = Integer.MAX_VALUE;
                    int indiceRemover = 0;
                    for (int i = 0; i < fila.length(); i++) {
                        JSONObject candidato = fila.optJSONObject(i);
                        int prioridade = candidato == null
                                ? 0 : prioridadeEventoFila(candidato);
                        if (prioridade < menorPrioridade) {
                            menorPrioridade = prioridade;
                            indiceRemover = i;
                            if (prioridade == 0) break;
                        }
                    }
                    fila.remove(indiceRemover);
                    if (menorPrioridade == 0) {
                        descartadosFracos++;
                    } else if (menorPrioridade == 1) {
                        descartadosAndamento++;
                    } else {
                        // Só perde oferta/aceite/embarque/espera/fim
                        // quando não resta evento de prioridade inferior.
                        descartadosFortes++;
                    }
                }
                if (descartadosFracos > 0) {
                    sufixoEncerradaForte += " || fila-capacidade-descartou-fraco="
                            + descartadosFracos;
                }
                if (descartadosAndamento > 0) {
                    sufixoEncerradaForte += " || fila-capacidade-descartou-andamento="
                            + descartadosAndamento;
                }
                if (descartadosFortes > 0) {
                    sufixoEncerradaForte += " || fila-capacidade-descartou-forte="
                            + descartadosFortes;
                }
            }
            String carimbo = new SimpleDateFormat(
                    "dd/MM HH:mm:ss", Locale.getDefault())
                    .format(new Date(quando));
            // v19: log com veredito — da pra ver se a tela foi
            // reconhecida, era oferta ou nao casou com nenhuma fase.
            // v42: captura do card visivel no log mascarado
            // (so valor/km, sem nome/endereco) pra conferir.
            // v43: sufixo montado antes e protegido do corte de
            // 600 — em tela com muitas linhas ele caia fora.
            String sufixoCard = "";
            if ("oferta".equals(fase)) {
                double v = maiorValor(linhas);
                double km = maiorKm(linhas);
                boolean lidoTela = linhas.contains(
                        "Valor lido da tela");
                sufixoCard = " || card " + tipoOferta(linhas) + " "
                        + (lidoTela ? "lido da tela" : "capturado")
                        + (v > 0 ? " " + brl(v)
                                : lidoTela
                                        ? " sem valor reconhecido"
                                        : " sem valor exposto")
                        + (km > 0 ? ", " + String.format(
                                Locale.forLanguageTag("pt-BR"),
                                "%.1f km", km).replace(".", ",") : "");
            }
            // Nota/selos nao entram no log (comparacao so).
            List<String> saidaLog = new ArrayList<>();
            for (String l : saida) {
                String nl = norm(l);
                if (l.contains("★") || nl.contains("verificado")) {
                    continue;
                }
                saidaLog.add(l);
            }
            String resumo = MarcaVersao.etiqueta(this) + " "
                    + carimbo + " " + pacote + " [" + fase + "] ("
                    + saidaLog.size() + " linhas): "
                    + String.join(" | ", saidaLog);
            sufixoCard += sufixoEncerradaForte;
            int teto = 600 - sufixoCard.length();
            if (resumo.length() > teto) {
                resumo = resumo.substring(0, Math.max(0, teto));
            }
            resumo += sufixoCard;
            // A fila e a fonte de verdade para reprocessamento.
            // apply() retorna antes da gravacao em disco; se o processo
            // morrer logo depois, o callback pode desaparecer. commit()
            // torna a entrada duravel antes de notificar/seguir.
            if (!prefs.edit()
                    .putString(KEY_FILA, fila.toString())
                    .commit()) {
                throw new IllegalStateException(
                        "Nao foi possivel persistir a fila de leitura");
            }
            // Só marca as assinaturas como enfileiradas depois do commit.
            // Se a gravação falhar, uma captura repetida precisa poder tentar
            // novamente em vez de ser bloqueada pelo dedupe/amostrador.
            ultimoEnfileirado.put(chaveDedupe, quando);
            if (chaveAmostraPendente != null) {
                ultimoAndamentoFilaMs.put(chaveAmostraPendente, quando);
            }
            // v71: log mascarado 36 mil caracteres com poda
            // prioritaria e truncamento declarado.
            CapacidadeDiagnostico.anexarLog(this, resumo);
            avisarSeCorrida(pacote, saida, fase, quando);
            // Persistente fresca, com throttle (repostar a cada
            // evento pesava na thread do servico).
            if (quando - ultimaPersistenteMs >= 30000) {
                ultimaPersistenteMs = quando;
                NotificacoesLeitor.mostrarPersistente(this);
            }
        } catch (Throwable e) {
            registrarErro(e);
        }
    }

    // ---- v75 aviso "corrida anotada" + reauditoria 30/12:
    // uma dona, uma identidade, uma notificacao por corrida --
    // Identidade = app + captureId do snapshot aprovado (card
    // exclusiva provada por selo). Sem snapshot aprovado nao
    // projeta: sem identidade de relogio, sem aviso sem card,
    // sem decisao de tempo/categoria em quem projeta.
    // NOTA p/ frente Dart: decidirAvisoAnotada
    // (lib/services/leitura_filas.dart) era espelho da regra
    // antiga e precisa acompanhar esta na integracao.
    // Janela da projecao aprovada (card -> aceite), decidida
    // em snapshotAprovado/LeitorDecisoes, nao em quem projeta.
    static final long JANELA_CARD_AVISO_MS = 10 * 60 * 1000L;

    /** Conta linhas distintas com distancia, evitando que
     *  texto repetido em pai/filho da arvore simule duas pernas. */
    private static int quantidadeLinhasComKm(List<String> linhas) {
        Set<String> encontradas = new HashSet<>();
        for (String linha : linhas) {
            Matcher m = RE_KM.matcher(linha);
            if (m.find() && !linha.substring(m.end()).startsWith("/h")) {
                encontradas.add(norm(linha));
            }
        }
        return encontradas.size();
    }

    /** Conta estimativas de tempo em linhas distintas; uma perna
     *  so nao prova que ida e viagem foram coletadas. */
    private static int quantidadeLinhasComTempo(List<String> linhas) {
        Pattern reMin = Pattern.compile("(?i)\\d+\\s*min\\b");
        Set<String> encontradas = new HashSet<>();
        for (String linha : linhas) {
            if (reMin.matcher(linha).find()) encontradas.add(norm(linha));
        }
        return encontradas.size();
    }

    /** Km do card: soma das ate duas pernas distintas (ida +
     *  destino), como o parser Dart; perna repetida nao dobra.
     *  Limitacao declarada: ida == destino em km colapsa numa
     *  perna so no snapshot; o registro Dart continua mandando. */
    private static double kmDoCard(List<String> linhas) {
        java.util.List<Double> pernas = new java.util.ArrayList<>();
        for (String l : linhas) {
            Matcher m = RE_KM.matcher(l);
            while (m.find()) {
                if (l.substring(m.end()).startsWith("/h")) continue;
                try {
                    double v = Double.parseDouble(
                            m.group(1).replace(",", "."));
                    if (v <= 0 || v > 500) continue;
                    boolean repetida = false;
                    for (double p : pernas) {
                        if (Math.abs(p - v) < 0.05) repetida = true;
                    }
                    if (!repetida && pernas.size() < 2) pernas.add(v);
                } catch (Exception ignored) {
                }
            }
        }
        double soma = 0;
        for (double p : pernas) soma += p;
        return soma;
    }

    /** Tempo total do card (ida + viagem): soma os dois
     *  primeiros "N min" plausíveis, como o parser Dart sem
     *  contexto. Um só = ele mesmo. Zero = sem tempo no card. */
    private static int tempoTotalDoCard(List<String> linhas) {
        java.util.List<Integer> tempos = new java.util.ArrayList<>();
        Pattern reMin = Pattern.compile("(?i)(\\d+)\\s*min\\b");
        for (String l : linhas) {
            Matcher m = reMin.matcher(l);
            while (m.find() && tempos.size() < 2) {
                try {
                    int v = Integer.parseInt(m.group(1));
                    if (v > 0 && v <= 360) tempos.add(v);
                } catch (Exception ignored) {
                }
            }
        }
        int soma = 0;
        for (int v : tempos) soma += v;
        return soma;
    }

    private void salvarSnapshotCard(String pacote,
            List<String> linhas, long quando, String captureId) {
        String app = appCurto(pacote);
        double valor = maiorValor(linhas);
        double km = kmDoCard(linhas);
        int tempoTotal = tempoTotalDoCard(linhas);
        String categoria = categoriaDaTela(linhas);
        SharedPreferences prefs = getSharedPreferences(
                PREFS, Context.MODE_PRIVATE);
        long snapQuando = prefs.getLong(
                "aviso_card_quando_ms_" + app, 0);
        double snapValor = prefs.getFloat(
                "aviso_card_valor_" + app, 0);
        double snapKm = prefs.getFloat(
                "aviso_card_km_" + app, 0);
        String snapCategoria = prefs.getString(
                "aviso_card_categoria_" + app, "");
        String snapCaptureId = prefs.getString(
                "aviso_card_capture_id_" + app, "");
        // Mesma aparicao = mesmo captureId. Valor/categoria
        // parecidos de outra captura nao fundem projecoes.
        boolean mesmaAparicao = captureId != null
                && captureId.equals(snapCaptureId)
                && snapQuando > 0;
        long quandoEfetivo = mesmaAparicao ? snapQuando : quando;
        SharedPreferences.Editor ed = prefs.edit()
                .putString("aviso_card_capture_id_" + app,
                        captureId)
                .putLong("aviso_card_quando_ms_" + app, quandoEfetivo);
        // Valor/km/categoria so enriquecem: captura posterior
        // sem valor nao apaga o que o card ja mostrou.
        if (valor > 0 || !mesmaAparicao) {
            ed.putFloat("aviso_card_valor_" + app, (float) valor);
        }
        if (km > 0 || !mesmaAparicao) {
            ed.putFloat("aviso_card_km_" + app, (float) km);
        }
        if (tempoTotal > 0 || !mesmaAparicao) {
            ed.putInt("aviso_card_tempo_" + app, tempoTotal);
        }
        if (!categoria.isEmpty() || !mesmaAparicao) {
            ed.putString("aviso_card_categoria_" + app, categoria);
        }
        ed.apply();
        // Semáforo opcional (módulo isolado/removível): só
        // recebe valor/km já lidos do card, somente leitura.
        SemaforoBolinha.aoVerCard(this,
                valor > 0 ? valor : (mesmaAparicao ? snapValor : 0),
                km > 0 ? km : (mesmaAparicao ? snapKm : 0));
        // OCR atrasado: aviso ja postado sem valor e o card
        // pousa depois — atualiza o MESMO id uma unica vez, em
        // silencio (onlyAlertOnce), com valor/km do card.
        if (valor > 0) corrigirAvisoSemValor(app, quandoEfetivo,
                    captureId, pacote);
    }

    private void corrigirAvisoSemValor(String app, long cardQuandoMs,
            String captureId, String pacote) {
        SharedPreferences prefs = getSharedPreferences(
                PREFS, Context.MODE_PRIVATE);
        if (!prefs.getBoolean("aviso_sem_valor_" + app, false)
                || prefs.getBoolean("aviso_corrigido_" + app, false)) {
            return;
        }
        // Correcao so da captura vinculada ao aviso: mesmo
        // captureId do aceite, ou captura marcada pelo aceite
        // (OCR pousou depois do aviso sem valor).
        String avisoCaptureId = prefs.getString(
                "aviso_capture_id_" + app, "");
        Captura capturaCorrecao = capturaPorId(captureId);
        boolean vinculada = captureId != null
                && (captureId.equals(avisoCaptureId)
                        || (capturaCorrecao != null
                                && capturaCorrecao.aceiteMs > 0));
        long aceiteMs = prefs.getLong("aviso_aceita_ms_" + app, 0);
        // Correcao so projeta o estado aprovado com identidade:
        // vinculo captureId<->aviso + snapshot aprovado no
        // instante do aceite. Sem decisao independente de
        // tempo/categoria aqui — janela e fechamento moram na
        // projecao aprovada (snapshotAprovado/LeitorDecisoes).
        java.util.Set<String> decisoesDart = prefs.getStringSet(
                "decisao_dart_aviso", null);
        boolean dartAprovou = decisoesDart != null
                && captureId != null
                && decisoesDart.contains(captureId);
        if (!vinculada || aceiteMs <= 0 || !dartAprovou
                || !snapshotAprovado(captureId, pacote, aceiteMs)) {
            return;
        }
        double valor = prefs.getFloat("aviso_card_valor_" + app, 0);
        double km = prefs.getFloat("aviso_card_km_" + app, 0);
        String categoria = prefs.getString(
                "aviso_card_categoria_" + app, "");
        String texto = textoAviso(app,
                categoria == null ? "" : categoria, valor, km);
        if (!NotificacoesLeitor.mostrarAnotada(
                this, "Corrida anotada", texto)) {
            return; // bloqueada: nao consome a correcao
        }
        prefs.edit()
                .putBoolean("aviso_sem_valor_" + app, false)
                .putBoolean("aviso_corrigido_" + app, true)
                .putString("aviso_id_" + app,
                        app + "|" + captureId)
                .putString("aviso_capture_id_" + app, captureId)
                // Snapshot consumido: nao vaza pra proxima corrida.
                .remove("aviso_card_quando_ms_" + app)
                .remove("aviso_card_valor_" + app)
                .remove("aviso_card_km_" + app)
                    .remove("aviso_card_tempo_" + app)
                .remove("aviso_card_categoria_" + app)
                .remove("aviso_card_capture_id_" + app)
                .apply();
        registrarLogMascarado("aviso corrigido pelo card (" + app
                + ") " + brl(valor));
    }

    private static String textoAviso(String app, String categoria,
            double valor, double km) {
        StringBuilder texto = new StringBuilder(app);
        if (categoria != null && !categoria.isEmpty()) {
            texto.append(" ").append(categoria);
        }
        if (valor > 0) {
            texto.append(" \u2022 ").append(brl(valor));
        } else {
            // Honesto: o valor nasce no card; sem card capturado
            // nao ha promessa de valor no fim.
            texto.append(" \u2022 valor do card n\u00e3o capturado"
                    + " \u2014 conferir");
        }
        if (km > 0) {
            texto.append(" \u2022 ").append(String.format(
                    Locale.forLanguageTag("pt-BR"), "%.1f km", km)
                    .replace(".", ","));
            if (valor > 0) {
                texto.append(" \u2022 ").append(brl(valor / km))
                        .append("/km");
            }
        }
        texto.append(" \u2022 em andamento");
        return texto.toString();
    }

    private String ultimoAvisoNaoProjetado = "";

    /** Notificacao SO projeta estado aprovado com identidade
     *  (reauditoria GPT 30/12): o snapshot do card exclusiva
     *  provada (selo), vinculado ao captureId e ainda aprovado
     *  no aceite. avisarSeCorrida nao decide compatibilidade
     *  por tempo nem categoria, nao inventa identidade pelo
     *  relogio e nao avisa "sem card" por heuristica da tela
     *  do aceite: sem snapshot aprovado, nao projeta nada —
     *  o registro continua sendo do parser Dart. Dedupe e a
     *  identidade (app+captureId): mesmo card nao renotifica,
     *  card novo aprovado (encadeada) notifica. */
    private void avisarSeCorrida(String pacote, List<String> linhas,
                                 String fase, long quando) {
        // Encerrada sem identidade nao projeta nem cancela o
        // estado aprovado de outra corrida (ganhos/ultima
        // viagem revisitados nao sao desfecho identificado).
        if (!"aceita".equals(fase) && !"embarque".equals(fase)) {
            return;
        }
        // Aceite de agendada e compromisso futuro, nao corrida
        // anotada — sem heads-up de corrida feita.
        for (String l : linhas) {
            String n = norm(l);
            if (n.contains("reserva aceita")
                    || n.contains("agendamento confirmado")
                    || n.contains("reserva confirmada")
                    || n.contains("reserva cancelada")
                    || n.contains("agendamento cancelado")) {
                return;
            }
        }
        String app = appCurto(pacote);
        SharedPreferences prefs = getSharedPreferences(
                PREFS, Context.MODE_PRIVATE);
        String snapCaptureId = prefs.getString(
                "aviso_card_capture_id_" + app, "");
        // Aceite provado marca SO a captura do snapshot.
        Captura snap = capturaPorId(snapCaptureId);
        if (snap != null && snap.aceiteMs == 0
                && quando >= snap.quandoMs) {
            snap.aceiteMs = quando;
        }
        // Item 12: nativo nao posta por decisao propria;
        // consome a decisao do motor Dart (captureId
        // aprovado via canal). Sem ela, aguarda o Dart —
        // que posta pelo mesmo id ao drenar a fila.
        java.util.Set<String> decisoesDart = prefs.getStringSet(
                "decisao_dart_aviso", null);
        boolean dartAprovou = decisoesDart != null
                && snapCaptureId != null
                && decisoesDart.contains(snapCaptureId);
        if (snapCaptureId == null || snapCaptureId.isEmpty()
                || !dartAprovou
                || !snapshotAprovado(snapCaptureId, pacote,
                        quando)) {
            String chave = app + "|" + fase + "|"
                    + (snapCaptureId == null
                            ? "" : snapCaptureId);
            if (!chave.equals(ultimoAvisoNaoProjetado)) {
                ultimoAvisoNaoProjetado = chave;
                registrarLogMascarado("aviso nao projetado ("
                        + app + "): sem decisao do motor Dart "
                        + "com identidade/aceite");
            }
            return;
        }
        String identidade = app + "|" + snapCaptureId;
        if (identidade.equals(prefs.getString(
                "aviso_id_" + app, ""))) {
            return; // mesma corrida: nao renotifica
        }
        // Valor/km/categoria/tempo DO SNAPSHOT aprovado, nunca
        // da tela do aceite.
        double valor = prefs.getFloat(
                "aviso_card_valor_" + app, 0);
        double km = prefs.getFloat("aviso_card_km_" + app, 0);
        String categoria = prefs.getString(
                "aviso_card_categoria_" + app, "");
        int tempoCard = prefs.getInt(
                "aviso_card_tempo_" + app, 0);
        String texto = textoAviso(app,
                categoria == null ? "" : categoria, valor, km);
        // Permissao/canal checados ANTES de consumir dedupe e
        // snapshot: postagem bloqueada nao consome o episodio.
        if (!NotificacoesLeitor.mostrarAnotada(
                this, "Corrida anotada", texto)) {
            registrarLogMascarado("aviso suprimido (" + app
                    + "): notificacao bloqueada");
            return;
        }
        prefs.edit()
                .putString("aviso_id_" + app, identidade)
                .putLong("aviso_aceita_ms_" + app, quando)
                .putString("aviso_fase_" + app, fase)
                .putBoolean("aviso_sem_valor_" + app, valor <= 0)
                .putBoolean("aviso_corrigido_" + app, false)
                .putString("aviso_capture_id_" + app,
                        snapCaptureId)
                // Snapshot consumido no aceite: nao reutiliza.
                .remove("aviso_card_quando_ms_" + app)
                .remove("aviso_card_valor_" + app)
                .remove("aviso_card_km_" + app)
                .remove("aviso_card_tempo_" + app)
                .remove("aviso_card_categoria_" + app)
                .remove("aviso_card_capture_id_" + app)
                .apply();
        // v77: cronometro do card agenda o despertar da tela
        // faltando 6 min pro fim previsto (uma vez por corrida,
        // pela mesma identidade projetada).
        if (tempoCard > 6) {
            DespertarTelaReceiver.agendar(this, app, identidade,
                    quando + tempoCard * 60000L);
        }
        registrarLogMascarado("aviso (" + app
                + ") fonte=snapshot-aprovado"
                + (valor > 0 ? " " + brl(valor) : ""));
    }

    // ---- v44 captura + OCR do card --------------------------
    // v56 mais rapido e focado (Marcus, 25/12 20:24): espera
    // da animacao 400 -> 180 ms (slide/fade do card assenta
    // em ~150-250 ms; 180 fotografa ja legivel sem perder
    // card de aceite rapido) e intervalo entre capturas
    // 10 s -> 3,5 s (duas ofertas seguidas cabem; OCR leva
    // centenas de ms e o teto anti-flood continua: mesma
    // aparicao, assinatura estavel sem contagem regressiva,
    // nao recaptura em 30 s).
    static final long ESPERA_CAPTURA_MS = 180;
    static final long INTERVALO_CAPTURA_MS = 3500;
    // Motor novo 31/12 (B2): estado da captura POR PACOTE -
    // Uber nao contamina 99 nem o contrario (gap, mesma
    // aparicao, fase forte e assinatura eram globais).
    private final java.util.Map<String, Long>
            ultimaCapturaMsPorPacote = new java.util.HashMap<>();
    private final java.util.Map<String, Long>
            ultimaOfertaVistaMsPorPacote =
            new java.util.HashMap<>();
    private final java.util.Map<String, String>
            ultimaAssinaturaCapturaPorPacote =
            new java.util.HashMap<>();
    // v72 (item B): mesma-aparicao so pula se a foto anterior
    // rendeu valor e nao houve fase forte (aceite/embarque/
    // encerrada/espera) entre as capturas - por pacote.
    private final java.util.Map<String, String>
            ultimaAssinaturaCapturaComValorPorPacote =
            new java.util.concurrent.ConcurrentHashMap<>();
    private final java.util.Map<String, Boolean>
            faseForteDesdeCapturaPorPacote =
            new java.util.concurrent.ConcurrentHashMap<>();
    private final java.util.Map<String, String>
            ultimaAssinaturaVistaPorPacote =
            new java.util.HashMap<>();
    private final java.util.Map<String, String>
            ultimoTipoOfertaPorPacote = new java.util.HashMap<>();

    private boolean faseForteDesdeCaptura(String pacote) {
        return Boolean.TRUE.equals(
                faseForteDesdeCapturaPorPacote.get(pacote));
    }

    private void marcarFaseForteDesdeCaptura(String pacote) {
        if (pacote != null) {
            faseForteDesdeCapturaPorPacote.put(pacote, true);
        }
    }
    private String ultimaAssinaturaContada = "";
    private String ultimoTipoContado = "";
    private String ultimoPacoteContado = "";
    private double ultimoValorContado = 0;
    private long ultimaContagemOfertaMs = 0;
    private final java.util.Map<String, String>
            ultimaChaveMotivoPorPacote = new java.util.HashMap<>();
    private long ultimoLogSemCapturaMs = 0;
    private TextRecognizer reconhecedor;

    // ---- Integridade da captura (v90) ----------------------
    // captureId de alta entropia (128 bits, SecureRandom)
    // nasce ANTES da foto/OCR, na aparicao do card, e viaja
    // em todo o caminho: foto -> OCR -> payload da fila ->
    // snapshot do aviso -> imagem de feedback. cycleId do
    // ciclo nasce no Dart e vincula a imagem pelo canal;
    // captureId nunca o substitui. OCR atrasado so pousa se
    // a captura dele
    // continua aberta e vinculada ao mesmo pacote/assinatura;
    // captura substituida, ciclo encerrado, expirada ou
    // consumida descarta o resultado (nunca casa por
    // proximidade temporal com outro ciclo).
    static final long VALIDADE_CAPTURA_MS = 30000;
    static final long GRACA_OCR_POS_ACEITE_MS = 15000;

    private static final class Captura {
        final String id;
        final String appearanceId;
        final String pacote;
        final String assinatura;
        final long quandoMs;
        final String tipoOferta;
        final boolean alternativa;
        volatile boolean aberta = true;
        volatile String motivoFechamento = "";
        volatile long aceiteMs = 0;
        // Imediatos 2-5: estado de ciclo da identidade.
        // consumidaOcr nao fecha nem remove a ativa: o
        // aceite seguinte ainda e desta captura.
        volatile boolean consumidaOcr = false;
        volatile long encerradaMs = 0;
        volatile long canceladaMs = 0;
        volatile String origemIdentidade = "card";
        volatile String chaveAlternativa = "";
        // Motor novo 31/12 (B1): contadores por captureId -
        // disparo x foto x OCR x pouso distinguiveis no
        // pacote de diagnostico, sem nome/endereco. Sem isso
        // "ocr=0 repetido" era invisivel (feedback 13).
        volatile int disparos = 0;
        volatile int fotos = 0;
        volatile int ocrs = 0;
        volatile String pouso = "";

        Captura(String id, String appearanceId, String pacote,
                String assinatura, long quandoMs,
                String tipoOferta, boolean alternativa) {
            this.id = id;
            this.appearanceId = appearanceId;
            this.pacote = pacote;
            this.assinatura = assinatura;
            this.quandoMs = quandoMs;
            this.tipoOferta = tipoOferta;
            this.alternativa = alternativa;
        }
    }

    private final Object travaCapturas = new Object();
    private final java.util.Map<String, Captura> capturas =
            new java.util.HashMap<>();
    private final java.util.Map<String, String>
            capturaAtivaPorPacote = new java.util.HashMap<>();
    // Ultima identidade de ciclo por pacote: sobrevive ao
    // fechamento (consumida-ocr/ciclo-encerrado) para o
    // desfecho seguinte resolver com prova de estado/idade,
    // sem fallback cego no executor.
    private final java.util.Map<String, String>
            ultimaIdentidadePorPacote = new java.util.HashMap<>();
    private final java.util.Map<String, Long>
            ultimaFotoEncerradaSuspeitaMs =
            new java.util.HashMap<>();
    private final java.util.Map<String, Long>
            falhaCapturaPorAssinatura = new java.util.HashMap<>();
    private final java.util.Map<String, String>
            ultimaFasePorPacote = new java.util.HashMap<>();
    private final java.util.Map<String, String>
            ultimaAssinaturaAlternativa = new java.util.HashMap<>();
    private final java.util.Map<String, Long>
            ultimaCapturaAlternativaMs = new java.util.HashMap<>();
    private final java.util.Map<String, Long>
            alternativaSemCardAteMs = new java.util.HashMap<>();

    private static String novoCaptureId() {
        byte[] bytes = new byte[16];
        new java.security.SecureRandom().nextBytes(bytes);
        StringBuilder b = new StringBuilder(32);
        for (byte v : bytes) {
            b.append(String.format(Locale.ROOT, "%02x", v));
        }
        return b.toString();
    }

    /** Identidade separada da sessão de captura, uma por aparição visual. */
    private static String novoAppearanceId(String captureId) {
        String appearanceId;
        do {
            appearanceId = novoCaptureId();
        } while (appearanceId.equals(captureId));
        return appearanceId;
    }

    /** Abre (ou reusa, mesma aparicao) a captura do card.
     *  Motor novo 31/12 (A4): captura e por APARICAO/janela
     *  (assinatura inclui bounds), nao por pacote - a
     *  segunda janela NAO mata a primeira; cada uma pousa
     *  ou descarta com o proprio captureId e motivo. A
     *  "ativa" do pacote e so a mais recente (aceite/
     *  snapshot); as outras expiram pela validade ou pelo
     *  fechamento do ciclo, nunca por substituicao. */
    private Captura abrirCaptura(String pacote,
            String assinatura, long quando, String tipoOferta,
            boolean alternativa) {
        synchronized (travaCapturas) {
            for (Captura c : capturas.values()) {
                if (LeitorDecisoes.capturaPodeSerReutilizada(
                        c.aberta, c.pacote.equals(pacote),
                        c.assinatura.equals(assinatura),
                        quando - c.quandoMs,
                        SILENCIO_NOVA_APARICAO_MS,
                        c.aceiteMs, c.encerradaMs, c.canceladaMs)) {
                    capturaAtivaPorPacote.put(pacote, c.id);
                    ultimaIdentidadePorPacote.put(pacote, c.id);
                    return c;
                }
            }
            String captureId = novoCaptureId();
            Captura nova = new Captura(
                    captureId, novoAppearanceId(captureId), pacote,
                    assinatura, quando,
                    tipoOferta == null ? "desconhecida"
                            : tipoOferta, alternativa);
            capturas.put(nova.id, nova);
            capturaAtivaPorPacote.put(pacote, nova.id);
            ultimaIdentidadePorPacote.put(pacote, nova.id);
            // Poda: fechadas velhas nao acumulam no servico.
            capturas.values().removeIf(c -> !c.aberta
                    && quando - c.quandoMs
                            > VALIDADE_CAPTURA_MS * 4);
            return nova;
        }
    }

    /** Resumo por captureId no log mascarado + prefs (ultimas
     *  20 linhas): disparo x foto x OCR x pouso, so app/hora/
     *  contadores/motivo - sem nome, endereco ou texto. E o
     *  que o pacote de diagnostico carrega para reconstruir
     *  a captura (feedback 13 nao permitia). Chamado FORA de
     *  travaCapturas (log usa TRAVA_FILA). */
    private void registrarResumoCaptura(Captura c) {
        if (c == null) return;
        synchronized (TRAVA_FILA) {
        try {
            String linha = "captura capture="
                    + c.id.substring(0, 8)
                    + " pkg=" + appCurto(c.pacote)
                    + " quando=" + c.quandoMs
                    + " tipo=" + c.tipoOferta
                    + " disparos=" + c.disparos
                    + " fotos=" + c.fotos
                    + " ocr=" + c.ocrs
                    + " pouso=" + (c.pouso.isEmpty()
                            ? (c.aberta ? "aberta"
                                    : c.motivoFechamento)
                            : c.pouso);
            registrarLogMascarado(linha);
            SharedPreferences prefs = getSharedPreferences(
                    PREFS, Context.MODE_PRIVATE);
            String anterior = prefs.getString(
                    KEY_CAPTURAS_RESUMO, "");
            java.util.List<String> linhas =
                    new java.util.ArrayList<>();
            if (!anterior.isEmpty()) {
                linhas.addAll(java.util.Arrays.asList(
                        anterior.split("\n")));
            }
            linhas.removeIf(l -> l.contains(
                    "capture=" + c.id.substring(0, 8)));
            linhas.add(linha);
            while (linhas.size() > 20) linhas.remove(0);
            prefs.edit().putString(KEY_CAPTURAS_RESUMO,
                    String.join("\n", linhas)).apply();
        } catch (Throwable ignored) {
        }
        }
    }

    private void fecharCapturaInterno(Captura c, String motivo) {
        if (c == null || !c.aberta) return;
        c.aberta = false;
        c.motivoFechamento = motivo;
        if (c.id.equals(capturaAtivaPorPacote.get(c.pacote))) {
            capturaAtivaPorPacote.remove(c.pacote);
        }
        // Identidade nao some com o fechamento: desfecho
        // seguinte resolve por estado/idade, nao por heranca
        // cega. Quem limpa e um card/aceite novo do pacote.
        ultimaIdentidadePorPacote.put(c.pacote, c.id);
    }

    /**
     * Resolve captureId de fase de ciclo NO EVENTO
     * (Imediatos 2-5). Regras:
     * - aceita/embarque: liga na captura ativa/ultima se
     *   tipo nao e radar/lista (selecionar/escolher nunca
     *   e aceite) e idade do card <= 10 min (agendada
     *   aceita pode ser compromisso: tipo agendada liga
     *   sem teto de idade curto, ate 24 h). Sem card:
     *   cunha intencao-aceite (identidade declarada, Dart
     *   cria pendente; valor nunca inventado).
     * - andamento: so liga em captura ja aceita (ou
     *   intencao); sem aceite provado, null (amostra).
     * - encerrada: liga em aceita/intencao, ou em card
     *   recente com valor de secao provado; sem card,
     *   cunha encerrada-sem-card. Encerrada repetida da
     *   mesma identidade ja encerrada ha > 2 min e
     *   consulta: null (nao ressuscita desfecho).
     * - cancelada: liga em aceita/agendada/card recente;
     *   sem identidade, null (cancelada orfa nao cria
     *   dinheiro nem registro).
     * - espera: liga em aceita (fecha ciclo); senao null.
     */
    private String resolverIdentidadeCiclo(String pacote,
            String fase, long quando, List<String> linhas) {
        if (fase == null || "sem-fase".equals(fase)
                || "ignorada".equals(fase)
                || "andamento-fraco".equals(fase)
                || "oferta".equals(fase)) {
            return null;
        }
        synchronized (travaCapturas) {
            String id = capturaAtivaPorPacote.get(pacote);
            Captura c = id == null ? null : capturas.get(id);
            if (c == null) {
                id = ultimaIdentidadePorPacote.get(pacote);
                c = id == null ? null : capturas.get(id);
            }
            boolean mesmaJanelaDesfecho = c != null
                    && ((c.encerradaMs > 0
                            && quando - c.encerradaMs <= 120000)
                            || (c.canceladaMs > 0
                                    && quando - c.canceladaMs
                                            <= 120000));
            if (c != null && !c.pacote.equals(pacote)) c = null;
            if ("aceita".equals(fase)
                    || "embarque".equals(fase)) {
                if (c != null && c.encerradaMs == 0
                        && c.canceladaMs == 0
                        && !"radar".equals(c.tipoOferta)
                        && !"lista".equals(c.tipoOferta)
                        && (c.aceiteMs > 0
                                || quando - c.quandoMs
                                        <= ("agendada".equals(
                                                c.tipoOferta)
                                                ? 24L * 3600000
                                                : 600000))) {
                    return c.id;
                }
                Captura intencao = new Captura(novoCaptureId(), "",
                        pacote, "intencao-aceite", quando,
                        "desconhecida", false);
                intencao.origemIdentidade = "intencao-aceite";
                intencao.aceiteMs = quando;
                capturas.put(intencao.id, intencao);
                capturaAtivaPorPacote.put(pacote, intencao.id);
                ultimaIdentidadePorPacote.put(pacote,
                        intencao.id);
                return intencao.id;
            }
            if ("andamento".equals(fase)) {
                return c != null && c.aceiteMs > 0
                        && c.encerradaMs == 0
                        && c.canceladaMs == 0 ? c.id : null;
            }
            if ("espera".equals(fase)) {
                return c != null && c.aceiteMs > 0
                        && c.encerradaMs == 0 ? c.id : null;
            }
            if ("cancelada".equals(fase)) {
                if (c == null) return null;
                if (c.canceladaMs > 0) {
                    return mesmaJanelaDesfecho ? c.id : null;
                }
                if (c.encerradaMs > 0) return null;
                boolean ligavel = c.aceiteMs > 0
                        || "agendada".equals(c.tipoOferta)
                        || quando - c.quandoMs <= 600000;
                return ligavel ? c.id : null;
            }
            if ("encerrada".equals(fase)) {
                if (c != null && c.canceladaMs > 0) return null;
                if (c != null && c.encerradaMs > 0) {
                    return mesmaJanelaDesfecho ? c.id : null;
                }
                // Parcial 4: card recente sem aceite so liga
                // com valor de secao provado (e nunca radar/
                // lista); sem prova, cunha encerrada-sem-card
                // declarada abaixo em vez de herdar o card.
                if (c != null && RegrasV3
                        .encerradaLigaCardRecente(c.aceiteMs,
                                quando - c.quandoMs,
                                valorSecaoUltimaViagem(linhas),
                                c.tipoOferta)) {
                    return c.id;
                }
                Captura semCard = new Captura(novoCaptureId(), "",
                        pacote, "encerrada-sem-card", quando,
                        "desconhecida", false);
                semCard.origemIdentidade = "encerrada-sem-card";
                capturas.put(semCard.id, semCard);
                capturaAtivaPorPacote.put(pacote, semCard.id);
                ultimaIdentidadePorPacote.put(pacote, semCard.id);
                return semCard.id;
            }
            return null;
        }
    }

    private void fecharCaptura(String captureId, String motivo) {
        if (captureId == null) return;
        synchronized (travaCapturas) {
            fecharCapturaInterno(capturas.get(captureId), motivo);
        }
    }

    /** Fase forte marca/fecha SOMENTE a captura resolvida
     *  no evento (Imediatos 2-5): encerrada/cancelada/
     *  espera encerram essa identidade; aceita/embarque
     *  abrem a graca do OCR atrasado vinculado. Card
     *  encadeado aberto de outra janela nao e fechado pelo
     *  desfecho da corrida anterior. */
    private void aoVerFaseForte(String pacote, String fase,
            long quando, String captureIdResolvido) {
        java.util.List<Captura> fechadas = new ArrayList<>();
        synchronized (travaCapturas) {
            Captura c = captureIdResolvido == null ? null
                    : capturas.get(captureIdResolvido);
            if (c == null || !c.pacote.equals(pacote)) return;
            if ("aceita".equals(fase)
                    || "embarque".equals(fase)) {
                if (c.aceiteMs == 0 && quando >= c.quandoMs) {
                    c.aceiteMs = quando;
                }
                capturaAtivaPorPacote.put(pacote, c.id);
                ultimaIdentidadePorPacote.put(pacote, c.id);
            } else if ("encerrada".equals(fase)
                    || "cancelada".equals(fase)
                    || "espera".equals(fase)) {
                if ("encerrada".equals(fase)
                        && c.encerradaMs == 0) {
                    c.encerradaMs = quando;
                }
                if ("cancelada".equals(fase)
                        && c.canceladaMs == 0) {
                    c.canceladaMs = quando;
                }
                if (c.aberta) {
                    fecharCapturaInterno(c,
                            "cancelada".equals(fase)
                                    ? "ciclo-cancelado"
                                    : "ciclo-encerrado");
                    if (c.pouso.isEmpty()) {
                        c.pouso = "descartado:"
                                + c.motivoFechamento;
                    }
                    fechadas.add(c);
                }
            }
        }
        for (Captura c : fechadas) registrarResumoCaptura(c);
    }

    private void fecharTodasCapturas(String motivo) {
        synchronized (travaCapturas) {
            for (Captura c : capturas.values()) {
                fecharCapturaInterno(c, motivo);
            }
        }
    }

    /** Captura ainda pode pousar? Null = pode; senao o
     *  motivo fechado do descarte. */
    private String motivoDescarteCaptura(String captureId,
            String pacote) {
        if (captureId == null || captureId.isEmpty()) {
            return "ocr-sem-capture-id";
        }
        synchronized (travaCapturas) {
            Captura c = capturas.get(captureId);
            if (c == null) return "ocr-captura-desconhecida";
            if (!c.pacote.equals(pacote)) {
                return "ocr-captura-outro-pacote";
            }
            if (c.consumidaOcr) {
                return "ocr-ja-consumido";
            }
            if (c.encerradaMs > 0 || c.canceladaMs > 0) {
                return "ocr-captura-encerrada";
            }
            long agora = System.currentTimeMillis();
            if (!c.aberta) {
                return "captura-substituida"
                        .equals(c.motivoFechamento)
                        ? "ocr-captura-substituida"
                        : "ocr-captura-encerrada";
            }
            // Validade nao trunca a graca pos-aceite (B3):
            // aceite aos 25 s ainda tem os 15 s de graca.
            if (agora - c.quandoMs > VALIDADE_CAPTURA_MS
                    && (c.aceiteMs == 0 || agora - c.aceiteMs
                            > GRACA_OCR_POS_ACEITE_MS)) {
                fecharCapturaInterno(c, "captura-expirada");
                return "ocr-captura-expirada";
            }
            if (c.aceiteMs > 0 && agora - c.aceiteMs
                    > GRACA_OCR_POS_ACEITE_MS
                    && agora - c.quandoMs
                            > VALIDADE_CAPTURA_MS) {
                fecharCapturaInterno(c, "graca-pos-aceite");
                return "ocr-captura-encerrada";
            }
            return null;
        }
    }

    /** Descarta OCR/foto de captura encerrada, com motivo
     *  fechado na taxonomia e log mascarado (so app/motivo/
     *  prefixo do captureId, nunca texto da tela). */
    private boolean descartarSeCapturaEncerrada(
            String captureId, String pacote, String etapa) {
        String motivo = motivoDescarteCaptura(captureId, pacote);
        if (motivo == null) return false;
        TaxonomiaFalha.registrar(this, "CAS", pacote, true,
                motivo, captureId);
        registrarLogMascarado("ocr descartado (" + appCurto(pacote)
                + ") etapa=" + etapa + " motivo=" + motivo
                + " capture=" + (captureId == null
                        || captureId.length() < 8 ? "?"
                        : captureId.substring(0, 8)));
        Captura c = capturaPorId(captureId);
        if (c != null && c.pouso.isEmpty()) {
            c.pouso = "descartado:" + motivo;
            registrarResumoCaptura(c);
        }
        return true;
    }

    /** Falha final de foto/OCR: fecha a captura e libera a
     *  assinatura (marcada antes do sucesso ela bloqueava a
     *  recaptura), com cooldown curto anti-flood. */
    private void falharCaptura(String captureId, String motivo) {
        Captura c = capturaPorId(captureId);
        if (c != null) {
            falhaCapturaPorAssinatura.put(
                    c.pacote + "|" + c.assinatura,
                    System.currentTimeMillis());
            if (c.assinatura.equals(
                    ultimaAssinaturaCapturaPorPacote
                            .get(c.pacote))) {
                ultimaAssinaturaCapturaPorPacote.remove(c.pacote);
            }
        }
        fecharCaptura(captureId, motivo);
        if (c != null && c.pouso.isEmpty()) {
            c.pouso = "descartado:" + motivo;
        }
        registrarResumoCaptura(c);
    }

    private Captura capturaPorId(String captureId) {
        if (captureId == null) return null;
        synchronized (travaCapturas) {
            return capturas.get(captureId);
        }
    }

    /** Snapshot so e projecao aprovada se a captura dele
     *  existe NESTE processo, e do mesmo pacote, nao foi
     *  substituida nem encerrada com o ciclo e o aceite esta
     *  dentro da janela da projecao. Captura fora da memoria
     *  (processo reiniciado, snapshot persistido orfao) NAO
     *  aprova: sem identidade viva nao ha projecao
     *  (reauditoria GPT 30/12 — antes c==null aprovava).
     *  A decisao pura mora em LeitorDecisoes.projecaoAprovada;
     *  quem projeta (avisarSeCorrida) nao redecide tempo nem
     *  categoria por conta propria. */
    private boolean snapshotAprovado(String captureId,
            String pacote, long quandoMs) {
        if (captureId == null || captureId.isEmpty()) {
            return false;
        }
        Captura c = capturaPorId(captureId);
        if (c == null) return false;
        return LeitorDecisoes.projecaoAprovada(
                true, c.pacote.equals(pacote), c.aberta,
                c.motivoFechamento, c.quandoMs, quandoMs,
                JANELA_CARD_AVISO_MS, c.aceiteMs,
                "exclusiva".equals(c.tipoOferta));
    }

    private String appCurto(String pacote) {
        return pacote.contains("uber") ? "Uber" : "99";
    }

    /** Linha no log mascarado (so app/motivo/numero, nunca
     *  imagem nem texto bruto da tela). */
    private void registrarLogMascarado(String linha) {
        synchronized (TRAVA_FILA) {
            try {
                CapacidadeDiagnostico.anexarLog(this,
                        MarcaVersao.etiqueta(this) + " " + linha);
            } catch (Throwable e) {
                registrarErro(e);
            }
        }
    }

    /** v56: card visto conta 1x por aparicao (assinatura
     *  estavel ou retorno apos 30 s sem oferta). */
    // v61: silencio curto ja e aparicao nova (lista 99 some
    // e volta com as mesmas linhas/bounds); card continuo
    // gera eventos seguidos e nao recaptura a cada 10 s.
    static final long SILENCIO_NOVA_APARICAO_MS = 10000;

    private long registrarOfertaVista(String pacote,
            List<String> linhas, Rect bounds, long agora) {
        carregarContadores();
        long ultimaVista = ultimaOfertaVistaMsPorPacote
                .getOrDefault(pacote, 0L);
        long gapAnterior = ultimaVista == 0
                ? Long.MAX_VALUE : agora - ultimaVista;
        String assinatura = assinaturaCard(pacote, linhas, bounds);
        boolean nova = !assinatura.equals(
                ultimaAssinaturaVistaPorPacote.get(pacote))
                || agora - ultimaVista
                        >= SILENCIO_NOVA_APARICAO_MS;
        if (nova) {
            // v64: contador conta no enfileirar (fonte unica,
            // mesmo ponto do log); aqui so dedupe/tipo/motivo.
            ultimoTipoOfertaPorPacote.put(pacote,
                    tipoOferta(linhas));
            ultimaAssinaturaVistaPorPacote.put(pacote,
                    assinatura);
            ultimaOfertaVistaMsPorPacote.put(pacote, agora);
        }
        return gapAnterior;
    }

    /** v56: destino do valor do card, sem dado pessoal: motivo
     *  curto + contador; log mascarado 1x por aparicao/motivo. */
    private void registrarMotivoOferta(String pacote, String motivo,
            long agora, boolean semCaptura) {
        carregarContadores();
        if (semCaptura) contOfertaSemCaptura++;
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_OFERTA_MOTIVO,
                        motivo + " (" + appCurto(pacote) + ")")
                .putLong(KEY_OFERTA_MOTIVO_MS, agora).apply();
        flushContadores(false);
        // v71: falha de captura/OCR (ENT) e descarte pos-OCR
        // sem discriminador (CLS) etiquetados no ponto que ja
        // registrava o motivo. Sucesso/dedupe nao e falha.
        switch (motivo) {
            case "captura-vazia-valor-pendente":
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "captura-vazia",
                        assinaturaVista(pacote));
                break;
            case "captura-preta-valor-pendente":
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "captura-preta",
                        assinaturaVista(pacote));
                break;
            case "captura-indisponivel-valor-pendente":
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "captura-indisponivel",
                        assinaturaVista(pacote));
                break;
            case "ocr-sem-valor-reconhecido":
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "ocr-sem-valor-reconhecido",
                        assinaturaVista(pacote));
                break;
            case "mesma-aparicao-ja-capturada":
                // v72 (item B): pulo por mesma aparicao aparece
                // no placar (ENT), nao so como motivo interno.
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "mesma-aparicao",
                        assinaturaVista(pacote));
                break;
            case "ocr-sem-discriminador-descartado":
                TaxonomiaFalha.registrar(this, "CLS", pacote,
                        true, "ocr-sem-discriminador",
                        assinaturaVista(pacote));
                break;
            case "ocr-conferir-sem-discriminador":
                TaxonomiaFalha.registrar(this, "CLS", pacote,
                        true, "ocr-conferir-sem-discriminador",
                        assinaturaVista(pacote));
                break;
            default:
                break;
        }
        String chave = pacote + "|" + motivo + "|"
                + assinaturaVista(pacote);
        if (!chave.equals(ultimaChaveMotivoPorPacote
                .get(pacote))) {
            ultimaChaveMotivoPorPacote.put(pacote, chave);
            String tipoVista = ultimoTipoOfertaPorPacote
                    .getOrDefault(pacote, "");
            registrarLogMascarado("oferta "
                    + (tipoVista.isEmpty() ? "" : tipoVista + " ")
                    + "(" + appCurto(pacote) + "): " + motivo);
        }
    }

    private String assinaturaVista(String pacote) {
        return ultimaAssinaturaVistaPorPacote
                .getOrDefault(pacote, "");
    }

    private final java.util.Map<String, String>
            ultimaChavePortaoOfertaPorPacote =
            new java.util.HashMap<>();

    /** v82: log mascarado 1x por aparicao/portao, sem PII
     *  (so app, fase/farejo e hash da assinatura). */
    private void registrarPortaoOferta(String pacote,
            List<String> linhas, Rect bounds, String portao) {
        String chave = pacote + "|" + portao + "|"
                + assinaturaCard(pacote, linhas, bounds);
        if (chave.equals(ultimaChavePortaoOfertaPorPacote
                .get(pacote))) return;
        ultimaChavePortaoOfertaPorPacote.put(pacote, chave);
        registrarLogMascarado("oferta (" + appCurto(pacote)
                + "): portao " + portao);
    }

    /** v64 (Marcus 10:51): oferta pode chegar com Uber/99 em
     *  segundo plano (notificacao/overlay sobre outro app).
     *  Candidato da arvore do alvo e capturado sem ler o app
     *  de baixo; foto so com alvo em primeiro plano ou
     *  recorte exato da janela overlay do alvo. */
    private String pacotePrimeiroPlano() {
        try {
            for (AccessibilityWindowInfo janela : getWindows()) {
                if (janela.getType()
                        != AccessibilityWindowInfo.TYPE_APPLICATION) {
                    continue;
                }
                if (!janela.isActive() && !janela.isFocused()) {
                    continue;
                }
                AccessibilityNodeInfo r = janela.getRoot();
                if (r == null) continue;
                CharSequence pj = r.getPackageName();
                r.recycle();
                if (pj != null) return pj.toString();
            }
        } catch (Throwable e) {
            registrarErro(e);
        }
        return null;
    }

    /** Gate de foto que nao dispara agora REAGENDA a
     *  recoleta do pacote para quando o gate vencer (A5/B1):
     *  card parado na tela recaptura; nunca retorno
     *  silencioso sem recaptura. A recoleta reabre/reusa a
     *  captura da mesma aparicao e tenta de novo; se o card
     *  sumiu, nada acontece. */
    private void agendarRecaptura(String pacote, long atrasoMs) {
        TaxonomiaFalha.registrar(this, "ENT", pacote, true,
                "recaptura-agendada", pacote);
        heartbeatHandler.postDelayed(() -> {
            try {
                if (!monitoramentoLigado(this)) return;
                coletarEProcessarJanelas(pacote, null);
            } catch (Throwable e) {
                registrarErro(e);
            }
        }, Math.max(200, atrasoMs));
    }

    private void tentarCapturarCard(String pacote,
            List<String> linhas, Rect bounds, long agora,
            long gapOferta, Rect limitesJanela, int tipoJanela,
            Captura captura) {
        try {
            ultimaOfertaVistaMsPorPacote.put(pacote, agora);
            // Coleta obrigatoria sempre ativa (motor novo
            // 31/12): nenhum flag de tela desliga a foto/OCR.
            if (Build.VERSION.SDK_INT < 30) {
                // Android <11 sem takeScreenshot: degrada pro
                // valor pendente editavel, sem crash.
                if (agora - ultimoLogSemCapturaMs > 3600000) {
                    ultimoLogSemCapturaMs = agora;
                    registrarMotivoOferta(pacote,
                            "android-antigo-sem-captura", agora,
                            true);
                }
                captura.pouso = "descartado:sem-captura-android";
                fecharCaptura(captura.id, "sem-captura-android");
                registrarResumoCaptura(captura);
                return;
            }
            String assinatura = assinaturaCard(pacote, linhas, bounds);
            boolean faseForte = faseForteDesdeCaptura(pacote);
            Long falhaRecente = falhaCapturaPorAssinatura
                    .get(pacote + "|" + assinatura);
            if (falhaRecente != null
                    && agora - falhaRecente
                            < INTERVALO_CAPTURA_MS
                    && !faseForte) {
                registrarMotivoOferta(pacote,
                        "intervalo-minimo-entre-capturas", agora,
                        true);
                agendarRecaptura(pacote, INTERVALO_CAPTURA_MS
                        - (agora - falhaRecente) + 150);
                return;
            }
            boolean mesmaAparicao = DetectorOferta
                    .devePularMesmaAparicao(
                            assinatura.equals(
                                    ultimaAssinaturaCapturaPorPacote
                                            .get(pacote)),
                            gapOferta,
                            assinatura.equals(
                                    ultimaAssinaturaCapturaComValorPorPacote
                                            .get(pacote)),
                            faseForte);
            if (mesmaAparicao) {
                // Gate terminal contado: a foto desta mesma
                // aparicao ja rendeu valor e pousou; recapturar
                // nao acrescenta. Motivo nomeado no placar.
                registrarMotivoOferta(pacote,
                        "mesma-aparicao-ja-capturada", agora,
                        false);
                return;
            }
            // O intervalo protege repeticoes da MESMA captura,
            // nao uma oferta diferente nem outro app. Lista 99 e
            // overlays Uber podem trocar de card antes de 3,5 s;
            // bloquear globalmente fazia a oferta nova desaparecer.
            boolean mesmaAssinatura = assinatura.equals(
                    ultimaAssinaturaCapturaPorPacote.get(pacote));
            long ultimaCaptura = ultimaCapturaMsPorPacote
                    .getOrDefault(pacote, 0L);
            if (mesmaAssinatura
                    && !faseForte
                    && agora - ultimaCaptura
                            < INTERVALO_CAPTURA_MS) {
                registrarMotivoOferta(pacote,
                        "intervalo-minimo-entre-capturas", agora,
                        true);
                agendarRecaptura(pacote, INTERVALO_CAPTURA_MS
                        - (agora - ultimaCaptura) + 150);
                return;
            }
            ultimaCapturaMsPorPacote.put(pacote, agora);
            ultimaAssinaturaCapturaPorPacote.put(pacote,
                    assinatura);
            faseForteDesdeCapturaPorPacote.put(pacote, false);
            captura.disparos++;
            carregarContadores();
            contOfertaOcr++;
            flushContadores(false);
            registrarMotivoOferta(pacote, "ocr-disparado", agora,
                    false);
            // Espera curta da animacao do card antes da foto.
            final Rect recorte = bounds == null ? null
                    : new Rect(bounds);
            final Rect limites = limitesJanela == null ? null
                    : new Rect(limitesJanela);
            final double fracaoTopo =
                    fracaoTopoBusca(pacote, linhas);
            heartbeatHandler.postDelayed(
                    () -> capturarCard(pacote, recorte, agora, 1,
                            limites, tipoJanela, fracaoTopo,
                            captura.id),
                    ESPERA_CAPTURA_MS);
        } catch (Throwable e) {
            registrarErro(e);
        }
    }

    /** Proporcoes medidas 26/12 (Redmi 12 1080x2460, util
     *  ate y0,947; Radar folha topo 0,379-0,416 altura
     *  0,545-0,568): fracao da altura fisica por tipo. */
    private double fracaoTopoBusca(String pacote,
            List<String> linhas) {
        StringBuilder sb = new StringBuilder();
        for (String l : linhas) sb.append(' ').append(norm(l));
        String t = sb.toString();
        boolean uber = pacote.contains("uber");
        if (uber) {
            if (t.contains("radar") || t.contains("selecionar")) {
                return 0.30;
            }
            if (t.contains("reserva") || t.contains("agendad")) {
                return 0.35;
            }
            return 0.38;
        }
        if (t.contains("opcoes de corridas")
                || t.contains("lista de corridas")
                || t.contains("escolher")
                || t.contains("agendad")) {
            return 0.10;
        }
        return 0.32;
    }

    /** Fase atual das janelas do pacote, relida no instante
     *  da foto (A6). "oferta" se qualquer janela do pacote
     *  ainda e card; senao a fase de ciclo encontrada;
     *  "sem-fase" se nada fecha (card desenhado sem texto da
     *  99 nao prova nem refuta - fotografa e o OCR decide). */
    private String faseAtualPacote(String pacote) {
        String ciclo = null;
        try {
            for (AccessibilityWindowInfo janela : getWindows()) {
                AccessibilityNodeInfo raiz = janela.getRoot();
                if (raiz == null) continue;
                CharSequence pj = raiz.getPackageName();
                if (pj == null || !pacote.equals(pj.toString())) {
                    raiz.recycle();
                    continue;
                }
                List<String> linhas = new ArrayList<>();
                coletar(raiz, linhas, new int[]{0}, 0, null,
                        new ArrayList<>(), new Rect[1], false,
                        new long[5]);
                raiz.recycle();
                // Motor V3: olho do app dono decide oferta E
                // ciclo na revalidacao da foto (Imediato 1);
                // legado e fallback sem sinal do olho.
                OlhosV3.LeituraOlho olho = OlhosV3.avaliar(
                        pacote, linhas, temMinKm(linhas),
                        !categoriaDaTela(linhas).isEmpty(),
                        maiorValor(linhas), linhas.isEmpty());
                if (olho.app != OlhosV3.App.DESCONHECIDO
                        && "oferta".equals(olho.fase)
                        && olho.sinalCard) {
                    return "oferta";
                }
                String fase = faseDaTela(linhas);
                if ("cancelada".equals(olho.fase)
                        || "encerrada".equals(olho.fase)
                        || "aceita".equals(olho.fase)
                        || "andamento".equals(olho.fase)) {
                    fase = olho.fase;
                }
                if ("oferta".equals(fase)) return "oferta";
                if (ciclo == null
                        && ("aceita".equals(fase)
                                || "embarque".equals(fase)
                                || "andamento".equals(fase)
                                || "encerrada".equals(fase)
                                || "cancelada".equals(fase)
                                || "espera".equals(fase))) {
                    ciclo = fase;
                }
            }
        } catch (Throwable e) {
            registrarErro(e);
            return "sem-fase";
        }
        return ciclo == null ? "sem-fase" : ciclo;
    }

    private void capturarCard(String pacote, Rect recorte,
            long quando, int tentativa, Rect limitesJanela,
            int tipoJanela, double fracaoTopo,
            String captureId) {
        try {
            // Desligou entre o card e a foto: nenhuma captura.
            if (!monitoramentoLigado(this)) {
                fecharCaptura(captureId, "monitoramento-desligado");
                return;
            }
            // Captura encerrada/substituida nao fotografa a
            // tela nova com a identidade velha.
            if (descartarSeCapturaEncerrada(captureId, pacote,
                    "foto")) {
                return;
            }
            // Revalida primeiro plano no instante da foto
            // (180 ms / 700 ms depois do disparo): outro app
            // na frente nao pode virar card do alvo.
            String primeiroPlano = pacotePrimeiroPlano();
            boolean alvoNaFrente = pacote.equals(primeiroPlano);
            boolean overlayAlvo = !alvoNaFrente
                    && limitesJanela != null
                    && limitesJanela.width() > 0
                    && limitesJanela.height() > 0;
            if (!alvoNaFrente && !overlayAlvo) {
                registrarMotivoOferta(pacote,
                        "oferta-segundo-plano-sem-recorte",
                        System.currentTimeMillis(), true);
                falharCaptura(captureId, "segundo-plano");
                return;
            }
            // A6: revalida que a tela ainda e card no instante
            // da foto. Se virou aceite/embarque/andamento/fim,
            // a foto nao sai e nada enfileira como oferta com
            // a identidade do card - descarte nomeado/contado.
            String faseAgora = faseAtualPacote(pacote);
            if (!"oferta".equals(faseAgora)
                    && !"sem-fase".equals(faseAgora)) {
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true, "tela-virou-aceite-antes-foto",
                        captureId);
                registrarMotivoOferta(pacote,
                        "tela-virou-" + faseAgora
                                + "-antes-da-foto",
                        System.currentTimeMillis(), true);
                falharCaptura(captureId,
                        "tela-virou-aceite-antes-foto");
                return;
            }
            takeScreenshot(Display.DEFAULT_DISPLAY, executorOcr,
                    new TakeScreenshotCallback() {
                @Override
                public void onSuccess(ScreenshotResult resultado) {
                    Bitmap bitmap = null;
                    HardwareBuffer buffer =
                            resultado.getHardwareBuffer();
                    try {
                        ColorSpace espaco = resultado.getColorSpace();
                        Bitmap hardware = Bitmap.wrapHardwareBuffer(
                                buffer, espaco);
                        if (hardware != null) {
                            bitmap = hardware.copy(
                                    Bitmap.Config.ARGB_8888, false);
                            hardware.recycle();
                        }
                    } catch (Throwable e) {
                        registrarErro(e);
                    } finally {
                        if (buffer != null) buffer.close();
                    }
                    if (bitmap == null) {
                        if (tentativa == 1) {
                            heartbeatHandler.postDelayed(
                                    () -> capturarCard(pacote,
                                            recorte, quando, 2,
                                            limitesJanela,
                                            tipoJanela, fracaoTopo,
                                            captureId), 700);
                        } else {
                            registrarMotivoOferta(pacote,
                                    "captura-vazia-valor-pendente",
                                    System.currentTimeMillis(),
                                    true);
                            falharCaptura(captureId,
                                    "captura-vazia");
                        }
                        return;
                    }
                    Captura capFotoPronta =
                            capturaPorId(captureId);
                    if (capFotoPronta != null) {
                        capFotoPronta.fotos++;
                    }
                    if (descartarSeCapturaEncerrada(captureId,
                            pacote, "foto-pronta")) {
                        bitmap.recycle();
                        return;
                    }
                    // v62 mapa de cards (Instagram 26/12):
                    // fotografar a METADE INFERIOR INTEIRA —
                    // valor no topo do card, botao
                    // discriminador no rodape; recorte
                    // apertado corta um dos dois. Bounds
                    // tela-cheia nao e recorte. Bounds de
                    // container (lista 99) entra como uniao
                    // com a metade inferior, largura total.
                    int larguraTela = bitmap.getWidth();
                    int alturaTela = bitmap.getHeight();
                    if (!alvoNaFrente && overlayAlvo) {
                        // Recorte exato da janela do alvo sobre
                        // outro app: nada do app de baixo entra.
                        int x0 = Math.max(0, limitesJanela.left);
                        // Regiao do app dono por posicao:
                        // descarta app de baixo acima da folha.
                        int y0o = Math.max(
                                Math.max(0, limitesJanela.top),
                                (int) (fracaoTopo * alturaTela));
                        int x1 = Math.min(larguraTela,
                                limitesJanela.right);
                        int y1 = Math.min(alturaTela,
                                limitesJanela.bottom);
                        final double fracaoBaseCaptura =
                                (double) y1 / alturaTela;
                        // Geometria (Marcus 10:52): 99 sobrepoe
                        // a tela inteira, Uber so metade pra
                        // baixo. Overlay do alvo em tela cheia
                        // E o card (app de baixo nao aparece);
                        // janela de app em tela cheia com outro
                        // app na frente nao e recorte util.
                        boolean telaCheia =
                                x1 - x0 >= larguraTela * 95 / 100
                                && y1 - y0o >= alturaTela * 90 / 100;
                        boolean overlayTelaCheia = telaCheia
                                && tipoJanela
                                        != AccessibilityWindowInfo
                                                .TYPE_APPLICATION;
                        if (x1 - x0 < 50 || y1 - y0o < 50
                                || (telaCheia
                                        && !overlayTelaCheia)) {
                            bitmap.recycle();
                            registrarMotivoOferta(pacote,
                                    "overlay-alvo-sem-recorte-util",
                                    System.currentTimeMillis(),
                                    true);
                            falharCaptura(captureId,
                                    "overlay-sem-recorte");
                            return;
                        }
                        Bitmap cortadoOverlay =
                                Bitmap.createBitmap(bitmap, x0, y0o,
                                        x1 - x0, y1 - y0o);
                        bitmap.recycle();
                        if (imagemPreta(cortadoOverlay)) {
                            cortadoOverlay.recycle();
                            // v82 (16:55 captura-preta): preta
                            // pode ser transicao — segunda foto
                            // em 700 ms, como OCR sem valor.
                            if (tentativa == 1) {
                                heartbeatHandler.postDelayed(
                                        () -> capturarCard(pacote,
                                                recorte, quando, 2,
                                                limitesJanela,
                                                tipoJanela, fracaoTopo,
                                                captureId),
                                        700);
                            } else {
                                registrarMotivoOferta(pacote,
                                        "captura-preta-valor-pendente",
                                        System.currentTimeMillis(),
                                        true);
                                falharCaptura(captureId,
                                        "captura-preta");
                            }
                            return;
                        }
                        lerComOcr(pacote, cortadoOverlay, quando,
                                recorte, tentativa,
                                "overlay-alvo-exato", fracaoTopo,
                                fracaoBaseCaptura, limitesJanela,
                                tipoJanela, captureId);
                        return;
                    }
                    boolean boundsTelaCheia = recorte != null
                            && recorte.width() >= larguraTela * 95 / 100
                            && recorte.height() >= alturaTela * 90 / 100;
                    // Dinamica: fracao da altura fisica menos
                    // inset real (base da janela util); maxima
                    // Uber 0,68 / 99 0,90; minima metade
                    // inferior; largura total.
                    int baseUtil = alturaTela;
                    if (limitesJanela != null
                            && limitesJanela.bottom
                                    > alturaTela * 80 / 100
                            && limitesJanela.bottom <= alturaTela) {
                        baseUtil = limitesJanela.bottom;
                    }
                    final double fracaoBaseCaptura =
                            (double) baseUtil / alturaTela;
                    double maxRegiao = pacote.contains("uber")
                            ? 0.68 : 0.90;
                    int y0 = (int) (fracaoTopo * alturaTela);
                    y0 = Math.max(y0, baseUtil
                            - (int) (maxRegiao * alturaTela));
                    y0 = Math.min(y0, alturaTela / 2);
                    if (recorte != null && !boundsTelaCheia) {
                        int margemY = recorte.height() * 12 / 100;
                        y0 = Math.min(y0, Math.max(
                                baseUtil - (int) (maxRegiao
                                        * alturaTela),
                                recorte.top - margemY));
                    }
                    y0 = Math.max(0, y0);
                    String recorteDesc = "busca-y"
                            + String.format(
                                    java.util.Locale.US, "%.2f",
                                    (double) y0 / alturaTela)
                            + "-base"
                            + String.format(
                                    java.util.Locale.US, "%.3f",
                                    fracaoBaseCaptura)
                            + (boundsTelaCheia
                                    ? "(bounds-tela-cheia-ignorado)"
                                    : recorte != null
                                            ? "(bounds+regiao)"
                                            : "");
                    if (y0 > 0 || baseUtil < alturaTela) {
                        Bitmap cortado = Bitmap.createBitmap(
                                bitmap, 0, y0, larguraTela,
                                baseUtil - y0);
                        bitmap.recycle();
                        bitmap = cortado;
                    }
                    if (imagemPreta(bitmap)) {
                        bitmap.recycle();
                        if (tentativa == 1) {
                            heartbeatHandler.postDelayed(
                                    () -> capturarCard(pacote,
                                            recorte, quando, 2,
                                            limitesJanela, tipoJanela,
                                            fracaoTopo,
                                            captureId),
                                    700);
                        } else {
                            registrarMotivoOferta(pacote,
                                    "captura-preta-valor-pendente",
                                    System.currentTimeMillis(),
                                    true);
                            falharCaptura(captureId,
                                    "captura-preta");
                        }
                        return;
                    }
                    lerComOcr(pacote, bitmap, quando, recorte, tentativa,
                            recorteDesc, fracaoTopo, fracaoBaseCaptura,
                            limitesJanela, tipoJanela,
                            captureId);
                }

                @Override
                public void onFailure(int codigoErro) {
                    registrarLogMascarado("card lido da tela ("
                            + appCurto(pacote) + "): captura falhou "
                            + "(codigo " + codigoErro
                            + ") — valor pendente");
                    // Falha de captura tem retry vinculado; a
                    // final libera a assinatura p/ recapturar.
                    if (tentativa == 1
                            && motivoDescarteCaptura(captureId,
                                    pacote) == null) {
                        heartbeatHandler.postDelayed(
                                () -> capturarCard(pacote, recorte,
                                        quando, 2, limitesJanela,
                                        tipoJanela, fracaoTopo,
                                        captureId), 700);
                    } else {
                        registrarMotivoOferta(pacote,
                                "captura-indisponivel-valor-pendente",
                                System.currentTimeMillis(), true);
                        falharCaptura(captureId,
                                "captura-indisponivel");
                    }
                }
            });
        } catch (Throwable e) {
            registrarErro(e);
            registrarMotivoOferta(pacote,
                    "captura-indisponivel-valor-pendente",
                    System.currentTimeMillis(), true);
            falharCaptura(captureId, "captura-indisponivel");
        }
    }

    /** Captura preta = janela protegida (FLAG_SECURE) ou tela
     *  em transicao: OCR nao roda, valor fica pendente. */
    private boolean imagemPreta(Bitmap bitmap) {
        try {
            Bitmap mini = Bitmap.createScaledBitmap(bitmap, 32, 32,
                    false);
            int escuros = 0;
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    int px = mini.getPixel(x, y);
                    int lum = (android.graphics.Color.red(px)
                            + android.graphics.Color.green(px)
                            + android.graphics.Color.blue(px)) / 3;
                    if (lum < 12) escuros++;
                }
            }
            if (mini != bitmap) mini.recycle();
            return escuros > 32 * 32 * 98 / 100;
        } catch (Throwable e) {
            return false;
        }
    }

    /** OCR no aparelho (ML Kit, modelo embutido, offline). A
     *  imagem e descartada ao fim, sucesso ou falha; so linhas
     *  filtradas pela mesma mascara da arvore entram na fila,
     *  com o marcador "Valor lido da tela" para o parser Dart
     *  validar plausibilidade e marcar o registro.
     *
     *  v59 (rua 26/12 05h48-05h52): OCR leu categoria/tempo/km
     *  mas nenhum valor nos tres tipos de card. Causas
     *  atacadas juntas: (1) foto aos 180 ms com o card ainda
     *  subindo — o valor mora no TOPO do card, tempo/km embaixo
     *  ja estavam visiveis; sem valor, segunda foto ~700 ms
     *  depois, card assentado. (2) Valor grande branco sobre
     *  azul/cinza: variante invertida+contraste+ampliada da
     *  regiao do card quando a foto original nao rende valor.
     *  (3) Valor partido em blocos ("R$" | "18,50") ou
     *  degradado (RS/R5/R§, ponto decimal) era descartado pelo
     *  filtro antes do parser: reconstrucao por elementos com
     *  posicao/tamanho e linha canonica "R$ X,XX".
     *  Sem valor no fim: log mascarado com a FORMA do que leu
     *  (blocos/linhas/elementos, parcial monetario, decimais,
     *  tamanho/posicao do maior elemento numerico) — nenhum
     *  texto da tela, nenhum dado pessoal. */
    private void lerComOcr(String pacote, Bitmap bitmap,
            long quando, Rect recorte, int tentativa,
            String recorteDesc, double fracaoTopo,
            double fracaoBase, Rect limitesJanela,
            int tipoJanela, String captureId) {
        // A geometria pertence a esta captura. Nao consultar
        // campos mutaveis do servico em callbacks assincronos:
        // outra oferta pode chegar enquanto o ML Kit processa.
        lerVariante(pacote, bitmap, quando, recorte, tentativa,
                recorteDesc, bitmap, "original",
                new ArrayList<>(), fracaoTopo, fracaoBase,
                limitesJanela, tipoJanela, captureId, null);
    }

    /** v62 mapa de cards: variantes em sequencia ate achar
     *  valor — original (metade inferior), faixa do valor
     *  ampliada SEM inverter (Uber esquerda / 99 centro,
     *  tema claro), faixa invertida+contraste (valor branco
     *  sobre escuro/azul, tema escuro). Duas polaridades
     *  nos dois apps. */
    private void lerVariante(String pacote, Bitmap original,
            long quando, Rect recorte, int tentativa,
            String recorteDesc, Bitmap variante,
            String nomeVariante, List<String> perdedoras,
            double fracaoTopo, double fracaoBase,
            Rect limitesJanela, int tipoJanela,
            String captureId, ResultadoOcr anterior) {
        try {
            if (reconhecedor == null) {
                reconhecedor = TextRecognition.getClient(
                        TextRecognizerOptions.DEFAULT_OPTIONS);
            }
            InputImage imagem = InputImage.fromBitmap(variante, 0);
            reconhecedor.process(imagem)
                    .addOnSuccessListener(executorOcr, texto -> {
                        try {
                            // OCR atrasado de captura encerrada
                            // nao extrai nem pousa.
                            if (descartarSeCapturaEncerrada(
                                    captureId, pacote, "ocr")) {
                                if (variante != original
                                        && !variante.isRecycled()) {
                                    variante.recycle();
                                }
                                original.recycle();
                                return;
                            }
                            ResultadoOcr r = extrairOcr(texto);
                            Captura capOcr =
                                    capturaPorId(captureId);
                            if (capOcr != null) capOcr.ocrs++;
                            // A7: primeiro valor>0 nao encerra a
                            // busca se a foto original nao prova
                            // card (sem km/tempo, discriminador
                            // nem Aceitar) - pode ser total do
                            // dia; a faixa ancorada decide, e o
                            // resultado anterior fica de reserva.
                            boolean valorSemProva =
                                    "original".equals(nomeVariante)
                                    && r.valor > 0
                                    && !temMinKm(r.linhas)
                                    && !discriminadorCard(r.linhas)
                                    && !temAceitar(r.linhas);
                            if ((r.valor <= 0 || valorSemProva)
                                    && !"invertida-ampliada"
                                            .equals(nomeVariante)) {
                                boolean inverter =
                                        "faixa-ampliada"
                                                .equals(nomeVariante);
                                Bitmap v2 = varianteFaixaValor(
                                        original, pacote, inverter,
                                        fracaoTopo, fracaoBase);
                                if (v2 != null) {
                                    // A variante anterior nao e mais
                                    // usada pelo ML Kit apos o callback.
                                    // Reciclar antes da proxima tentativa
                                    // evita reter bitmaps ampliados.
                                    if (variante != original
                                            && !variante.isRecycled()) {
                                        variante.recycle();
                                    }
                                    List<String> perd =
                                            new ArrayList<>(
                                                    perdedoras);
                                    perd.add(nomeVariante);
                                    lerVariante(pacote, original,
                                            quando, recorte,
                                            tentativa, recorteDesc,
                                            v2,
                                            inverter
                                                    ? "invertida-ampliada"
                                                    : "faixa-ampliada",
                                            perd, fracaoTopo,
                                            fracaoBase, limitesJanela,
                                            tipoJanela,
                                            captureId,
                                            r.valor > 0 ? r
                                                    : anterior);
                                    return;
                                }
                            }
                            if (variante != original
                                    && !variante.isRecycled()) {
                                variante.recycle();
                            }
                            // Faixa sem valor nao apaga o valor
                            // da foto original guardado.
                            ResultadoOcr escolhido =
                                    r.valor > 0 || anterior == null
                                            ? r : anterior;
                            concluirOcr(pacote, original, quando,
                                    recorte, tentativa,
                                    recorteDesc,
                                    escolhido == anterior
                                            ? "original"
                                            : nomeVariante,
                                    perdedoras, escolhido,
                                    limitesJanela,
                                    tipoJanela, fracaoTopo,
                                    captureId);
                        } catch (Throwable e) {
                            registrarErro(e);
                            if (variante != original) {
                                variante.recycle();
                            }
                            original.recycle();
                            falharCaptura(captureId, "ocr-erro");
                        }
                    })
                    .addOnFailureListener(executorOcr, e -> {
                        registrarErro(e);
                        if (variante != original) variante.recycle();
                        original.recycle();
                        registrarMotivoOferta(pacote,
                                "ocr-falhou-valor-pendente",
                                System.currentTimeMillis(), true);
                        falharCaptura(captureId, "ocr-falhou");
                    });
        } catch (Throwable e) {
            registrarErro(e);
            if (variante != original) variante.recycle();
            original.recycle();
            registrarMotivoOferta(pacote,
                    "ocr-indisponivel-valor-pendente",
                    System.currentTimeMillis(), true);
            falharCaptura(captureId, "ocr-indisponivel");
        }
    }

    private static class ResultadoOcr {
        List<String> linhas = new ArrayList<>();
        double valor = 0;
        int blocos = 0, nLinhas = 0, elementos = 0;
        int decimais = 0, candidatos = 0;
        boolean parcialMonetario = false;
        int maiorNumAlturaPct = 0, maiorNumYPct = -1;
    }

    /** Linhas filtradas + valor reconstruido dos elementos. */
    private ResultadoOcr extrairOcr(Text texto) {
        ResultadoOcr r = new ResultadoOcr();
        r.linhas.add("Valor lido da tela");
        List<Object[]> elementos = new ArrayList<>();
        int alturaMax = 1;
        // Lens (Marcus 10:54): tela inteira com posicao de
        // cada texto; selecao cirurgica dos campos do card.
        // Uber: card comeca no valor e termina no botao
        // Aceitar (fronteira inferior); categoria logo acima
        // do valor entra. 99 sem Aceitar (sobrepoe tudo):
        // todas as linhas, ordenadas por posicao. Nada do
        // app de baixo: recorte ja e so a janela do alvo.
        List<Object[]> linhasPos = new ArrayList<>();
        for (Text.TextBlock bloco : texto.getTextBlocks()) {
            r.blocos++;
            for (Text.Line linha : bloco.getLines()) {
                r.nLinhas++;
                Rect lb = linha.getBoundingBox();
                linhasPos.add(new Object[]{linha.getText(), lb});
                for (Text.Element el : linha.getElements()) {
                    r.elementos++;
                    Rect b = el.getBoundingBox();
                    if (b != null) {
                        alturaMax = Math.max(alturaMax, b.bottom);
                    }
                    elementos.add(new Object[]{el.getText(), b});
                }
            }
        }
        linhasPos.sort((a, b) -> {
            Rect ra = (Rect) a[1], rb = (Rect) b[1];
            int ta = ra == null ? 0 : ra.top;
            int tb = rb == null ? 0 : rb.top;
            if (ta != tb) return Integer.compare(ta, tb);
            int la = ra == null ? 0 : ra.left;
            int lb2 = rb == null ? 0 : rb.left;
            return Integer.compare(la, lb2);
        });
        int topoCard = 0;
        int fundoCard = Integer.MAX_VALUE;
        for (Object[] lp : linhasPos) {
            String n = norm((String) lp[0]);
            Rect b = (Rect) lp[1];
            if (b == null) continue;
            if (DetectorOferta.ehBotaoAceitar(n)) {
                fundoCard = b.bottom;
                break;
            }
        }
        // A7: fronteira superior ancorada sempre - primeira
        // linha de valor nao excluida (total do dia, taxa de
        // espera, R$/km e campanha nao ancoram) ou linha de
        // categoria/selo logo acima do valor. Sem Aceitar
        // (99) o topo tambem fecha: o que esta acima do card
        // nao vira valor nem linha do retrato.
        for (Object[] lp : linhasPos) {
            String textoLinha = (String) lp[0];
            String n = norm(textoLinha);
            Rect b = (Rect) lp[1];
            if (b == null || b.bottom > fundoCard) continue;
            java.util.regex.Matcher mAncora =
                    RE_VALOR.matcher(textoLinha);
            boolean ancoraValor = mAncora.find()
                    && !RegrasV3.linhaExcluidaCardOferta(n)
                    && !RegrasV3.tokenValorExcluido(textoLinha,
                            mAncora.start(), mAncora.end());
            boolean ancoraCategoria = n.equals("exclusivo")
                    || n.startsWith("exclusivo ")
                    || !categoriaDaTela(
                            java.util.Collections
                                    .singletonList(textoLinha))
                            .isEmpty();
            if (ancoraValor || ancoraCategoria) {
                topoCard = Math.max(0,
                        b.top - alturaMax * 12 / 100);
                break;
            }
        }
        for (Object[] lp : linhasPos) {
            Rect b = (Rect) lp[1];
            if (b != null && (b.top < topoCard
                    || b.bottom > fundoCard)) {
                continue;
            }
            if (r.linhas.size() >= 120) break;
            adicionar((String) lp[0], r.linhas, true);
            String local = extrairLocalTrecho((String) lp[0]);
            if (local != null && !r.linhas.contains(local)) {
                r.linhas.add(local);
            }
        }
        // v62: candidatos na ordem da tela (lista 99 com
        // varios valores: cada um e candidato, primeiro e
        // provisorio conferir — nunca o maior chute).
        List<Double> candidatos = new ArrayList<>();
        for (String l : r.linhas) {
            String n = norm(l);
            // Imediato 8: exclusao de linha SO-CARD (voce
            // ganhou/ultima viagem nao sao valor de card) +
            // exclusao por TOKEN (prefixo base/parada/taxa
            // e sufixo /km/espera) em cada candidato.
            if (RegrasV3.linhaExcluidaCardOferta(n)) {
                continue;
            }
            Matcher mc = RE_VALOR.matcher(l);
            while (mc.find()) {
                if (RegrasV3.tokenValorExcluido(l, mc.start(),
                        mc.end())) {
                    continue;
                }
                double v = parseValor(mc.group(1));
                if (v < RegrasV3.VALOR_MIN
                        || v > RegrasV3.VALOR_MAX_CARD) continue;
                boolean dup = false;
                for (double c : candidatos) {
                    if (Math.abs(c - v) < 0.01) dup = true;
                }
                if (!dup) candidatos.add(v);
            }
        }
        r.candidatos = candidatos.size();
        // A7: maior valor so dentro da fronteira do card e
        // plausivel (candidatos ja filtram taxa/espera/R$/km
        // e teto 600). Sem candidato, maiorValor da arvore de
        // linhas do card so vale ate o mesmo teto - total do
        // dia acima do card nao entra nem pelo fallback.
        if (!candidatos.isEmpty()) {
            r.valor = candidatos.get(0);
        } else {
            double maior = maiorValor(r.linhas);
            r.valor = maior <= RegrasV3.VALOR_MAX_CARD
                    ? maior : 0;
        }
        // Reconstrucao: elementos vizinhos colados ("R$" +
        // "18,50", "18" + ",50", "RS" + "18.50").
        StringBuilder colado = new StringBuilder();
        for (Object[] e : elementos) {
            Rect b = (Rect) e[1];
            if (b != null && (b.top < topoCard
                    || b.bottom > fundoCard)) {
                continue;
            }
            colado.append(' ').append((String) e[0]);
        }
        double vColado = maiorValor(
                java.util.Collections.singletonList(
                        colado.toString()));
        if (vColado > r.valor
                && vColado <= RegrasV3.VALOR_MAX_CARD
                && candidatos.size() <= 1) {
            r.valor = vColado;
        }
        // Contexto monetario: parcial ("R$" solto/degradado)
        // ou R$/km vizinho na foto. Com contexto, decimal
        // solto nao precisa ser 1,8x a mediana (v62: faixa
        // ampliada muda a mediana e o valor gigante da 99
        // caia fora).
        boolean contextoMonetario = false;
        for (Object[] e : elementos) {
            String t = ((String) e[0]).trim();
            String n = norm(t);
            if (RE_SIMBOLO_SOLTO.matcher(t).matches()
                    || RE_VALOR.matcher(t).find()
                    || n.contains("por km")
                    || n.contains("/km")) {
                contextoMonetario = true;
                r.parcialMonetario = true;
                break;
            }
        }
        List<Integer> alturas = new ArrayList<>();
        for (Object[] e : elementos) {
            Rect b = (Rect) e[1];
            if (b != null && b.height() > 0) alturas.add(b.height());
        }
        java.util.Collections.sort(alturas);
        int mediana = alturas.isEmpty() ? 0
                : alturas.get(alturas.size() / 2);
        for (int i = 0; i < elementos.size(); i++) {
            String t = ((String) elementos.get(i)[0]).trim();
            Rect b = (Rect) elementos.get(i)[1];
            Matcher m = RE_DECIMAL_SOLTO.matcher(t);
            if (!m.matches()) continue;
            r.decimais++;
            double v = parseValor(t);
            int alturaPct = b == null ? 0
                    : b.height() * 100 / Math.max(1, alturaMax);
            if (alturaPct > r.maiorNumAlturaPct) {
                r.maiorNumAlturaPct = alturaPct;
                r.maiorNumYPct = b == null ? -1
                        : b.top * 100 / Math.max(1, alturaMax);
            }
            if (b != null && (b.top < topoCard
                    || b.bottom > fundoCard)) {
                continue;
            }
            boolean gigante = mediana > 0 && b != null
                    && b.height() >= mediana * 18 / 10;
            if (r.valor > 0 || v < RegrasV3.VALOR_MIN
                    || v > RegrasV3.VALOR_MAX_CARD || b == null
                    || (!gigante && !contextoMonetario)) {
                continue;
            }
            String vizinho = (i + 1 < elementos.size()
                    ? norm((String) elementos.get(i + 1)[0]) : "")
                    + (i > 0
                    ? norm((String) elementos.get(i - 1)[0]) : "");
            // Decimal solto vizinho de parcela (base/parada/
            // taxa/dinamica/espera) nao vira valor principal.
            if (vizinho.contains("km") || vizinho.contains("min")
                    || vizinho.contains("%")
                    || vizinho.contains("base")
                    || vizinho.contains("parada")
                    || vizinho.contains("taxa")
                    || vizinho.contains("dinamic")
                    || vizinho.contains("espera")) {
                continue;
            }
            r.valor = v;
        }
        // v60: banner de campanha na tela (lista 99, "R$ 96
        // garantidos") — valor redondo alto e a meta da
        // promocao, mesmo com o rotulo em outra linha do OCR.
        boolean contextoBanner = false;
        for (String l : r.linhas) {
            String n = norm(l);
            if (n.contains("garantid") || n.contains("campanha")
                    || n.contains("promocao")) {
                contextoBanner = true;
                break;
            }
        }
        if (contextoBanner && r.valor >= 50
                && Math.abs(r.valor - Math.round(r.valor)) < 0.001) {
            List<String> semBanner = new ArrayList<>();
            for (String l : r.linhas) {
                Matcher mb = RE_VALOR.matcher(l);
                boolean soBanner = mb.find()
                        && parseValor(mb.group(1)) >= 50
                        && Math.abs(parseValor(mb.group(1))
                                - Math.round(parseValor(mb.group(1))))
                                < 0.001;
                if (!soBanner) semBanner.add(l);
            }
            r.valor = maiorValor(semBanner);
            candidatos.removeIf(c -> c >= 50
                    && Math.abs(c - Math.round(c)) < 0.001);
            r.candidatos = candidatos.size();
        }
        // Lista com varios valores: primeiro provisorio.
        if (candidatos.size() > 1) {
            r.valor = candidatos.get(0);
        }
        if (r.valor > 0) {
            String canonica = brl(r.valor);
            if (!r.linhas.contains(canonica)) {
                r.linhas.add(1, canonica);
            }
        }
        return r;
    }

    /** Faixa do valor ampliada (mapa de cards): Uber valor
     *  a esquerda no topo do card; 99 valor gigante branco
     *  no centro sobre escuro. Sem inverter = tema claro;
     *  invertida+contraste = tema escuro. Null se nao der. */
    private Bitmap varianteFaixaValor(Bitmap original,
            String pacote, boolean inverter,
            double fracaoTopo, double fracaoBase) {
        try {
            int w = original.getWidth(), h = original.getHeight();
            boolean uber = pacote.contains("uber");
            // Proporcoes medidas: valor Uber y0,42-0,68
            // esquerda; 99 y0,46-0,64 centro, duas
            // polaridades. Relativo ao recorte capturado.
            int x0 = uber ? 0 : w * 15 / 100;
            int x1 = uber ? w * 70 / 100 : w * 85 / 100;
            double topo = fracaoTopo;
            double base = Math.max(topo + 0.1, fracaoBase);
            double vTopo = uber ? 0.42 : 0.46;
            double vBase = uber ? 0.68 : 0.64;
            int y0 = (int) Math.max(0, Math.min(h - 50,
                    (vTopo - topo) / (base - topo) * h));
            int y1 = (int) Math.max(y0 + 50, Math.min(h,
                    (vBase - topo) / (base - topo) * h));
            Bitmap regiao = Bitmap.createBitmap(original, x0, y0,
                    x1 - x0, y1 - y0);
            int larguraAlvo = Math.min(2200,
                    Math.max(regiao.getWidth(),
                            regiao.getWidth() * 2));
            float escala = (float) larguraAlvo
                    / regiao.getWidth();
            Bitmap ampliada = Bitmap.createScaledBitmap(regiao,
                    larguraAlvo,
                    Math.round(regiao.getHeight() * escala),
                    true);
            if (regiao != original && regiao != ampliada) {
                regiao.recycle();
            }
            if (!inverter) return ampliada;
            Bitmap saida = Bitmap.createBitmap(ampliada.getWidth(),
                    ampliada.getHeight(), Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(saida);
            Paint paint = new Paint();
            ColorMatrix cm = new ColorMatrix(new float[]{
                    -1.6f, 0, 0, 0, 255 * 1.3f,
                    0, -1.6f, 0, 0, 255 * 1.3f,
                    0, 0, -1.6f, 0, 255 * 1.3f,
                    0, 0, 0, 1, 0});
            paint.setColorFilter(new ColorMatrixColorFilter(cm));
            canvas.drawBitmap(ampliada, 0, 0, paint);
            ampliada.recycle();
            return saida;
        } catch (Throwable e) {
            registrarErro(e);
            return null;
        }
    }

    private void concluirOcr(String pacote, Bitmap original,
            long quando, Rect recorte, int tentativa,
            String recorteDesc, String nomeVariante,
            List<String> perdedoras, ResultadoOcr r,
            Rect limitesJanela, int tipoJanela,
            double fracaoTopo, String captureId) {
        Captura captura = capturaPorId(captureId);
        String tipoDerivado = tipoOferta(r.linhas);
        // Tipo da captura (arvore) so se mantem com evidencia;
        // OCR com evidencia propria manda. Sem prova dos dois
        // lados: desconhecida, nunca exclusiva por ausencia.
        if ("desconhecida".equals(tipoDerivado)
                && captura != null
                && !"desconhecida".equals(captura.tipoOferta)
                && !"estrutural".equals(captura.tipoOferta)) {
            tipoDerivado = captura.tipoOferta;
        }
        if (descartarSeCapturaEncerrada(captureId, pacote,
                "conclusao-ocr")) {
            original.recycle();
            return;
        }
        // OCR tambem passa pelo filtro de missao antes de qualquer
        // pouso na fila financeira. Preserva a prova no slot proprio;
        // bonus/7 de Y nunca vira valor de corrida nem candidato de aceite.
        if (RegrasV3.ehTelaMissaoOuPromocao(r.linhas)) {
            guardarImagemFeedback(original, captureId, pacote,
                    "missao", "missao");
            original.recycle();
            registrarMotivoOferta(pacote,
                    "ocr-tela-missao-promocao",
                    System.currentTimeMillis(), true);
            falharCaptura(captureId, "ocr-tela-missao-promocao");
            return;
        }
        String forma = formaOcr(r) + " recorte=" + recorteDesc
                + " variante-"
                + (r.valor > 0 ? "vencedora=" : "final=")
                + nomeVariante
                + " perdedoras="
                + (perdedoras.isEmpty() ? "nenhuma"
                        : String.join(",", perdedoras));
        if (r.valor <= 0 && tentativa == 1) {
            // Imagem NAO guarda antes do retry (B8): a do
            // pacote e a da foto que pousou, amarrada ao
            // captureId dela - nunca imagem solta de outra
            // corrida/tentativa (pacote feedback 13).
            original.recycle();
            registrarLogMascarado("ocr sem valor (" + appCurto(pacote)
                    + ") tentativa=1 forma: " + forma
                    + " - segunda foto");
            heartbeatHandler.postDelayed(
                    () -> capturarCard(pacote, recorte, quando, 2,
                            limitesJanela == null ? null
                                    : new Rect(limitesJanela),
                            tipoJanela, fracaoTopo,
                            captureId),
                    700);
            return;
        }
        carregarContadores();
        if (r.valor > 0) contOfertaOcrValor++;
        derivaLayout.registrarTentativaCard(pacote, r.valor > 0);
        flushContadores(true);
        registrarMotivoOferta(pacote,
                r.valor > 0 ? "ocr-com-valor"
                        : "ocr-sem-valor-reconhecido",
                System.currentTimeMillis(), r.valor <= 0);
        registrarLogMascarado("ocr "
                + (r.valor > 0 ? "com valor" : "sem valor")
                + " (" + appCurto(pacote) + ") tentativa="
                + tentativa + " forma: " + forma);
        // Discriminador minimo pos-OCR (fonte unica de botao).
        boolean discriminador = temAceitar(r.linhas);
        boolean temKm = false;
        boolean temTempo = false;
        for (String l : r.linhas) {
            String n = norm(l);
            if (n.contains("por km") || n.contains("/km")
                    || RE_MIN_KM.matcher(l).find()
                    || DetectorOferta.ehBotaoSelecionar(n)
                    || !categoriaDaTela(
                            java.util.Collections.singletonList(l))
                            .isEmpty()) {
                discriminador = true;
            }
            if (RE_KM.matcher(l).find()) temKm = true;
            if (RE_MIN.matcher(l).find()) temTempo = true;
        }
        // Uber pre-validado pela arvore (fase oferta + sinal
        // de card): o recorte geometrico pode cortar categoria/
        // botao embora reconheca o preco.
        boolean ofertaUberPreValidada = pacote != null
                && pacote.toLowerCase(Locale.ROOT).contains("uber")
                && (captura == null || !captura.alternativa);
        boolean discriminadorForte = LeitorDecisoes
                .ocrAlternativaAprovada(r.linhas, r.valor);
        // Motor novo 31/12: OCR com valor plausivel + km/tempo
        // sem discriminador NAO descarta - vira candidato
        // conferir com motivo nomeado (marcador tecnico na
        // fila, tipo desconhecida sem prova, fora do bruto
        // ate o Dart provar aceite/casamento). Descarte so
        // sem valor plausivel ou sem km/tempo, sempre nomeado
        // e contado.
        boolean conferir = LeitorDecisoes.ocrCandidatoConferir(
                r.valor, temKm, temTempo);
        boolean alternativaSemForte = captura != null
                && captura.alternativa && !discriminadorForte;
        boolean comumSemDiscriminador = r.valor > 0
                && !discriminador && !ofertaUberPreValidada
                && !alternativaSemForte;
        if ((alternativaSemForte || comumSemDiscriminador)
                && !conferir) {
            // Motor V3: guarda foto no slot descarte_missao
            // para provar tela/deriva antes de reciclar.
            guardarImagemFeedback(original, captureId, pacote,
                    tipoDerivado, "descarte");
            original.recycle();
            if (alternativaSemForte) {
                TaxonomiaFalha.registrar(this, "ENT", pacote,
                        true,
                        "captura-alternativa-sem-discriminador",
                        captureId);
                alternativaSemCardAteMs.put(
                        captura.chaveAlternativa,
                        System.currentTimeMillis() + 60000);
            }
            registrarMotivoOferta(pacote,
                    "ocr-sem-discriminador-descartado",
                    System.currentTimeMillis(), true);
            falharCaptura(captureId, alternativaSemForte
                    ? "alternativa-sem-discriminador"
                    : "ocr-sem-discriminador");
            return;
        }
        boolean pousoConferir = conferir
                && (alternativaSemForte
                        || comumSemDiscriminador);
        if (pousoConferir) {
            if (!r.linhas.contains(MARCADOR_OCR_CONFERIR)) {
                r.linhas.add(MARCADOR_OCR_CONFERIR);
            }
            // Sem prova de tipo: desconhecida, nunca exclusiva
            // por ausencia.
            tipoDerivado = "desconhecida";
            registrarMotivoOferta(pacote,
                    "ocr-conferir-sem-discriminador",
                    System.currentTimeMillis(), false);
        }
        if (r.valor > 0 && captura != null) {
            ultimaAssinaturaCapturaComValorPorPacote.put(
                    pacote, captura.assinatura);
        }
        // Imagem guardada amarrada ao captureId que a gerou,
        // so no pouso final e com a captura ainda valida; o
        // feedback usa esta imagem COM seu id/hora (prefs),
        // nunca imagem solta de outra corrida.
        if (motivoDescarteCaptura(captureId, pacote) == null) {
            guardarImagemFeedback(original, captureId, pacote,
                    tipoDerivado);
        }
        original.recycle();
        enfileirar(pacote, r.linhas, quando, captureId,
                tipoDerivado,
                captura != null && captura.alternativa
                        ? "ocr-alternativa" : "ocr");
        if (captura != null) {
            captura.pouso = pousoConferir
                    ? "conferir-sem-discriminador"
                    : (r.valor > 0 ? "enfileirado-com-valor"
                            : "enfileirado-sem-valor");
        }
        // Consumida pelo OCR, mas identidade VIVA
        // (Imediato 3): segundo OCR nao pousa de novo
        // (consumidaOcr), e o aceite/encerrada seguintes
        // ainda resolvem para este captureId. Fechar aqui
        // removia a ativa e o aceite caia sem identidade.
        if (captura != null) {
            synchronized (travaCapturas) {
                captura.consumidaOcr = true;
                capturaAtivaPorPacote.put(pacote, captura.id);
                ultimaIdentidadePorPacote.put(pacote,
                        captura.id);
            }
        }
        registrarResumoCaptura(captura);
    }

    /** Forma mascarada do OCR: so contagens e posicao relativa,
     *  nenhum texto da tela. */
    private String formaOcr(ResultadoOcr r) {
        return "blocos=" + r.blocos + " linhas=" + r.nLinhas
                + " elementos=" + r.elementos
                + " parcial-monetario="
                + (r.parcialMonetario ? "sim" : "nao")
                + " decimais=" + r.decimais
                + " candidatos=" + r.candidatos
                + " maior-numero-altura=" + r.maiorNumAlturaPct
                + "% y=" + r.maiorNumYPct + "%";
    }

    @Override
    public void onInterrupt() {
        // Nada a fazer: servico somente de leitura.
    }
}
