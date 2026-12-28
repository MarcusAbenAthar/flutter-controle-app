package br.com.marcusaben.controle;

import android.app.Activity;
import android.content.Context;

import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;

/**
 * Login com Google via Credential Manager (androidx.credentials +
 * googleid, AARs que já vêm com o Firebase Auth — sem plugin novo).
 *
 * Devolve para o Dart o ID token do Google; quem vincula/entrar na
 * conta é o Firebase Auth no lado Dart (conta.dart), preservando o
 * usuário anônimo atual quando ele existe.
 *
 * Pré-requisito no console do Firebase: ativar o provedor Google e
 * registrar o SHA-1 do app. Só então o google-services.json passa a
 * trazer o cliente OAuth web e o recurso default_web_client_id
 * existe no APK. Sem ele, respondemos o erro "sem_web_client_id"
 * para a tela explicar o passo que falta, sem travar nada.
 */
public class GoogleLoginChannel {
    private static final String CHANNEL =
            "br.com.marcusaben.controle/google_login";
    // Um executor por processo: criar um pool por tentativa de login
    // deixava threads vivas sem shutdown após cada Credential Manager.
    private static final ExecutorService EXECUTOR =
            Executors.newSingleThreadExecutor();
    private final Activity activity;

    public GoogleLoginChannel(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        new MethodChannel(messenger, CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("entrarComGoogle".equals(call.method)) {
                        entrarComGoogle(result);
                    } else {
                        result.notImplemented();
                    }
                });
    }

    private String webClientId() {
        Context ctx = activity.getApplicationContext();
        int id = ctx.getResources().getIdentifier(
                "default_web_client_id", "string", ctx.getPackageName());
        if (id == 0) return null;
        String valor = ctx.getString(id);
        return valor == null || valor.trim().isEmpty() ? null : valor.trim();
    }

    private void entrarComGoogle(MethodChannel.Result result) {
        String clientId = webClientId();
        if (clientId == null) {
            result.error("sem_web_client_id",
                    "Login com Google ainda não foi ativado no console "
                            + "do Firebase (Authentication > Método de "
                            + "login > Google) ou falta registrar o "
                            + "SHA-1 do app e baixar o "
                            + "google-services.json novo.",
                    null);
            return;
        }
        GetSignInWithGoogleOption opcao =
                new GetSignInWithGoogleOption.Builder(clientId).build();
        GetCredentialRequest pedido = new GetCredentialRequest.Builder()
                .addCredentialOption(opcao)
                .build();
        CredentialManager manager = CredentialManager.create(activity);
        manager.getCredentialAsync(
                activity,
                pedido,
                null,
                EXECUTOR,
                new CredentialManagerCallback<GetCredentialResponse,
                        GetCredentialException>() {
                    @Override
                    public void onResult(GetCredentialResponse resposta) {
                        activity.runOnUiThread(() -> {
                            try {
                                Credential credencial =
                                        resposta.getCredential();
                                if (credencial instanceof CustomCredential
                                        && (GoogleIdTokenCredential
                                                .TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                                                .equals(credencial.getType())
                                        || GoogleIdTokenCredential
                                                .TYPE_GOOGLE_ID_TOKEN_SIWG_CREDENTIAL
                                                .equals(credencial.getType()))) {
                                    GoogleIdTokenCredential google =
                                            GoogleIdTokenCredential.createFrom(
                                                    credencial.getData());
                                    Map<String, Object> dados =
                                            new HashMap<>();
                                    dados.put("idToken", google.getIdToken());
                                    dados.put("email", google.getId());
                                    dados.put("nome",
                                            google.getDisplayName());
                                    result.success(dados);
                                } else {
                                    result.error("erro_google",
                                            "O Google não devolveu uma "
                                                    + "credencial válida.",
                                            null);
                                }
                            } catch (Exception e) {
                                result.error("erro_google",
                                        "Não consegui ler a conta Google "
                                                + "escolhida.",
                                        null);
                            }
                        });
                    }

                    @Override
                    public void onError(GetCredentialException e) {
                        activity.runOnUiThread(() -> {
                            if (e instanceof GetCredentialCancellationException) {
                                result.error("cancelado",
                                        "Login com Google cancelado.", null);
                            } else if (e instanceof NoCredentialException) {
                                result.error("sem_credencial",
                                        "Nenhuma conta Google encontrada "
                                                + "neste aparelho. Adicione "
                                                + "uma conta Google nas "
                                                + "configurações do Android "
                                                + "e tente de novo.",
                                        null);
                            } else {
                                result.error("erro_google",
                                        "Não consegui entrar com o Google "
                                                + "agora. Confira a internet "
                                                + "e se o provedor Google "
                                                + "está ativado no console "
                                                + "do Firebase.",
                                        null);
                            }
                        });
                    }
                });
    }
}
