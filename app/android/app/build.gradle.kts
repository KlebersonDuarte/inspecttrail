plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKey: String? = System.getenv("RELEASE_KEY_FILE")

android {
    namespace = "dev.klebersonduarte.inspecttrail"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.klebersonduarte.inspecttrail"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseKey != null) create("release") {
            storeFile = file(releaseKey)
            storePassword = System.getenv("RELEASE_KEY_PASSWORD")
            keyAlias = "inspecttrail"
            keyPassword = System.getenv("RELEASE_KEY_PASSWORD")
        }
    }

    // Another key cannot update an installed application, and removing it deletes the drafts.
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
    implementation("androidx.work:work-runtime:2.11.2")
}

// Without this file the application has no notifications.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
