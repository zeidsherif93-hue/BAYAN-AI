plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}
val releaseStoreFile = System.getenv("BAYAN_KEYSTORE_PATH")
val releaseStorePassword = System.getenv("BAYAN_KEYSTORE_PASSWORD")
val releaseKeyAlias = System.getenv("BAYAN_KEY_ALIAS")
val releaseKeyPassword = System.getenv("BAYAN_KEY_PASSWORD")

android {
    namespace = "com.bayanai.app"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.bayanai.app"
        minSdk = 24
        targetSdk = 35
        versionCode = 3
        versionName = "1.2.1"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }
    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    signingConfigs {
        create("stableRelease") {
            if (!releaseStoreFile.isNullOrBlank()) storeFile = file(releaseStoreFile)
            if (!releaseStorePassword.isNullOrBlank()) storePassword = releaseStorePassword
            if (!releaseKeyAlias.isNullOrBlank()) keyAlias = releaseKeyAlias
            if (!releaseKeyPassword.isNullOrBlank()) keyPassword = releaseKeyPassword
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("stableRelease")
            isMinifyEnabled = false
        }
    }
}
tasks.configureEach {
    if (name == "validateSigningRelease" || name == "packageRelease") {
        doFirst {
            require(!releaseStoreFile.isNullOrBlank() && file(releaseStoreFile).exists()) {
                "Stable release keystore is missing. Configure BAYAN_KEYSTORE_* GitHub Actions secrets."
            }
            require(!releaseStorePassword.isNullOrBlank() && !releaseKeyAlias.isNullOrBlank() && !releaseKeyPassword.isNullOrBlank()) {
                "Stable release signing secrets are incomplete."
            }
        }
    }
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.10.01"))
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    // Embedded Godot 4.8 runtime and exported game project.
    implementation(files("libs/godot-lib.aar"))
    implementation(fileTree(mapOf("dir" to "godot/exportedAARs", "include" to listOf("**/*.jar", "*.aar"))))
    implementation(fileTree(mapOf("dir" to "godot/exportedAARs/aar_deps", "include" to listOf("**/*.jar", "*.aar"))))
    implementation("androidx.fragment:fragment-ktx:1.9.1")
    implementation("androidx.core:core-splashscreen:1.2.0")
    implementation("androidx.documentfile:documentfile:1.1.0")
    debugImplementation("androidx.compose.ui:ui-tooling")
    testImplementation("junit:junit:4.13.2")
}