package br.com.marcusaben.controle;

import java.util.Arrays;
import java.util.List;

/**
 * Motor V3 — politica pura do cofre de fotos (teto e tamanho
 * fechados por desenho e auditoria do Piloto):
 * - exatamente 4 slots locais (sem janela de 30 min que apaga
 *   a prova antes do feedback):
 *     1) oferta_uber
 *     2) oferta_99
 *     3) encerrada_suspeita
 *     4) descarte_missao
 * - lado maior <= 720 px, JPEG q=55, <= 60 KB por foto,
 *   <= 240 KB total em disco.
 * Zero dependencia de Android: testavel em JVM.
 */
final class PoliticaCofreFotosV3 {

    static final String SLOT_OFERTA_UBER = "oferta_uber";
    static final String SLOT_OFERTA_99 = "oferta_99";
    static final String SLOT_ENCERRADA_SUSPEITA =
            "encerrada_suspeita";
    static final String SLOT_DESCARTE_MISSAO =
            "descarte_missao";

    static final List<String> SLOTS = Arrays.asList(
            SLOT_OFERTA_UBER,
            SLOT_OFERTA_99,
            SLOT_ENCERRADA_SUSPEITA,
            SLOT_DESCARTE_MISSAO
    );

    static final List<String> PRIORIDADE_PACOTE = Arrays.asList(
            SLOT_DESCARTE_MISSAO,
            SLOT_ENCERRADA_SUSPEITA,
            SLOT_OFERTA_99,
            SLOT_OFERTA_UBER
    );

    static final int MAX_FOTOS = 4;
    static final int MAX_LADO_PX = 720;
    static final int JPEG_QUALIDADE = 55;
    static final int MAX_BYTES_FOTO = 60 * 1024;
    static final int MAX_BYTES_TOTAL = 240 * 1024;
    static final int LIMITE_PACOTE_CHARS = 195_000;

    private PoliticaCofreFotosV3() {
    }

    static String escolherSlot(String pacote,
            String categoriaCaptura) {
        if ("descarte".equals(categoriaCaptura)
                || "missao".equals(categoriaCaptura)) {
            return SLOT_DESCARTE_MISSAO;
        }
        if ("encerrada".equals(categoriaCaptura)) {
            return SLOT_ENCERRADA_SUSPEITA;
        }
        if (pacote != null
                && pacote.toLowerCase(java.util.Locale.ROOT)
                        .contains("uber")) {
            return SLOT_OFERTA_UBER;
        }
        return SLOT_OFERTA_99;
    }

    static boolean slotValido(String slot) {
        return slot != null && SLOTS.contains(slot);
    }

    /**
     * Foto encerrada_suspeita sem identidade de ciclo ganha
     * id de PROVA declarado (reauditoria, parcial 2): a foto
     * existe para o feedback sem fingir captureId de card/
     * ciclo. Com identidade provada, o id dela e mantido.
     */
    static final String PREFIXO_ID_PROVA = "prova-encerrada-";

    static String idProvaEncerradaSuspeita(String captureId,
            String idGerado) {
        if (captureId != null && !captureId.isEmpty()) {
            return captureId;
        }
        return PREFIXO_ID_PROVA
                + (idGerado == null ? "" : idGerado);
    }

    static boolean ehIdProvaDeclarado(String id) {
        return id != null && id.startsWith(PREFIXO_ID_PROVA)
                && id.length() > PREFIXO_ID_PROVA.length();
    }

    /** Metadado POR SLOT (Imediato 6): cada foto carrega o
     *  proprio captureId/cycleId/hora; o metadado global e
     *  so compatibilidade da ultima foto, nunca a verdade
     *  dos outros slots. */
    static String chaveMetadado(String chaveBase, String slot) {
        return chaveBase + "__slot_" + slot;
    }

    /**
     * Recupera o slot da metadata da ultima foto persistida.
     * A metadata de captureId e global; portanto o pacote deve
     * ler exatamente o slot gravado por essa mesma captura,
     * antes de recorrer a slots antigos como compatibilidade.
     */
    static String slotDaDescricao(String descricao) {
        if (descricao == null) return "";
        int inicio = descricao.lastIndexOf("[slot=");
        if (inicio < 0) return "";
        int fim = descricao.indexOf(']', inicio);
        if (fim < 0) return "";
        String slot = descricao.substring(inicio + 6, fim).trim();
        return slotValido(slot) ? slot : "";
    }

    /** Dimensoes proporcionais cabendo dentro de MAX_LADO_PX. */
    static int[] calcularDimensoes(int largura, int altura) {
        if (largura <= 0 || altura <= 0) {
            return new int[]{1, 1};
        }
        int maior = Math.max(largura, altura);
        if (maior <= MAX_LADO_PX) {
            return new int[]{largura, altura};
        }
        float escala = (float) MAX_LADO_PX / (float) maior;
        return new int[]{
                Math.max(1, Math.round(largura * escala)),
                Math.max(1, Math.round(altura * escala))
        };
    }

    static boolean tamanhoPermitido(int bytesFoto,
            int totalAposTroca) {
        return bytesFoto > 0
                && bytesFoto <= MAX_BYTES_FOTO
                && totalAposTroca <= MAX_BYTES_TOTAL;
    }
}
