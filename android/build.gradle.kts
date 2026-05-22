plugins {
    id("com.android.application") version "8.11.1" apply false
    
    id("com.android.library") apply false
    
    id("org.jetbrains.kotlin.android") apply false
    
    id("com.google.gms.google-services") apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// ส่วนย้าย Build Directory (คงเดิม)
rootProject.layout.buildDirectory.value(rootProject.layout.buildDirectory.dir("../../build").get())

subprojects {
    layout.buildDirectory.value(rootProject.layout.buildDirectory.get().dir(name))
    evaluationDependsOn(":app")
}

tasks.register("clean", Delete::class) {
    delete(rootProject.layout.buildDirectory)
}