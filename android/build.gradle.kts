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
    if (project.name != "app") {
        // Pastikan plugin library lama (mis. file_picker 8.x yang mengunci compileSdk 34)
        // ikut memakai compileSdk minimal 36 agar cocok dengan flutter_plugin_android_lifecycle.
        project.afterEvaluate {
            val androidExt = extensions.findByName("android") ?: return@afterEvaluate
            val getCompileSdk = androidExt.javaClass.methods.firstOrNull {
                it.name == "getCompileSdk" && it.parameterTypes.isEmpty()
            }
            val setCompileSdk = androidExt.javaClass.methods.firstOrNull {
                it.name == "setCompileSdk" &&
                    it.parameterTypes.size == 1 &&
                    (it.parameterTypes[0] == Int::class.java ||
                        it.parameterTypes[0] == Integer::class.java)
            }
            val current = getCompileSdk?.invoke(androidExt) as? Int
            if (current != null && current < 36) {
                setCompileSdk?.invoke(androidExt, 36)
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
