import java.util.Base64
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing config, loaded from android/key.properties (git-ignored).
// See android/key.properties.example for how to create your upload keystore.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists()
if (hasReleaseSigning) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// F-UAT-5 (founder, 2026-12-22): a separate UAT install identity, used ONLY when the build is started with
// `-P fitflexUat=true` (flutter build apk --debug --android-project-arg=fitflexUat=true; the UAT workflow does this).
// Without the property nothing below changes: package com.fitflexafrica.mobile, label "FitFlex Af", the normal icons
// and signing, exactly as before. A UAT build is debug-only and can never be a release.
val fitflexUat = (project.findProperty("fitflexUat") as String?) == "true"
if (fitflexUat) {
    gradle.taskGraph.whenReady {
        // The app's own outputs only: a release or profile APK, or any store bundle (AAB). Library tasks are ignored.
        val forbidden = Regex("^(assemble|package)(Release|Profile)$|^bundle(Debug|Release|Profile)$|^sign(Release|Profile)Bundle$")
        if (allTasks.any { it.project.path == ":app" && forbidden.matches(it.name) }) {
            throw GradleException("fitflexUat=true is for debug APKs only; it must never be used for a release, profile or store bundle.")
        }
    }
}

// Health Connect (docs/device-integration.md): one switch for the whole app, the HEALTH_CONNECT dart-define. Flutter
// hands the dart-defines to Gradle, so the library, the health permissions and the native code are packaged only into a
// build that has it on. Without it none of src/healthConnect is used and the app is exactly as before.
val healthConnect = ((project.findProperty("dart-defines") as String?) ?: "")
    .split(",")
    .filter { it.isNotEmpty() }
    .any { String(Base64.getDecoder().decode(it)) == "HEALTH_CONNECT=true" }
if (healthConnect) {
    androidComponents {
        onVariants { it.sources.manifests.addStaticManifestFile("src/healthConnect/AndroidManifest.xml") }
    }
}

android {
    namespace = "com.fitflexafrica.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = if (fitflexUat) "com.fitflexafrica.mobile.uat" else "com.fitflexafrica.mobile"
        manifestPlaceholders["appLabel"] = if (fitflexUat) "FitFlex UAT" else "FitFlex Af"
        manifestPlaceholders["appIcon"] = if (fitflexUat) "@mipmap/ic_launcher_uat" else "@mipmap/ic_launcher"
        manifestPlaceholders["appRoundIcon"] = if (fitflexUat) "@mipmap/ic_launcher_round_uat" else "@mipmap/ic_launcher_round"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Patrol native UI automation test runner.
        testInstrumentationRunner = "pl.leancode.patrol.PatrolJUnitRunner"
        testInstrumentationRunnerArguments["clearPackageData"] = "true"
    }

    // The UAT icons and network policy live apart from the app's own resources and are packaged only into a UAT
    // build; the UAT manifest overlay replaces the debug one (same INTERNET permission, plus HTTPS-only and trust in
    // the private UAT test certificate authority). Without fitflexUat none of src/uat is used.
    sourceSets {
        getByName("main") {
            if (fitflexUat) res.srcDir("src/uat/res")
            java.srcDir(if (healthConnect) "src/healthConnect/kotlin" else "src/healthConnectOff/kotlin")
            if (healthConnect) res.srcDir("src/healthConnect/res")
        }
        getByName("debug") {
            if (fitflexUat) manifest.srcFile("src/uat/AndroidManifest.xml")
        }
    }

    testOptions {
        execution = "ANDROIDX_TEST_ORCHESTRATOR"
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Uses the upload keystore from android/key.properties when present
            // (required for Play Store production releases). Falls back to the
            // debug keys so `flutter run --release` keeps working without one.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Google's Play Install Referrer library, used by InstallReferrerReader
    // (campaign attribution). Android only: nothing is added to the iOS app.
    implementation("com.android.installreferrer:installreferrer:2.2")
    // Google's Play In-App Updates library, used by PlayUpdates (the update
    // notice in builds from Google Play). Android only.
    implementation("com.google.android.play:app-update:2.1.0")
    // Google's Health Connect library (HEALTH_CONNECT builds only).
    if (healthConnect) {
        implementation("androidx.health.connect:connect-client:1.1.0")
        implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    }
    // Test tooling only: keep it out of the release bundle so the shipped
    // manifest carries no test services or extra permissions.
    debugImplementation(project(":integration_test"))
    debugImplementation(project(":patrol"))
    androidTestUtil("androidx.test:orchestrator:1.5.1")
    // JVM unit tests (src/test): never in the app.
    testImplementation("junit:junit:4.13.2")
}
