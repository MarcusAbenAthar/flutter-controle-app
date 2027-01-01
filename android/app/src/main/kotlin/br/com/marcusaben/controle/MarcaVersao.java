package br.com.marcusaben.controle;

import android.content.Context;
import android.content.pm.PackageInfo;
import android.os.Build;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * v70 (Marcus 26/12 20:12): marca d'agua de versao nos
 * diagnosticos/feedback — "como se fosse uma marca d'agua da
 * versao que o diagnostico foi feito... o feedback dos dois
 * vao acabar misturando".
 *
 * Cada evento/contador/snapshot carrega a versao vigente no
 * momento da CAPTURA (versionName+versionCode lidos do
 * pacote instalado), nao so a versao do envio. Buffer que
 * atravessa atualizacao sai separado/etiquetado por versao
 * de origem. Feedback antigo ja gerado (v68 e anteriores)
 * nao ganha carimbo retroativo: a separacao vale da v70 em
 * diante; pacotes antigos se distinguem pela data/hora.
 */
final class MarcaVersao {
    private MarcaVersao() {}

    static int codigo(Context ctx) {
        try {
            PackageInfo info = ctx.getPackageManager()
                    .getPackageInfo(ctx.getPackageName(), 0);
            return Build.VERSION.SDK_INT >= 28
                    ? (int) info.getLongVersionCode()
                    : info.versionCode;
        } catch (Throwable t) {
            return 0;
        }
    }

    static String nome(Context ctx) {
        try {
            PackageInfo info = ctx.getPackageManager()
                    .getPackageInfo(ctx.getPackageName(), 0);
            return info.versionName == null ? "" : info.versionName;
        } catch (Throwable t) {
            return "";
        }
    }

    /** Etiqueta curta: "(v70 • 1.64.0)". Parenteses de
     *  proposito: colchetes sao a marca de fase do dump. */
    static String etiqueta(Context ctx) {
        int c = codigo(ctx);
        String n = nome(ctx);
        if (c <= 0 && n.isEmpty()) return "(versao desconhecida)";
        if (n.isEmpty()) return "(v" + c + ")";
        if (c <= 0) return "(" + n + ")";
        return "(v" + c + " \u2022 " + n + ")";
    }

    /** Cabecalho visivel no topo de arquivo de texto do
     *  pacote: versao, versionCode e momento da geracao. */
    static String cabecalho(Context ctx, String titulo) {
        String quando = new SimpleDateFormat(
                "dd/MM/yyyy HH:mm:ss", Locale.getDefault())
                .format(new Date());
        return titulo + " " + etiqueta(ctx) + "\n"
                + "Marca d'agua de versao: gerado em " + quando
                + " na versao " + nome(ctx)
                + " (versionCode " + codigo(ctx) + "). "
                + "Cada registro carrega a versao em que foi "
                + "capturado.\n\n";
    }

    /** Nome de arquivo com versao + data/hora:
     *  feedback-v70-1.64.0-20261226-201500.zip */
    static String nomeArquivo(Context ctx, String prefixo,
                              String extensao) {
        String carimbo = new SimpleDateFormat(
                "yyyyMMdd-HHmmss", Locale.getDefault())
                .format(new Date());
        return prefixo + "-v" + codigo(ctx) + "-" + nome(ctx)
                + "-" + carimbo + extensao;
    }

    /** Manifesto JSON do pacote com campo de versao. */
    static String manifesto(Context ctx, String tipo,
                            boolean comImagem,
                            String imagemVersaoOrigem) {
        String quando = new SimpleDateFormat(
                "yyyy-MM-dd'T'HH:mm:ss", Locale.getDefault())
                .format(new Date());
        StringBuilder b = new StringBuilder();
        b.append("{\n");
        b.append("  \"app\": \"Controle Diario\",\n");
        b.append("  \"tipo\": \"").append(tipo).append("\",\n");
        b.append("  \"versao\": \"").append(nome(ctx)).append("\",\n");
        b.append("  \"versionCode\": ").append(codigo(ctx))
                .append(",\n");
        b.append("  \"geradoEm\": \"").append(quando).append("\",\n");
        b.append("  \"comImagemOcr\": ").append(comImagem);
        if (imagemVersaoOrigem != null
                && !imagemVersaoOrigem.isEmpty()) {
            b.append(",\n  \"imagemVersaoOrigem\": \"")
                    .append(imagemVersaoOrigem).append("\"");
        }
        b.append("\n}\n");
        return b.toString();
    }
}
