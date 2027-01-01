package br.com.marcusaben.controle;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;

import androidx.core.content.FileProvider;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.List;
import java.nio.charset.StandardCharsets;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

/**
 * Salvar/abrir arquivo de backup pelo seletor do Android (SAF):
 * sem permissao de armazenamento, o motorista escolhe onde fica.
 */
public class ArquivosChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/arquivos";
    private static final int REQ_SALVAR = 1401;
    private static final int REQ_ABRIR = 1402;
    private final Activity activity;
    private MethodChannel.Result resultadoSalvar;
    private MethodChannel.Result resultadoAbrir;
    private String conteudoPendente;

    public ArquivosChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler((call, result) -> {
            if ("salvarArquivo".equals(call.method)) {
                resultadoSalvar = result;
                conteudoPendente = call.argument("conteudo");
                Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("application/json");
                intent.putExtra(Intent.EXTRA_TITLE,
                        (String) call.argument("nome"));
                try {
                    activity.startActivityForResult(intent, REQ_SALVAR);
                } catch (Exception e) {
                    resultadoSalvar = null;
                    result.success(false);
                }
            } else if ("abrirArquivo".equals(call.method)) {
                resultadoAbrir = result;
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("*/*");
                intent.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{
                        "application/json", "text/plain"});
                try {
                    activity.startActivityForResult(intent, REQ_ABRIR);
                } catch (Exception e) {
                    resultadoAbrir = null;
                    result.success(null);
                }
            } else if ("compartilharImagem".equals(call.method)) {
                // v58: card de resumo (PNG) pro WhatsApp etc. Grava
                // no cache compartilhado e abre o seletor do Android.
                try {
                    byte[] bytes = call.argument("bytes");
                    String texto = call.argument("texto");
                    File dir = new File(activity.getCacheDir(),
                            "compartilhados");
                    if (!dir.exists()) dir.mkdirs();
                    File png = new File(dir, "resumo-controle.png");
                    try (FileOutputStream out = new FileOutputStream(png)) {
                        out.write(bytes);
                    }
                    Uri uri = FileProvider.getUriForFile(activity,
                            activity.getPackageName() + ".fileprovider", png);
                    Intent intent = new Intent(Intent.ACTION_SEND);
                    intent.setType("image/png");
                    intent.putExtra(Intent.EXTRA_STREAM, uri);
                    if (texto != null) {
                        intent.putExtra(Intent.EXTRA_TEXT, texto);
                    }
                    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    activity.startActivity(Intent.createChooser(intent,
                            "Compartilhar resumo"));
                    result.success(true);
                } catch (Exception e) {
                    result.success(false);
                }
            } else if ("compartilharCsv".equals(call.method)) {
                try {
                    String conteudo = call.argument("conteudo");
                    String nome = call.argument("nome");
                    if (conteudo == null) {
                        result.success(false);
                        return;
                    }
                    if (nome == null || nome.trim().isEmpty()) {
                        nome = "corridas-controle.csv";
                    }
                    String nomeSeguro = new File(nome).getName();
                    File dir = new File(activity.getCacheDir(),
                            "compartilhados");
                    if (!dir.exists()) dir.mkdirs();
                    File csvFile = new File(dir, nomeSeguro);
                    try (FileOutputStream out = new FileOutputStream(csvFile)) {
                        // BOM UTF-8 para abrir acentuação direto no Excel/Sheets.
                        out.write(new byte[]{(byte) 0xEF, (byte) 0xBB, (byte) 0xBF});
                        out.write(conteudo.getBytes(StandardCharsets.UTF_8));
                    }
                    Uri uri = FileProvider.getUriForFile(activity,
                            activity.getPackageName() + ".fileprovider", csvFile);
                    Intent intent = new Intent(Intent.ACTION_SEND);
                    intent.setType("text/csv");
                    intent.putExtra(Intent.EXTRA_STREAM, uri);
                    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    activity.startActivity(Intent.createChooser(intent,
                            "Enviar CSV das corridas"));
                    result.success(true);
                } catch (Exception e) {
                    result.success(false);
                }
            } else {
                result.notImplemented();
            }
        });
    }

    public boolean onActivityResult(int requestCode, int resultCode,
                                    Intent data) {
        if (requestCode == REQ_SALVAR && resultadoSalvar != null) {
            boolean ok = false;
            if (resultCode == Activity.RESULT_OK && data != null
                    && data.getData() != null && conteudoPendente != null) {
                try (OutputStream out = activity.getContentResolver()
                        .openOutputStream(data.getData())) {
                    if (out != null) {
                        out.write(conteudoPendente
                                .getBytes(StandardCharsets.UTF_8));
                        ok = true;
                    }
                } catch (Exception ignored) {
                }
            }
            resultadoSalvar.success(ok);
            resultadoSalvar = null;
            conteudoPendente = null;
            return true;
        }
        if (requestCode == REQ_ABRIR && resultadoAbrir != null) {
            String texto = null;
            if (resultCode == Activity.RESULT_OK && data != null
                    && data.getData() != null) {
                Uri uri = data.getData();
                try (InputStream in = activity.getContentResolver()
                        .openInputStream(uri)) {
                    if (in != null) {
                        ByteArrayOutputStream buffer =
                                new ByteArrayOutputStream();
                        byte[] pedaco = new byte[8192];
                        int lidos;
                        while ((lidos = in.read(pedaco)) > 0) {
                            buffer.write(pedaco, 0, lidos);
                            if (buffer.size() > 10 * 1024 * 1024) break;
                        }
                        texto = buffer.toString(
                                StandardCharsets.UTF_8.name());
                    }
                } catch (Exception ignored) {
                }
            }
            resultadoAbrir.success(texto);
            resultadoAbrir = null;
            return true;
        }
        return false;
    }
}
