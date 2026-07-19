plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStoreFile = providers.environmentVariable("HEPET_ANDROID_KEYSTORE_PATH").orNull
val releaseStorePassword = providers.environmentVariable("HEPET_ANDROID_KEYSTORE_PASSWORD").orNull
val releaseKeyAlias = providers.environmentVariable("HEPET_ANDROID_KEY_ALIAS").orNull
val releaseKeyPassword = providers.environmentVariable("HEPET_ANDROID_KEY_PASSWORD").orNull
val hepetApplicationId = "com.hepet.hepet"
val releaseSigningValues = listOf(
    releaseStoreFile,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
)
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (releaseRequested && releaseSigningValues.any { it.isNullOrBlank() }) {
    throw GradleException(
        "Release signing requires HEPET_ANDROID_KEYSTORE_PATH, " +
            "HEPET_ANDROID_KEYSTORE_PASSWORD, HEPET_ANDROID_KEY_ALIAS and " +
            "HEPET_ANDROID_KEY_PASSWORD.",
    )
}

android {
    namespace = "com.hepet.hepet"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = hepetApplicationId
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        manifestPlaceholders["JPUSH_PKGNAME"] = hepetApplicationId
        manifestPlaceholders["JPUSH_APPKEY"] = System.getenv("HEPET_JPUSH_APP_KEY") ?: ""
        manifestPlaceholders["JPUSH_CHANNEL"] = "official"
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseSigningValues.all { !it.isNullOrBlank() }) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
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
