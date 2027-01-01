#!/bin/bash
set -e
export JAVA_HOME=$HOME/workspace/tools/jdk17
export PATH=$JAVA_HOME/bin:$PATH
SDK=$HOME/workspace/tools/android-sdk
BT=$SDK/build-tools/35.0.0
FL=$HOME/workspace/tools/flutter
PROJ=$HOME/workspace/controle-app-flutter
AARS=$HOME/workspace/tools/aars
WORK=$PROJ/build/manual-release/work
rm -rf $WORK && mkdir -p $WORK/classes $WORK/res-compiled $WORK/apk/assets/flutter_assets $WORK/apk/lib/arm64-v8a $WORK/jars
# extrair classes.jar dos AARs e recursos
for a in $AARS/*.aar; do
  n=$(basename $a .aar)
  mkdir -p $WORK/aar/$n && cd $WORK/aar/$n && unzip -q -o $a
  [ -f classes.jar ] && cp classes.jar $WORK/jars/$n.jar
  [ -d res ] && cp -r res/* $WORK/apk-res-tmp/ 2>/dev/null || true
done
cp $AARS/*.jar $WORK/jars/ 2>/dev/null || true
rm -f $WORK/jars/lifecycle-runtime-2.8.7.jar $WORK/jars/lifecycle-viewmodel-2.8.7.jar $WORK/jars/lifecycle-common-2.8.7.jar $WORK/jars/collection-1.4.5.jar $WORK/jars/annotation-1.9.1.jar
# compilar recursos de cada AAR + app separadamente
RESZIPS=""
i=0
for d in $PROJ/android/app/src/main/res $WORK/aar/*/res; do
  [ -d "$d" ] || continue
  i=$((i+1))
  $BT/aapt2 compile --dir "$d" -o $WORK/res-compiled/res$i.zip 2>/dev/null && RESZIPS="$RESZIPS -R $WORK/res-compiled/res$i.zip"
done
# link
sed -e 's|android:icon="@mipmap/ic_launcher">|android:icon="@mipmap/ic_launcher" android:extractNativeLibs="false">|' -e 's|<manifest xmlns:android="http://schemas.android.com/apk/res/android">|<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="br.com.marcusaben.controle">|' \
    -e 's|android:name="${applicationName}"|android:name="android.app.Application"|' \
    $PROJ/android/app/src/main/AndroidManifest.xml > $WORK/AndroidManifest.xml
# pacotes das bibliotecas (AARs) para gerar R.java de cada uma com IDs finais
EXTRA_PKGS=""
for m in $WORK/aar/*/AndroidManifest.xml; do
  p=$(grep -o 'package="[^"]*"' "$m" | head -1 | sed 's/package="//;s/"//')
  [ -n "$p" ] && EXTRA_PKGS="$EXTRA_PKGS:$p"
done
EXTRA_PKGS=$(echo "$EXTRA_PKGS" | sed 's/^://')
echo "extra-packages: $EXTRA_PKGS"
$BT/aapt2 link -o $WORK/base.apk \
  -I $SDK/platforms/android-35/android.jar \
  --manifest $WORK/AndroidManifest.xml \
  --java $WORK/gen \
  --extra-packages "$EXTRA_PKGS" \
  $RESZIPS \
  --auto-add-overlay \
  --min-sdk-version 24 --target-sdk-version 35 --version-code 5 --version-name 1.0.4
echo "R.java gerados:"; find $WORK/gen -name "R.java" | sort
# compilar java (app + R)
CP=$(ls $WORK/jars/*.jar | tr '\n' ':')$FL/bin/cache/artifacts/engine/android-arm64-release/flutter.jar:$SDK/platforms/android-35/android.jar
mkdir -p $WORK/gen
find $PROJ/android/app/src/main/kotlin -name "*.java" > $WORK/sources.txt
find $WORK/gen -name "*.java" >> $WORK/sources.txt
$JAVA_HOME/bin/javac -encoding UTF-8 -source 17 -target 17 -cp "$CP" -d $WORK/classes @$WORK/sources.txt
# dex
mkdir -p $WORK/dex
$BT/d8 --release --min-api 24 --lib $SDK/platforms/android-35/android.jar \
  --output $WORK/dex \
  $(find $WORK/classes -name "*.class") $WORK/jars/*.jar $FL/bin/cache/artifacts/engine/android-arm64-release/flutter.jar
ls $WORK/dex
# montar apk
cd $WORK && unzip -q -o base.apk -d apk-contents
cp $WORK/dex/classes*.dex apk-contents/
mkdir -p apk-contents/assets/flutter_assets && cp -r $PROJ/build/flutter_assets/* apk-contents/assets/flutter_assets/
mkdir -p apk-contents/lib/arm64-v8a && cp $PROJ/build/manual-release/libflutter.so apk-contents/lib/arm64-v8a/ && cp $PROJ/build/manual-release/libapp.so apk-contents/lib/arm64-v8a/
ls apk-contents/lib/arm64-v8a/
cd apk-contents && zip -qr ../unsigned.apk . -x "*.RSA" "*.SF" "*.MF" "resources.arsc" "lib/*" && zip -q -0 ../unsigned.apk resources.arsc lib/arm64-v8a/libflutter.so lib/arm64-v8a/libapp.so
$BT/zipalign -f -P 16 4 $WORK/unsigned.apk $WORK/aligned.apk
# keystore debug
if [ ! -f $PROJ/build/manual-release/debug.keystore ]; then
$JAVA_HOME/bin/keytool -genkeypair -v -keystore $PROJ/build/manual-release/debug.keystore -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks $PROJ/build/manual-release/debug.keystore --ks-pass pass:android --key-pass pass:android --out $PROJ/controle-release-v5.apk $WORK/aligned.apk
$BT/apksigner verify $PROJ/controle-release-v5.apk && echo ASSINATURA_OK
ls -lh $PROJ/controle-release-v5.apk
