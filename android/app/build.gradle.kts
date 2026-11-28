plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

val displayFontAssets = layout.buildDirectory.dir("generated/displayFontAssets")
val copyDisplayFont by tasks.registering(Sync::class) {
    from(rootProject.file("../WebExtension")) {
        include("Sacramento-Regular.ttf", "Sacramento-OFL.txt")
    }
    into(displayFontAssets)
}

android {
    namespace = "app.speedbump"
    compileSdk = 36

    defaultConfig {
        applicationId = "app.speedbump"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlin { jvmToolchain(17) }
    buildFeatures { compose = true }
    sourceSets.getByName("main").assets.srcDir(displayFontAssets)
}

tasks.named("preBuild") { dependsOn(copyDisplayFont) }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.06.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.10.1")
    testImplementation("junit:junit:4.13.2")
}
