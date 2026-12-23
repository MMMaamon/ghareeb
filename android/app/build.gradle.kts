import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.ghareeb.community"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.ghareeb.community"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val keyPath = System.getenv("GHAREEB_SIGNING_STORE")
    if (!keyPath.isNullOrBlank()) {
        signingConfigs.create("release") {
            storeFile = file(keyPath)
            storePassword = System.getenv("GHAREEB_STORE_PASSWORD")
            keyAlias = System.getenv("GHAREEB_KEY_ALIAS")
            keyPassword = System.getenv("GHAREEB_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            // Never distribute a release signed with a development key.
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

