# Scripts legados de build manual

Estes scripts (`manual_build*.sh` e `prepare_firebase.py`) foram preservados aqui apenas como histórico das versões v1–v73, geradas manualmente fora do pipeline Gradle.

## Build padrão recomendado (Gradle)

1. Coloque `google-services.json` em `android/app/google-services.json` (o plugin `com.google.gms.google-services` é aplicado automaticamente quando o arquivo existe).
2. Para assinar `release`, crie `android/key.properties` a partir de `android/key.properties.example` (ou defina `CONTROLE_KEYSTORE_PATH`, `CONTROLE_KEYSTORE_PASSWORD`, `CONTROLE_KEY_ALIAS` e `CONTROLE_KEY_PASSWORD`).
3. Gere o flavor desejado:
   - **Distribuição direta (APK com auto-update):** `flutter build apk --flavor direta --release`
   - **Google Play Store (sem `REQUEST_INSTALL_PACKAGES`):** `flutter build appbundle --flavor loja --release`
