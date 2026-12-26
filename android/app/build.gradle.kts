import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Llave de firma de producción. Vive fuera del repositorio; su ubicación y
// contraseña están en android/key.properties (ignorado por Git).
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "co.gastoshormiga.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // Permite definir el nombre de la app por tipo de build (resValue).
    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // No cambiar: es la identidad de la app. Con otro id, quienes ya la
        // tienen instalada no recibirían las actualizaciones.
        applicationId = "co.gastoshormiga.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Salen de `version:` en pubspec.yaml (ej. 1.0.0+1 → name 1.0.0, code 1).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Nombre debajo del ícono (el AndroidManifest usa @string/app_name).
        resValue("string", "app_name", "Migaja")
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            // La versión de desarrollo (`flutter run`) se instala aparte de la
            // real: otro id, otro nombre y sus propios datos. Así se pueden
            // tener las dos en el mismo celular sin choques de firma.
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Migaja (dev)")
        }
        release {
            // Sin la llave (ej. en CI) se firma con la de depuración para que
            // compile; ese APK no sirve para compartir ni actualizar.
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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
