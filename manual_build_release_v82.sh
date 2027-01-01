# v82 (28/12/2026): notificacao bloqueada sem silencio (pode-postar real + botao Permitir notificacao), maiorValor alinhado ao parser (OCR nao bloqueado por ganhos do dia), portoes pre-OCR logados, teto stream updater, senha limpa. Revisao Imediato auditoria v81. Mesmos AARs da v81.
# v80 (28/12/2026): onboarding simplificado (tipo de custo do carro, exemplo rotulado, sem tema). Mesmos AARs da v79. Publicacao Supabase/Firestore pelo agente principal.
# v73 (27/12/2026): auditoria completa do leitor integrada (branch audit/leitor-ofertas-v72 + correcoes de CI). Sucede a v72 segurada, nunca publicada. Mesmos AARs da v72. Publicacao Supabase/Firestore pelo agente principal.
# v70 (Marcus 20:10-20:12): separacao do leitor (retrato fechado da oferta, detector barato isolado, duas filas oferta/ciclo), marca d'agua de versao em diagnostico/feedback/depurador/imagem, changelog uma unica vez apos atualizar + Conta > O que mudou. Mesmos AARs da v69.
# v68: feedback real 16:39 campanha 99 — valor do card no aceite provado 1/1, campanha Ganho Garantido nao e encerrada, mascara endereco s/n, cronometro fecha previsto+5min conferir.
# v66: total do dia no cabecalho Uber nao e card (discriminador obrigatorio, aceite/andamento sem valor), ultima viagem atras do total, espera fecha com candidato OCR, reparo gemeo.
# v65: total do dia nao vira valor (secao+divergencia em faixas), km plausivel, contador fonte unica, OCR overlay/recorte exato, casamento retroativo.
# v65: atualizacao um estado por vez — erro residual some quando pronta/baixando, pronta invalida limpa prefs/arquivo, sem-pronta sem falar internet. Mesmos AARs da v62.
# v61: linha monetaria composta isenta do filtro anti-endereco (no real 37,08/16,6km), Encontro com [nome] embarque, encerrada-forte fila FIFO + drenagem em laco + log de desfecho, lista 99 nova aparicao apos silencio curto/bounds, andamento forte amostrado no depurador.
# v58+: graficos em Relatorios (liquido, R$/km, bruto x gasto empilhado) e compartilhar resumo como imagem PNG via ArquivosChannel.
# v61: barra inferior como limite fisico (LimiteInferior na Conta; abas ja limitadas pelo bottomNavigationBar). Mesmos AARs da v57.
# v61: Conta em secoes expansiveis com resumo de estado no cabecalho; monitoramento no cabecalho da Leitura; diagnostico/depurador/corridas recolhidos. Mesmos AARs da v56.
# persistente ate salvar os proprios valores. Mesmos AARs da v52.
# principal), contadores de saude, rascunho preso expira. Mesmos AARs da v38.
# Firebase + merge completo de manifestos, no build manual auditado da v8.
# Base: manual_build_release_v6.sh + AARs do Firebase/Play Services
# (~/workspace/tools/aars-firebase, resolvidos via POMs, BoM 35.1.0),
# fontes Kotlin/Java dos plugins FlutterFire, merge de manifestos e
# recursos do google-services.json (prepare_firebase.py).
set -e
export JAVA_HOME=$HOME/workspace/tools/jdk17
export PATH=$JAVA_HOME/bin:$PATH
SDK=$HOME/workspace/tools/android-sdk
BT=$SDK/build-tools/35.0.0
FL=$HOME/workspace/tools/flutter
PROJ=$HOME/workspace/controle-app-flutter
AARS=$HOME/workspace/tools/aars
AARS_FB=$HOME/workspace/tools/aars-firebase
AARS_MLKIT=$HOME/workspace/tools/aars-mlkit
MLKIT_AARS="text-recognition-16.0.1.aar text-recognition-bundled-common-17.0.0.aar common-18.11.0.aar vision-common-17.3.0.aar vision-interfaces-16.3.0.aar play-services-mlkit-text-recognition-19.0.1.aar play-services-mlkit-text-recognition-common-19.1.0.aar transport-api-2.2.1.aar transport-backend-cct-2.3.3.aar transport-runtime-2.2.5.aar firebase-encoders-json-17.1.0.aar image-1.0.0-beta1.aar exifinterface-1.0.0.aar"
MLKIT_JARS="firebase-encoders-16.1.0.jar"
WORK=$PROJ/build/manual-release/work
PUB=$HOME/.pub-cache/hosted/pub.dev

# --- Dart: assets + AOT ---
cd $PROJ
$FL/bin/flutter build bundle --release
$FL/bin/cache/dart-sdk/bin/dartaotruntime $FL/bin/cache/artifacts/engine/linux-x64/frontend_server_aot.dart.snapshot \
  --sdk-root $FL/bin/cache/artifacts/engine/common/flutter_patched_sdk_product/ \
  --target=flutter --aot --tfa -Ddart.vm.product=true \
  --packages $PROJ/.dart_tool/package_config.json \
  --output-dill $PROJ/build/manual-release/app.dill $PROJ/lib/main.dart
$FL/bin/cache/artifacts/engine/android-arm64-release/linux-x64/gen_snapshot \
  --deterministic --snapshot_kind=app-aot-elf \
  --elf=$PROJ/build/manual-release/libapp.so --strip $PROJ/build/manual-release/app.dill
echo AOT_OK

rm -rf $WORK && mkdir -p $WORK/classes $WORK/res-compiled $WORK/jars $WORK/dex
# --- extrair AARs (v6 + firebase) ---
# Duplicados substituídos pelas versões novas do Firebase ficam fora:
EXCLUDE_OLD="kotlin-stdlib-1.9.24.jar guava-31.1-android.jar failureaccess-1.0.1.jar j2objc-annotations-2.8.jar error_prone_annotations-2.11.0.jar annotations-13.0.jar kotlinx-coroutines-core-jvm-1.7.3.jar listenablefuture-9999.0-empty-to-avoid-conflict-with-guava.jar jsr305-3.0.2.jar"
# Jars KMP só-metadados / stdlib antigo embutido:
EXCLUDE_FB="okio-3.4.0.jar datastore-preferences-1.1.7.jar kotlin-stdlib-common-1.8.0.jar kotlin-stdlib-jdk7-1.8.20.jar kotlin-stdlib-jdk8-1.8.20.jar"
MLKIT_PATHS=""; for a in $MLKIT_AARS; do MLKIT_PATHS="$MLKIT_PATHS $AARS_MLKIT/$a"; done
for a in $AARS/*.aar $AARS_FB/*.aar $MLKIT_PATHS; do
  n=$(basename $a .aar)
  mkdir -p $WORK/aar/$n && cd $WORK/aar/$n && unzip -q -o $a
  [ -f classes.jar ] && cp classes.jar $WORK/jars/aar-$n.jar
  # libs aninhadas dentro do AAR
  for lj in libs/*.jar; do [ -f "$lj" ] && cp "$lj" $WORK/jars/aar-$n-$(basename $lj); done
done
for j in $AARS/*.jar; do
  b=$(basename $j); case " $EXCLUDE_OLD " in *" $b "*) continue;; esac
  cp $j $WORK/jars/old-$b
done
for j in $MLKIT_JARS; do cp $AARS_MLKIT/$j $WORK/jars/mlkit-$j; done
for j in $AARS_FB/*.jar; do
  b=$(basename $j); case " $EXCLUDE_FB " in *" $b "*) continue;; esac
  cp $j $WORK/jars/fb-$b
done
# duplicados conhecidos do conjunto v6
# duplicados com o conjunto v6 (classes já presentes)
rm -f $WORK/jars/fb-kotlinx-coroutines-android-1.7.3.jar $WORK/jars/aar-core-common-2.0.3.jar
rm -f $WORK/jars/old-lifecycle-runtime-2.8.7.jar $WORK/jars/old-lifecycle-viewmodel-2.8.7.jar $WORK/jars/old-lifecycle-common-2.8.7.jar $WORK/jars/old-collection-1.4.5.jar $WORK/jars/old-annotation-1.9.1.jar
ls $WORK/jars | wc -l

# --- manifesto mesclado + recursos google-services ---
python3 $PROJ/scripts/legacy_build/prepare_firebase.py $WORK

# --- recursos: app + google-services + cada AAR ---
RESZIPS=""; i=0
for d in $PROJ/android/app/src/main/res $WORK/googleservices-res $WORK/aar/*/res; do
  [ -d "$d" ] || continue
  i=$((i+1))
  $BT/aapt2 compile --dir "$d" -o $WORK/res-compiled/res$i.zip 2>/dev/null && RESZIPS="$RESZIPS -R $WORK/res-compiled/res$i.zip" || echo "res ignorado: $d"
done
EXTRA_PKGS=""
for m in $WORK/aar/*/AndroidManifest.xml; do
  p=$(grep -o 'package="[^"]*"' "$m" | head -1 | sed 's/package="//;s/"//')
  [ -n "$p" ] && EXTRA_PKGS="$EXTRA_PKGS:$p"
done
EXTRA_PKGS=$(echo "$EXTRA_PKGS" | sed 's/^://')
echo "extra-packages: $EXTRA_PKGS"
mkdir -p $WORK/gen
$BT/aapt2 link -o $WORK/base.apk \
  -I $SDK/platforms/android-35/android.jar \
  --manifest $WORK/AndroidManifest.xml \
  --java $WORK/gen \
  --extra-packages "$EXTRA_PKGS" \
  $RESZIPS \
  --auto-add-overlay \
  --min-sdk-version 24 --target-sdk-version 35 --version-code 82 --version-name 1.76.0
echo "R.java gerados: $(find $WORK/gen -name R.java | wc -l)"

# --- compilar plugins (Kotlin+Java) e app (Java) ---
CP=$(ls $WORK/jars/*.jar | tr '\n' ':')$FL/bin/cache/artifacts/engine/android-arm64-release/flutter.jar:$SDK/platforms/android-35/android.jar
PLUGIN_DIRS="$PUB/firebase_core-5.1.0/android/src/main $PUB/cloud_firestore-7.1.0/android/src/main $PUB/firebase_auth-7.0.1/android/src/main"
find $PLUGIN_DIRS -name "*.kt" > $WORK/kotlin-sources.txt
find $PLUGIN_DIRS -name "*.java" > $WORK/plugin-java.txt
# BuildConfig que o Gradle geraria para cada plugin FlutterFire
mkdir -p $WORK/gen-buildconfig
gen_bc() { # pacote nome versao
  d=$WORK/gen-buildconfig/$(echo $1 | tr . /); mkdir -p $d
  cat > $d/BuildConfig.java <<EOF2
package $1;
public final class BuildConfig {
  public static final boolean DEBUG = false;
  public static final String LIBRARY_NAME = "$2";
  public static final String LIBRARY_VERSION = "$3";
}
EOF2
}
gen_bc io.flutter.plugins.firebase.core flutter-fire-core 5.1.0
gen_bc io.flutter.plugins.firebase.firestore flutter-fire-fst 7.1.0
gen_bc io.flutter.plugins.firebase.auth flutter-fire-auth 7.0.1
mkdir -p $WORK/gen-buildconfig/br/com/marcusaben/controle
cat > $WORK/gen-buildconfig/br/com/marcusaben/controle/BuildConfig.java <<EOF3
package br.com.marcusaben.controle;
public final class BuildConfig {
  public static final boolean DEBUG = false;
  public static final boolean AUTO_UPDATE_ENABLED = true;
}
EOF3
find $WORK/gen-buildconfig -name "*.java" >> $WORK/plugin-java.txt
echo "kotlin: $(wc -l < $WORK/kotlin-sources.txt) java-plugin: $(wc -l < $WORK/plugin-java.txt)"
$HOME/workspace/tools/kotlinc/bin/kotlinc -jvm-target 17 -Xskip-metadata-version-check -cp "$CP" -d $WORK/classes \
  @$WORK/kotlin-sources.txt @$WORK/plugin-java.txt
echo KOTLINC_OK
find $PROJ/android/app/src/main/kotlin $PROJ/android/app/src/main/java -name "*.java" > $WORK/sources.txt
cat $WORK/plugin-java.txt >> $WORK/sources.txt
find $WORK/gen -name "*.java" >> $WORK/sources.txt
$JAVA_HOME/bin/javac -encoding UTF-8 -source 17 -target 17 -cp "$CP:$WORK/classes" -d $WORK/classes @$WORK/sources.txt
echo JAVAC_OK

# --- dex ---
$BT/d8 --release --min-api 24 --lib $SDK/platforms/android-35/android.jar \
  --output $WORK/dex \
  $(find $WORK/classes -name "*.class") $WORK/jars/*.jar $FL/bin/cache/artifacts/engine/android-arm64-release/flutter.jar
ls -lh $WORK/dex

# --- montar apk ---
cd $WORK && unzip -q -o base.apk -d apk-contents
cp $WORK/dex/classes*.dex apk-contents/
mkdir -p apk-contents/assets/flutter_assets && cp -r $PROJ/build/flutter_assets/* apk-contents/assets/flutter_assets/
# v61: mesmos AARs/assets da v55.
cp -r $WORK/aar/text-recognition-16.0.1/assets/* apk-contents/assets/
echo "assets mlkit: $(find apk-contents/assets/mlkit-google-ocr-models -type f | wc -l) arquivos"
mkdir -p apk-contents/lib/arm64-v8a
cp $PROJ/build/manual-release/libflutter.so apk-contents/lib/arm64-v8a/
cp $PROJ/build/manual-release/libapp.so apk-contents/lib/arm64-v8a/
for so in $WORK/aar/*/jni/arm64-v8a/*.so; do [ -f "$so" ] && cp "$so" apk-contents/lib/arm64-v8a/ && echo "so extra: $(basename $so)"; done
cd apk-contents && zip -qr ../unsigned.apk . -x "*.RSA" "*.SF" "*.MF" "resources.arsc" "lib/*" && zip -q -0 ../unsigned.apk resources.arsc lib/arm64-v8a/*.so
$BT/zipalign -f -P 16 4 $WORK/unsigned.apk $WORK/aligned.apk
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks $PROJ/build/manual-release/debug.keystore --ks-pass pass:android --key-pass pass:android --out $PROJ/controle-release-v82.apk $WORK/aligned.apk
$BT/apksigner verify --min-sdk-version 21 $PROJ/controle-release-v82.apk && echo ASSINATURA_OK
$BT/zipalign -c -P 16 4 $PROJ/controle-release-v82.apk && echo ZIPALIGN_OK
$BT/aapt2 dump badging $PROJ/controle-release-v82.apk | head -3
ls -lh $PROJ/controle-release-v82.apk
