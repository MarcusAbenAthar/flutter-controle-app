package br.com.marcusaben.controle;

import android.content.Context;
import android.content.SharedPreferences;

import java.text.SimpleDateFormat;
import java.util.Arrays;
import java.util.Date;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * v71 (Marcus 26/12 22:02): taxonomia de falha do leitor —
 * camada de OBSERVABILIDADE. So etiqueta e registra o que
 * ja acontece, nos pontos de descarte/divergencia que ja
 * existiam. NENHUMA regra de leitura, classificacao,
 * casamento, fila, fechamento, OCR, throttle ou notificacao
 * muda aqui.
 *
 * Linha no log mascarado:
 *   (v71 - 1.65.0) [FALHA] ts=HH:MM:SS sigla=CLS|ENT|CAS|FCH
 *   pkg=uber|99 ocr=0|1 motivo=<lista-fechada>
 *   sig=<hash-curto> v=vNN
 *
 * Zero PII estrito: sem nome de passageiro, placa, endereco
 * ou texto livre da tela — so sigla, motivo fechado, numeros
 * e hash curto da assinatura (a assinatura em si nunca e
 * gravada). v = versao da CAPTURA (marca d'agua da v70).
 * Espelho de lib/services/taxonomia_falha.dart - mesma lista
 * fechada dos dois lados (motor novo 31/12: motivos novos
 * ocr-conferir-sem-discriminador, fase-oferta-sem-sinal-card,
 * tela-virou-aceite-antes-foto e recaptura-agendada precisam
 * entrar no espelho Dart na frente dele).
 */
final class TaxonomiaFalha {
    private TaxonomiaFalha() {}

    private static final Map<String, Set<String>> MOTIVOS =
            new HashMap<>();
    static {
        MOTIVOS.put("CLS", new HashSet<>(Arrays.asList(
                "campanha-ganho-garantido",
                "preferencias-aceitar-dinheiro",
                "tela-ignorada",
                "abastece-combustivel",
                "taxa-por-minuto",
                "taxa-deslocamento",
                "total-do-dia",
                "ocr-sem-discriminador",
                "ocr-conferir-sem-discriminador",
                "reparo-valor-abaixo-de-2",
                "reparo-historico-contaminado",
                "card-estrutural-expirado-sem-aceite",
                "tipo-oferta-desconhecida",
                "outro-cls")));
        MOTIVOS.put("ENT", new HashSet<>(Arrays.asList(
                "throttle-sem-sinal-forte",
                "teto-de-coletas",
                "janela-de-outro-app",
                "arvore-vazia",
                "sem-pacote",
                "erro-interno",
                "captura-vazia",
                "captura-preta",
                "captura-indisponivel",
                "ocr-sem-valor-reconhecido",
                "mesma-aparicao",
                "captura-alternativa-sem-discriminador",
                "fase-oferta-sem-sinal-card",
                "tela-virou-aceite-antes-foto",
                "recaptura-agendada",
                "imagem-feedback-sem-protecao",
                "outro-ent")));
        MOTIVOS.put("CAS", new HashSet<>(Arrays.asList(
                "placeholder-vs-pontuado",
                "card-ambiguo-varios-candidatos",
                "valor-repetido-entre-apps",
                "km-incompleto-no-card",
                "aceite-sem-retrato",
                "evento-de-ciclo-obsoleto",
                "aceite-repetido-de-corrida-encerrada",
                "andamento-atrasado-sem-alvo",
                "embarque-atrasado-sem-alvo",
                "ocr-sem-capture-id",
                "ocr-captura-desconhecida",
                "ocr-captura-outro-pacote",
                "ocr-captura-substituida",
                "ocr-captura-encerrada",
                "ocr-captura-expirada",
                "outro-cas")));
        MOTIVOS.put("FCH", new HashSet<>(Arrays.asList(
                "delta-em-quarentena",
                "valor-final-nao-aplicado",
                "encerrada-sem-valor",
                "ganhos-revisitado-sem-pendente",
                "tela-final-anterior-ao-fechamento",
                "fechamento-por-cronometro",
                "outro-fch")));
    }

    static String motivoFechado(String sigla, String motivo) {
        Set<String> lista = MOTIVOS.get(sigla);
        if (lista != null && lista.contains(motivo)) return motivo;
        return "outro-" + sigla.toLowerCase(Locale.ROOT);
    }

    /** Hash curto FNV-1a (4 hex) da assinatura; a assinatura
     *  em si nunca e gravada. */
    static String sigCurto(String assinatura) {
        int h = 0x811c9dc5;
        String s = assinatura == null ? "" : assinatura;
        for (int i = 0; i < s.length(); i++) {
            h ^= s.charAt(i);
            h *= 0x01000193;
        }
        return String.format(Locale.ROOT, "%04x", h & 0xffff);
    }

    static String pkgCurto(String pacote) {
        return pacote != null && pacote.contains("uber")
                ? "uber" : "99";
    }

    // Dedupe de emissao: mesma sigla+motivo+pkg+sig em janela
    // curta nao inunda o log (observabilidade leve; nao muda
    // nenhuma decisao, so quantas linhas iguais nascem).
    private static final Map<String, Long> ULTIMA_EMISSAO =
            new HashMap<>();
    private static final long JANELA_DEDUPE_MS = 30000;

    /** Emite a linha [FALHA] no log mascarado. Nunca lanca:
     *  etiquetar nao pode derrubar o servico nem mudar o
     *  caminho que ja existia. */
    static synchronized void registrar(Context ctx, String sigla,
            String pacote, boolean ocr, String motivo,
            String assinatura) {
        try {
            String motivoOk = motivoFechado(sigla, motivo);
            String sig = sigCurto(assinatura);
            String pkg = pkgCurto(pacote);
            long agora = System.currentTimeMillis();
            String chave = sigla + "|" + motivoOk + "|" + pkg
                    + "|" + sig;
            Long ultima = ULTIMA_EMISSAO.get(chave);
            if (ultima != null
                    && agora - ultima < JANELA_DEDUPE_MS) {
                return;
            }
            ULTIMA_EMISSAO.put(chave, agora);
            if (ULTIMA_EMISSAO.size() > 1000) {
                ULTIMA_EMISSAO.values().removeIf(
                        t -> agora - t >= JANELA_DEDUPE_MS);
            }
            String ts = new SimpleDateFormat("HH:mm:ss",
                    Locale.getDefault()).format(new Date(agora));
            String linha = "[FALHA] ts=" + ts + " sigla=" + sigla
                    + " pkg=" + pkg + " ocr=" + (ocr ? 1 : 0)
                    + " motivo=" + motivoOk + " sig=" + sig
                    + " v=v" + MarcaVersao.codigo(ctx);
            CapacidadeDiagnostico.anexarLog(ctx,
                    MarcaVersao.etiqueta(ctx) + " " + linha);
        } catch (Throwable ignored) {
        }
    }
}
