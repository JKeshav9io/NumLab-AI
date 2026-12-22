import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val uploadProperties = Properties()
val uploadConfig = rootProject.file("key.properties")
if (uploadConfig.isFile) uploadConfig.inputStream().use(uploadProperties::load)
val signingFields = mapOf(
    "storeFile" to "NUMLAB_ANDROID_STORE_FILE",
    "storePassword" to "NUMLAB_ANDROID_STORE_PASSWORD",
    "keyAlias" to "NUMLAB_ANDROID_KEY_ALIAS",
    "keyPassword" to "NUMLAB_ANDROID_KEY_PASSWORD",
).mapValues { (key, variable) -> providers.environmentVariable(variable).orNull ?: uploadProperties.getProperty(key) }

val uploadKeystore = signingFields["storeFile"]?.let { rootProject.file(it) }
val verifyReleaseSigning = tasks.register("verifyNumLabReleaseSigning") {
    doLast {
        val missing = signingFields.filterValues { it.isNullOrBlank() }.keys
        if (missing.isNotEmpty()) {
            throw GradleException("Android release signing is missing: ${missing.joinToString()}. Configure android/key.properties or NUMLAB_ANDROID_* variables.")
        }
        if (uploadKeystore?.isFile != true || signingFields["keyAlias"].equals("androiddebugkey", ignoreCase = true)) {
            throw GradleException("Android release signing requires an existing upload keystore and a non-debug alias.")
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyReleaseSigning)
}

android {
    namespace = "com.numlab.ai.numlab_frontend"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.numlab.ai.numlab_frontend"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            storeFile = uploadKeystore
            storePassword = signingFields["storePassword"]
            keyAlias = signingFields["keyAlias"]
            keyPassword = signingFields["keyPassword"]
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
