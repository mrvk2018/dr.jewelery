import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile
import java.io.InputStreamReader
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()

fun Properties.requireKeystoreProperty(name: String): String {
    getProperty(name)?.let { return it.trim() }
    for (key in stringPropertyNames()) {
        if (key.trim('\uFEFF', ' ') == name) {
            return getProperty(key)?.trim()
                ?: error("key.properties: $name is empty")
        }
    }
    error("key.properties: $name is required")
}

if (hasReleaseKeystore) {
    keystorePropertiesFile.inputStream().use { stream ->
        InputStreamReader(stream, Charsets.UTF_8).use { reader ->
            keystoreProperties.load(reader)
        }
    }
}

android {
    namespace = "com.jewelrysunlight.jewelry_sunlight_store"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.jewelrysunlight.jewelry_sunlight_store"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                val storePath = keystoreProperties.requireKeystoreProperty("storeFile")
                keyAlias = keystoreProperties.requireKeystoreProperty("keyAlias")
                keyPassword = keystoreProperties.requireKeystoreProperty("keyPassword")
                storePassword = keystoreProperties.requireKeystoreProperty("storePassword")
                storeFile = rootProject.file(storePath)
                storeType =
                    keystoreProperties.getProperty("storeType")?.trim() ?: "pkcs12"
                enableV1Signing = true
                enableV2Signing = true
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

gradle.taskGraph.whenReady {
    val isReleaseArtifact =
        allTasks.any { task ->
            task.name == "bundleRelease" ||
                task.name == "assembleRelease" ||
                task.name == "packageReleaseBundle"
        }
    if (isReleaseArtifact && !hasReleaseKeystore) {
        throw GradleException(
            "Release signing is not configured. Create android/key.properties " +
                "(storeFile, storePassword, keyAlias, keyPassword) and place the " +
                "upload keystore at android/app/upload-keystore.jks. " +
                "These files must never be committed to git.",
        )
    }
}

tasks.withType<KotlinCompile>().configureEach {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}