package br.com.marcusaben.controle;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

import androidx.annotation.NonNull;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "br.com.marcusaben.controle/storage";
    private VozChannel vozChannel;
    private LembreteChannel lembreteChannel;
    private ArquivosChannel arquivosChannel;
    private LocalizacaoChannel localizacaoChannel;
    private final ExecutorService storageExecutor =
            Executors.newSingleThreadExecutor();

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        SharedPreferences prefs =
                getSharedPreferences("controle", Context.MODE_PRIVATE);
        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    String key = call.argument("key");
                    if ("get".equals(call.method)) {
                        result.success(prefs.getString(key, null));
                    } else if ("set".equals(call.method)) {
                        String value = call.argument("value");
                        if (key == null || value == null) {
                            result.error("STORAGE_SET",
                                    "Chave/valor invalido", null);
                            return;
                        }
                        // Mesma garantia de durabilidade de setMany:
                        // commit sincronico em executor, nunca na thread principal.
                        try {
                            storageExecutor.execute(() -> {
                                boolean persisted = prefs.edit()
                                        .putString(key, value).commit();
                                runOnUiThread(() -> {
                                    if (persisted) {
                                        result.success(null);
                                    } else {
                                        result.error("STORAGE_SET",
                                                "Falha ao persistir valor", null);
                                    }
                                });
                            });
                        } catch (java.util.concurrent.RejectedExecutionException erro) {
                            result.error("STORAGE_SET",
                                    "Executor de armazenamento indisponivel",
                                    erro);
                        }
                    } else if ("setMany".equals(call.method)) {
                        Object rawValues = call.argument("values");
                        if (!(rawValues instanceof java.util.Map)) {
                            result.error("STORAGE_SET_MANY",
                                    "Mapa de valores invalido", null);
                            return;
                        }
                        @SuppressWarnings("unchecked")
                        java.util.Map<String, Object> values =
                                (java.util.Map<String, Object>) rawValues;
                        SharedPreferences.Editor editor = prefs.edit();
                        for (java.util.Map.Entry<String, Object> entry
                                : values.entrySet()) {
                            if (entry.getKey() == null
                                    || !(entry.getValue() instanceof String)) {
                                result.error("STORAGE_SET_MANY",
                                        "Chave/valor invalido", null);
                                return;
                            }
                            editor.putString(entry.getKey(),
                                    (String) entry.getValue());
                        }
                        // Commit em executor dedicado: e sincrono no disco,
                        // mas nao bloqueia a thread principal do Flutter.
                        try {
                            storageExecutor.execute(() -> {
                                boolean persisted = editor.commit();
                                runOnUiThread(() -> {
                                    if (persisted) {
                                        result.success(null);
                                    } else {
                                        result.error("STORAGE_SET_MANY",
                                                "Falha ao persistir valores", null);
                                    }
                                });
                            });
                        } catch (java.util.concurrent.RejectedExecutionException erro) {
                            result.error("STORAGE_SET_MANY",
                                    "Executor de armazenamento indisponivel",
                                    erro);
                        }
                    } else {
                        result.notImplemented();
                    }
                });
        vozChannel = new VozChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        new GoogleLoginChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        lembreteChannel = new LembreteChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        arquivosChannel = new ArquivosChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        localizacaoChannel = new LocalizacaoChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        new LeituraCorridaChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        new BolinhaChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        new AtualizacaoChannel(this,
                flutterEngine.getDartExecutor().getBinaryMessenger());
        // v41: garante a verificacao periodica agendada (e limpa
        // pronta obsoleta) a cada abertura, sem custo se ja esta.
        // O método também limpa jobs antigos quando o flavor é loja.
        AtualizacaoAutomatica.aoAtualizarOuReiniciar(this);
    }

    @Override
    protected void onNewIntent(@NonNull Intent intent) {
        super.onNewIntent(intent);
        // Toque na notificacao do leitor com o app ja aberto:
        // guarda o intent novo para o Dart ler "abrir_leitor".
        setIntent(intent);
    }

    @Override
    public void onRequestPermissionsResult(int requestCode,
                                           @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        if (vozChannel != null
                && vozChannel.onRequestPermissionsResult(requestCode, permissions, grantResults)) {
            return;
        }
        if (lembreteChannel != null
                && lembreteChannel.onRequestPermissionsResult(requestCode, permissions, grantResults)) {
            return;
        }
        if (localizacaoChannel != null
                && localizacaoChannel.onRequestPermissionsResult(requestCode, permissions, grantResults)) {
            return;
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode,
                                    Intent data) {
        if (arquivosChannel != null
                && arquivosChannel.onActivityResult(requestCode, resultCode, data)) {
            return;
        }
        super.onActivityResult(requestCode, resultCode, data);
    }

    @Override
    protected void onDestroy() {
        if (vozChannel != null) vozChannel.dispose();
        storageExecutor.shutdown();
        super.onDestroy();
    }
}
