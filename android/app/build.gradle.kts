plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.quba.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs core library desugaring
        // (its AAR metadata requires it).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.quba.app"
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
        // ONE stable debug key for every build: the keystore is committed
        // in this repo (android/app/debug.keystore, standard debug
        // credentials android/androiddebugkey). Without it, each CI runner
        // generates its own debug key and every update needs an uninstall
        // first (build-4 vs build-6 had different signatures).
        // DEBUG KEY ONLY — the Play Store release later needs a proper
        // release keystore, kept secret and never committed.
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            // Install-compatibility fix (2026-12-23, build-44): sign with
            // v1 + v2 + v3 schemes (same stable key/cert as build-42/43,
            // which were v2-only). Broader scheme coverage for OEM
            // package installers; update-over-install unchanged.
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            // Signing with the (stable, committed) debug key for now, so
            // `flutter run --release` works and test updates install
            // over each other. A real release key comes at Play time.
            signingConfig = signingConfigs.getByName("debug")
            // Security hardening (2026-12-22): R8 code shrinking +
            // obfuscation and resource shrinking in release builds.
            // Keep-rules live in proguard-rules.pro (notifications Gson
            // types, plugin entry points). Signing key UNCHANGED in
            // this round so updates install over build-40.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
