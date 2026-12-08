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
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Üçüncü taraf eklenti modüllerinin (image_picker_android vb.) kendi "lintVital"
// denetimi çalıştırılmaz: bu kodu biz değiştiremeyiz ve sonuçları APK'ya
// yansımaz. Uygulamanın kendi (:app) lint denetimi açık kalır.
subprojects {
    if (project.name != "app") {
        tasks.configureEach {
            if (name.startsWith("lintVital")) {
                enabled = false
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
