pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.jvm") version "2.2.21" apply false
    id("com.google.gms.google-services") version "4.4.2" apply false
}

include(":app")
include(":core:reader-domain")
include(":core:capture-state")
include(":core:telemetry")
include(":core:diagnostics-store")
include(":core:photo-vault")
include(":core:queue")
include(":feature:accessibility-control")
include(":feature:window-reader")
include(":core:coordinator")
