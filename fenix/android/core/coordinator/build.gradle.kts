import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("org.jetbrains.kotlin.jvm")
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    api(project(":core:reader-domain"))
    api(project(":core:capture-state"))
    api(project(":core:telemetry"))
    api(project(":core:diagnostics-store"))
    api(project(":core:photo-vault"))
    api(project(":core:queue"))
    api(project(":feature:accessibility-control"))
    api(project(":feature:window-reader"))
    testImplementation("junit:junit:4.13.2")
}
