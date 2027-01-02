import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.tasks.testing.TestDescriptor
import org.gradle.api.tasks.testing.TestOutputEvent
import org.gradle.api.tasks.testing.TestResult

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Aplica google-services somente quando android/app/google-services.json existe,
// mantendo builds locais/CI sem credenciais funcionais.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

fun releaseSigningValue(propKey: String, envKey: String): String? =
    keystoreProperties.getProperty(propKey)?.takeIf { it.isNotBlank() }
        ?: System.getenv(envKey)?.takeIf { it.isNotBlank() }

val releaseStoreFile = releaseSigningValue("storeFile", "CONTROLE_KEYSTORE_PATH")
val releaseStorePassword = releaseSigningValue("storePassword", "CONTROLE_KEYSTORE_PASSWORD")
val releaseKeyAlias = releaseSigningValue("keyAlias", "CONTROLE_KEY_ALIAS")
val releaseKeyPassword = releaseSigningValue("keyPassword", "CONTROLE_KEY_PASSWORD")
val hasReleaseSigning = releaseStoreFile != null &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

// Usa a API pública ApplicationExtension do AGP 9.
extensions.configure<com.android.build.api.dsl.ApplicationExtension>("android") {
    namespace = "br.com.marcusaben.controle"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Definir applicationId definitivo antes da submissao na Play Store.
        applicationId = "br.com.marcusaben.controle"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "distribuicao"
    productFlavors {
        // Distribuicao direta via APK (mantem auto-update e REQUEST_INSTALL_PACKAGES).
        create("direta") {
            dimension = "distribuicao"
            buildConfigField("boolean", "AUTO_UPDATE_ENABLED", "true")
        }
        // Distribuicao Google Play Store (remove REQUEST_INSTALL_PACKAGES no manifest).
        create("loja") {
            dimension = "distribuicao"
            buildConfigField("boolean", "AUTO_UPDATE_ENABLED", "false")
        }
    }

    buildFeatures {
        buildConfig = true
    }
        sourceSets { getByName("main") { java.srcDirs("src/main/java", "src/main/kotlin") } }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
        getByName("debug") {
            val manualKeystore = file("../../build/manual-release/debug.keystore")
            if (manualKeystore.exists()) {
                // Mesma chave dos APKs manuais v2/v3+, para instalar por cima.
                storeFile = manualKeystore
                storePassword = "android"
                keyAlias = "androiddebugkey"
                keyPassword = "android"
            }
        }
    }

    buildTypes {
        release {
            // Release nunca usa a chave debug. Sem credenciais de
            // distribuicao, o artefato nao pode ser gerado/assinado.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(project(":core:reader-domain"))
    // Stdlib Kotlin explicita: as classes do reader-domain
    // referenciam kotlin.jvm.internal.Intrinsics em runtime;
    // nao depender so da transitividade do modulo JVM.
    implementation("org.jetbrains.kotlin:kotlin-stdlib:2.2.21")
    // Teste nativo JVM das decisoes puras do leitor
    // (android/app/src/test) — nao entra no APK.
    testImplementation("junit:junit:4.13.2")
    implementation("androidx.car.app:app:1.4.0")
    // OCR local/offline usado por CorridaAccessibilityService.
    implementation("com.google.mlkit:text-recognition:16.0.1")
    implementation("com.google.firebase:firebase-auth:24.0.1")
    implementation("com.google.firebase:firebase-firestore:26.0.1")
    implementation("androidx.credentials:credentials:1.5.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.5.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")
}

// Diagnostico CI: falha de teste nativo vira annotation visivel.
tasks.withType<Test>().configureEach {
    testLogging { events("failed") }
    afterSuite(
        KotlinClosure2<TestDescriptor, TestResult, Unit>({ desc, result ->
            if (desc.parent == null && result.failedTestCount > 0) {
                println(
                    "::error::Native tests failed: " +
                        "${result.failedTestCount}/${result.testCount}"
                )
            }
        })
    )
    afterTest(
        KotlinClosure2<TestDescriptor, TestResult, Unit>({ desc, result ->
            if (result.failedTestCount > 0) {
                val ex = result.exceptions.firstOrNull()
                println(
                    "::error::FAILED ${desc.className}.${desc.name}: " +
                        (ex?.message ?: ex?.toString() ?: "sem excecao")
                            .replace("\n", " | ").take(500)
                )
            }
        })
    )
}

// Impede gerar artefatos Release sem uma chave de distribuicao valida.
// Builds Debug continuam funcionando sem credenciais locais.
tasks.configureEach {
    if (name.matches(Regex("^(assemble|bundle).+Release$"))) {
        doFirst {
            val store = releaseStoreFile?.let { file(it) }
            if (!hasReleaseSigning || store == null || !store.isFile) {
                throw GradleException(
                    "Assinatura Release ausente ou invalida. Configure " +
                    "android/key.properties ou CONTROLE_KEYSTORE_*."
                )
            }
        }
    }
}

// Gate v84: build verde nao prova APK com leitor dentro.
// Apos cada assemble Debug, abre o APK e exige no dex a
// Activity, o servico de acessibilidade, as 8 classes do
// modulo Kotlin :core:reader-domain e a stdlib Kotlin.
val diretorioApksGate = layout.buildDirectory.dir("outputs/apk")
val verificarDexReaderDomain = tasks.register("verificarDexReaderDomain") {
    doLast {
        val esperado = listOf(
            "Lbr/com/marcusaben/controle/MainActivity;",
            "Lbr/com/marcusaben/controle/CorridaAccessibilityService;",
            "Lbr/com/marcusaben/controle/reader/domain/ContadoresVersaoV3;",
            "Lbr/com/marcusaben/controle/reader/domain/DetectorDerivaLayoutV3;",
            "Lbr/com/marcusaben/controle/reader/domain/DetectorOferta;",
            "Lbr/com/marcusaben/controle/reader/domain/LeitorDecisoes;",
            "Lbr/com/marcusaben/controle/reader/domain/OlhosV3;",
            "Lbr/com/marcusaben/controle/reader/domain/PoliticaCofreFotosV3;",
            "Lbr/com/marcusaben/controle/reader/domain/PortaoColetaV3;",
            "Lbr/com/marcusaben/controle/reader/domain/RegrasV3;",
            "Lkotlin/jvm/internal/Intrinsics;",
        )
        val raizes = listOf(
            diretorioApksGate.get().asFile,
            file("build/outputs/apk"),
            rootProject.file("../build/app/outputs/apk"),
        )
        val apks = raizes.flatMap { raiz ->
            if (raiz.isDirectory) {
                raiz.walkTopDown()
                    .filter { it.isFile && it.name.endsWith("-debug.apk") }
                    .toList()
            } else {
                emptyList()
            }
        }.distinctBy { it.absolutePath }
        println("::notice::Gate dex raizes=" +
            raizes.joinToString(",") { it.absolutePath } +
            " apks=" + apks.joinToString(",") { it.absolutePath })
        if (apks.isEmpty()) {
            throw GradleException(
                "Gate dex: nenhum APK debug nas raizes " +
                    raizes.joinToString(",") { it.absolutePath }
            )
        }
        for (apk in apks) {
            val dex = StringBuilder()
            java.util.zip.ZipFile(apk).use { zip ->
                val entradas = zip.entries()
                while (entradas.hasMoreElements()) {
                    val entrada = entradas.nextElement()
                    if (entrada.name.startsWith("classes") &&
                        entrada.name.endsWith(".dex")
                    ) {
                        dex.append(
                            zip.getInputStream(entrada)
                                .readBytes().toString(Charsets.ISO_8859_1)
                        )
                    }
                }
            }
            val faltando = esperado.filter { !dex.contains(it) }
            println("::notice::Gate dex " + apk.name +
                " dexChars=" + dex.length +
                " faltando=" + faltando.joinToString(","))
            if (faltando.isNotEmpty()) {
                throw GradleException(
                    "Gate dex: ${apk.name} sem $faltando"
                )
            }
        }
    }
}
tasks.matching {
    it.name == "assembleDiretaDebug" || it.name == "assembleLojaDebug"
}.configureEach {
    finalizedBy(verificarDexReaderDomain)
}
