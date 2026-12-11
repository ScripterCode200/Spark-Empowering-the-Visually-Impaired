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
    if (project.name != "app") {
        tasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile::class.java)
            .configureEach {
                val javaTask = project.tasks
                    .withType(JavaCompile::class.java)
                    .firstOrNull()
                val target = when (javaTask?.sourceCompatibility) {
                    "17" -> org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
                    "21" -> org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_21
                    "1.8", "8" -> org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_1_8
                    else -> org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
                }
                compilerOptions.jvmTarget.set(target)
            }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
