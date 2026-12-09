plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val dartDefines: Map<String, String> =
    (project.findProperty("dart-defines") as? String)
        .orEmpty()
        .split(",")
        .filter { it.isNotBlank() }
        .mapNotNull { encoded ->
            runCatching { String(java.util.Base64.getDecoder().decode(encoded), Charsets.UTF_8) }.getOrNull()
        }
        .mapNotNull { pair ->
            val at = pair.indexOf('=')
            if (at > 0) pair.substring(0, at) to pair.substring(at + 1) else null
        }
        .toMap()

val pushSettings: List<Pair<String, String>> =
    listOf(
        Triple("google_api_key", "FCM_API_KEY", "ourly.fcmApiKey"),
        Triple("google_app_id", "FCM_APP_ID", "ourly.fcmAppId"),
        Triple("project_id", "FCM_PROJECT_ID", "ourly.fcmProjectId"),
        Triple("gcm_defaultSenderId", "FCM_SENDER_ID", "ourly.fcmSenderId"),
    ).map { (name, define, property) ->
        val fromDefine = dartDefines[define]?.trim().orEmpty()
        val fromProperty = (project.findProperty(property) as? String)?.trim().orEmpty()
        name to fromDefine.ifEmpty { fromProperty }
    }

val pushReady = pushSettings.all { it.second.isNotEmpty() }

android {
    namespace = "app.dearly.dearly"
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "app.dearly.dearly"
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        pushSettings.forEach { (name, value) ->
            resValue("string", name, if (pushReady) value else "")
        }
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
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
    implementation("com.google.firebase:firebase-messaging:26.0.2")
}
