import java.util.Properties
import java.io.FileInputStream
import java.net.URI

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val uploadProperties = Properties()
val uploadPropertiesFile = rootProject.file("key.properties")
if (uploadPropertiesFile.exists()) {
    FileInputStream(uploadPropertiesFile).use { uploadProperties.load(it) }
}
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (releaseRequested && !uploadPropertiesFile.exists()) {
    throw GradleException("Configure android/key.properties com sua chave de upload antes de gerar uma versão release.")
}

val duelPage = providers.environmentVariable("STRIDER_DUEL_INVITE_PAGE").orNull
    ?.trim()?.takeIf { it.isNotEmpty() }?.let { URI(it) }
if (duelPage != null && (duelPage.scheme != "https" || duelPage.host == null ||
    duelPage.rawUserInfo != null || duelPage.port != -1 || !duelPage.path.startsWith("/") ||
    duelPage.rawQuery != null || duelPage.rawFragment != null)) {
    throw GradleException("STRIDER_DUEL_INVITE_PAGE deve ser uma página HTTPS sem parâmetros")
}

android {
    namespace = "com.example.strider"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Identidade do novo Strider, separada do aplicativo My Run.
        applicationId = "com.felipegouvea.strider"
        manifestPlaceholders["duelLinksEnabled"] = duelPage != null
        manifestPlaceholders["duelLinksHost"] = duelPage?.host ?: "duel-links.invalid"
        manifestPlaceholders["duelLinksPath"] = duelPage?.path ?: "/convite/"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (uploadPropertiesFile.exists()) {
                keyAlias = uploadProperties.getProperty("keyAlias")
                keyPassword = uploadProperties.getProperty("keyPassword")
                storeFile = file(uploadProperties.getProperty("storeFile"))
                storePassword = uploadProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
}
