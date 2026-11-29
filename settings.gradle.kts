pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "woodplanner"

include(":core")

val androidSdkPresent =
    (System.getenv("ANDROID_HOME") ?: System.getenv("ANDROID_SDK_ROOT")) != null ||
        file("local.properties").exists()
if (androidSdkPresent && file("app/build.gradle.kts").exists()) {
    include(":app")
}
