import groovy.json.JsonSlurper
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis: android/key.properties dan android/botjah-rilis.jks (tidak masuk git, wajib dicadangkan).
val keyFile = rootProject.file("key.properties")
val keyProps = Properties().apply { if (keyFile.exists()) keyFile.inputStream().use { load(it) } }

// Firebase: android/app/google-services.json (tidak masuk git). Tanpa berkas itu aplikasi jalan tanpa login dan notifikasi dorong.
@Suppress("UNCHECKED_CAST")
val firebase: Map<String, String> = file("google-services.json").let { f ->
    val kosong = listOf("google_app_id", "gcm_defaultSenderId", "google_api_key", "project_id", "default_web_client_id").associateWith { "" }
    if (!f.exists()) return@let kosong
    val j = JsonSlurper().parse(f) as Map<String, Any>
    val proyek = j["project_info"] as Map<String, Any>
    val c = (j["client"] as List<Map<String, Any>>).first { ((it["client_info"] as Map<String, Any>)["android_client_info"] as Map<String, Any>)["package_name"] == "com.botjah.botjah_app" }
    mapOf(
        "google_app_id" to (c["client_info"] as Map<String, Any>)["mobilesdk_app_id"].toString(),
        "gcm_defaultSenderId" to proyek["project_number"].toString(),
        "google_api_key" to (c["api_key"] as List<Map<String, Any>>).first()["current_key"].toString(),
        "project_id" to proyek["project_id"].toString(),
        "default_web_client_id" to ((c["oauth_client"] as List<Map<String, Any>>).firstOrNull { it["client_type"].toString() == "3" }?.get("client_id") ?: "").toString(),
    )
}

android {
    namespace = "com.botjah.botjah_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures { resValues = true }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.botjah.botjah_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        firebase.forEach { (k, v) -> resValue("string", k, v) }
    }

    // Pustaka dimampatkan: unduhan jauh lebih kecil, walau memuat HP 32-bit dan 64-bit sekaligus
    packaging { jniLibs { useLegacyPackaging = true; excludes += "lib/x86*/**" } }

    signingConfigs {
        if (keyFile.exists()) create("rilis") {
            storeFile = rootProject.file(keyProps.getProperty("storeFile"))
            storePassword = keyProps.getProperty("storePassword")
            keyAlias = keyProps.getProperty("keyAlias")
            keyPassword = keyProps.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            // Tanpa kunci rilis (misalnya hasil clone) dipakai kunci debug
            signingConfig = signingConfigs.getByName(if (keyFile.exists()) "rilis" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.firebase:firebase-messaging:26.0.3")
}

flutter {
    source = "../.."
}
