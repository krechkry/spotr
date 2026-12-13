import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

android {
    namespace = "cz.krechler.spotr"
    compileSdk = 36

    defaultConfig {
        applicationId = "cz.krechler.spotr"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"

        // CloudKit API token for the public database (reading). From local.properties or the environment,
        // never in git. Without it the app shows the made-up demo spots.
        val local = Properties().apply { rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use(::load) }
        val token = local.getProperty("cloudkit.apiToken") ?: System.getenv("SPOTR_CK_API_TOKEN") ?: ""
        val environment = local.getProperty("cloudkit.environment") ?: "production"
        buildConfigField("String", "CK_API_TOKEN", "\"$token\"")
        buildConfigField("String", "CK_ENVIRONMENT", "\"$environment\"")
    }

    // Upload key for Google Play: outside the repo in ~/.spotr/keystore.properties (storeFile, storePassword,
    // keyAlias, keyPassword). Without it release builds stay unsigned (debug builds are always signed).
    val keyProps = Properties().apply {
        File(System.getProperty("user.home"), ".spotr/keystore.properties").takeIf { it.exists() }?.inputStream()?.use(::load)
    }
    if (keyProps.getProperty("storeFile") != null) {
        signingConfigs.create("upload") {
            storeFile = File(keyProps.getProperty("storeFile"))
            storePassword = keyProps.getProperty("storePassword")
            keyAlias = keyProps.getProperty("keyAlias")
            keyPassword = keyProps.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfigs.findByName("upload")?.let { signingConfig = it }
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    testOptions { unitTests.isReturnDefaultValues = true }
}

kotlin {
    jvmToolchain(17)
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.compose.icons)
    implementation(libs.compose.tooling.preview)
    debugImplementation(libs.compose.tooling)
    implementation(libs.activity.compose)
    implementation(libs.lifecycle.viewmodel.compose)
    implementation(libs.lifecycle.runtime.compose)
    implementation(libs.serialization.json)
    implementation(libs.coroutines.android)
    implementation(libs.maplibre)
    implementation(libs.coil.compose)
    implementation(libs.coil.okhttp)
    implementation(libs.okhttp)
    implementation(libs.exifinterface)
    implementation(libs.mlkit.face)
    implementation(libs.mlkit.labeling)

    testImplementation(libs.junit)
    testImplementation(libs.coroutines.test)
}
