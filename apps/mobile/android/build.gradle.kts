allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Flutter's integration_test plugin uses dynamic AndroidX Test versions.
    // Keep normal APK builds reproducible and aligned with Flutter 3.44.6's example.
    configurations.configureEach {
        resolutionStrategy.force(
            "androidx.test:runner:1.6.2",
            "androidx.test:rules:1.6.1",
            "androidx.test.espresso:espresso-core:3.6.1",
        )
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
