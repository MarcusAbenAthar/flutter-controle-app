package br.com.marcusaben.controle;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import java.util.ArrayList;
import java.util.Locale;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

/**
 * Voz nativa do Android (reconhecimento + TTS em pt-BR) exposta ao
 * Flutter pelo canal "br.com.marcusaben.controle/voz".
 * Equivalente aos plugins speech_to_text/flutter_tts, sem dependências
 * novas: só APIs do próprio Android (SpeechRecognizer/TextToSpeech).
 */
public class VozChannel {
    private static final String CHANNEL = "br.com.marcusaben.controle/voz";
    private static final int REQ_MICROFONE = 4711;
    /** Android 16 (SDK 36): primeiro com AppFunctions (Gemini). */
    private static final int SDK_MINIMO_GEMINI = 36;

    private final Activity activity;
    private final Handler handler = new Handler(Looper.getMainLooper());

    private MethodChannel.Result permissaoPendente;
    private SpeechRecognizer recognizer;
    private MethodChannel.Result escutaPendente;
    private TextToSpeech tts;
    private boolean ttsPronto = false;
    private boolean ttsFalhou = false;
    private MethodChannel.Result falaPendente;
    private String falaAguardandoInit;

    public VozChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL).setMethodCallHandler((call, result) -> {
            switch (call.method) {
                case "sdkInt":
                    result.success(Build.VERSION.SDK_INT);
                    break;
                case "appFunctionsDisponivel":
                    result.success(appFunctionsDisponivel());
                    break;
                case "permissaoMicrofone":
                    pedirPermissaoMicrofone(result);
                    break;
                case "ouvir":
                    ouvir(result);
                    break;
                case "pararDeOuvir":
                    pararDeOuvir();
                    result.success(null);
                    break;
                case "falar":
                    falar(call.argument("texto"), result);
                    break;
                case "pararDeFalar":
                    if (tts != null) tts.stop();
                    concluirFala();
                    result.success(null);
                    break;
                default:
                    result.notImplemented();
            }
        });
    }

    /**
     * O caminho do Gemini só existe se o aparelho for Android 16+
     * (AppFunctions) E o serviço AppFunctions deste app estiver
     * registrado no sistema. Sem isso, o Dart cai no botão interno.
     */
    private boolean appFunctionsDisponivel() {
        if (Build.VERSION.SDK_INT < SDK_MINIMO_GEMINI) return false;
        try {
            Intent intent = new Intent("android.app.appfunctions.AppFunctionService");
            intent.setPackage(activity.getPackageName());
            return !activity.getPackageManager()
                    .queryIntentServices(intent, 0).isEmpty();
        } catch (Exception e) {
            return false;
        }
    }

    private boolean temPermissaoMicrofone() {
        return ContextCompat.checkSelfPermission(activity,
                Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED;
    }

    private void pedirPermissaoMicrofone(MethodChannel.Result result) {
        if (temPermissaoMicrofone()) {
            result.success(true);
            return;
        }
        permissaoPendente = result;
        ActivityCompat.requestPermissions(activity,
                new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MICROFONE);
    }

    public boolean onRequestPermissionsResult(int requestCode,
                                              @NonNull String[] permissions,
                                              @NonNull int[] grantResults) {
        if (requestCode != REQ_MICROFONE) return false;
        boolean concedida = grantResults.length > 0
                && grantResults[0] == PackageManager.PERMISSION_GRANTED;
        if (permissaoPendente != null) {
            permissaoPendente.success(concedida);
            permissaoPendente = null;
        }
        return true;
    }

    private void ouvir(MethodChannel.Result result) {
        if (!temPermissaoMicrofone()) {
            result.error("sem_permissao", "Permissão de microfone negada", null);
            return;
        }
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.error("indisponivel", "Reconhecimento de voz indisponível", null);
            return;
        }
        pararDeOuvir();
        escutaPendente = result;
        recognizer = SpeechRecognizer.createSpeechRecognizer(activity);
        recognizer.setRecognitionListener(new RecognitionListener() {
            @Override public void onReadyForSpeech(Bundle params) {}
            @Override public void onBeginningOfSpeech() {}
            @Override public void onRmsChanged(float rmsdB) {}
            @Override public void onBufferReceived(byte[] buffer) {}
            @Override public void onEndOfSpeech() {}
            @Override public void onPartialResults(Bundle partialResults) {}
            @Override public void onEvent(int eventType, Bundle params) {}

            @Override
            public void onError(int error) {
                String codigo;
                switch (error) {
                    case SpeechRecognizer.ERROR_NO_MATCH:
                    case SpeechRecognizer.ERROR_SPEECH_TIMEOUT:
                        codigo = "nao_entendi";
                        break;
                    case SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS:
                        codigo = "sem_permissao";
                        break;
                    case SpeechRecognizer.ERROR_CLIENT:
                    case SpeechRecognizer.ERROR_RECOGNIZER_BUSY:
                        codigo = "cancelado";
                        break;
                    default:
                        codigo = "indisponivel";
                }
                concluirEscuta(null, codigo);
            }

            @Override
            public void onResults(Bundle results) {
                ArrayList<String> textos = results.getStringArrayList(
                        SpeechRecognizer.RESULTS_RECOGNITION);
                if (textos == null || textos.isEmpty()) {
                    concluirEscuta(null, "nao_entendi");
                } else {
                    concluirEscuta(textos.get(0), null);
                }
            }
        });
        Intent intent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "pt-BR");
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "pt-BR");
        intent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3);
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false);
        recognizer.startListening(intent);
        // Trava de segurança: nunca deixar o Dart esperando para sempre.
        handler.postDelayed(() -> {
            if (escutaPendente != null) {
                pararDeOuvir();
                concluirEscuta(null, "nao_entendi");
            }
        }, 20000);
    }

    private void concluirEscuta(String texto, String codigoErro) {
        MethodChannel.Result result = escutaPendente;
        escutaPendente = null;
        if (recognizer != null) {
            try { recognizer.destroy(); } catch (Exception ignored) {}
            recognizer = null;
        }
        if (result == null) return;
        if (codigoErro != null) {
            result.error(codigoErro, codigoErro, null);
        } else {
            result.success(texto);
        }
    }

    private void pararDeOuvir() {
        if (recognizer != null) {
            try { recognizer.cancel(); } catch (Exception ignored) {}
        }
    }

    private void falar(String texto, MethodChannel.Result result) {
        if (texto == null || texto.trim().isEmpty() || ttsFalhou) {
            result.success(null);
            return;
        }
        concluirFala();
        falaPendente = result;
        if (tts == null) {
            falaAguardandoInit = texto;
            tts = new TextToSpeech(activity, status -> {
                if (status == TextToSpeech.SUCCESS) {
                    tts.setLanguage(new Locale("pt", "BR"));
                    tts.setOnUtteranceProgressListener(new UtteranceProgressListener() {
                        @Override public void onStart(String utteranceId) {}
                        @Override public void onDone(String utteranceId) {
                            handler.post(VozChannel.this::concluirFala);
                        }
                        @Override public void onError(String utteranceId) {
                            handler.post(VozChannel.this::concluirFala);
                        }
                    });
                    ttsPronto = true;
                    if (falaAguardandoInit != null) {
                        String aguardando = falaAguardandoInit;
                        falaAguardandoInit = null;
                        falarAgora(aguardando);
                    }
                } else {
                    ttsFalhou = true;
                    falaAguardandoInit = null;
                    concluirFala();
                }
            });
        } else if (ttsPronto) {
            falarAgora(texto);
        } else {
            falaAguardandoInit = texto;
        }
        // Trava de segurança idem à escuta.
        handler.postDelayed(this::concluirFala, 20000);
    }

    private void falarAgora(String texto) {
        int r = tts.speak(texto, TextToSpeech.QUEUE_FLUSH, null, "controle-voz");
        if (r == TextToSpeech.ERROR) concluirFala();
    }

    private void concluirFala() {
        MethodChannel.Result result = falaPendente;
        falaPendente = null;
        if (result != null) result.success(null);
    }

    public void dispose() {
        pararDeOuvir();
        if (recognizer != null) {
            try { recognizer.destroy(); } catch (Exception ignored) {}
            recognizer = null;
        }
        if (tts != null) {
            tts.stop();
            tts.shutdown();
            tts = null;
        }
    }
}
