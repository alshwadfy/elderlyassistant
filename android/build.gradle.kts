import java.io.File
import java.util.Properties

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val localProps = Properties().apply {
    val propsFile = rootProject.file("local.properties")
    if (propsFile.exists()) {
        propsFile.inputStream().use { load(it) }
    }
}
val androidSdkDir: File? = (localProps.getProperty("sdk.dir")
    ?: System.getenv("ANDROID_HOME")
    ?: System.getenv("ANDROID_SDK_ROOT"))
    ?.let { File(it) }
val healthyInstalledNdk: String? = androidSdkDir
    ?.resolve("ndk")
    ?.takeIf { it.isDirectory }
    ?.listFiles()
    ?.filter { it.isDirectory && File(it, "source.properties").isFile }
    ?.map { it.name }
    ?.sorted()
    ?.lastOrNull()

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Registered before plugin evaluation so FIFO afterEvaluate adjusts malformed
    // local NDK folders (missing source.properties) before AGP configures CMake/NDK.
    afterEvaluate {
        val fallbackNdk = healthyInstalledNdk
        val sdkDir = androidSdkDir
        if (fallbackNdk != null && sdkDir != null) {
            val androidExt = extensions.findByName("android")
            if (androidExt != null) {
                try {
                    val getNdk = androidExt.javaClass.getMethod("getNdkVersion")
                    val setNdk = androidExt.javaClass.getMethod("setNdkVersion", String::class.java)
                    val configured = getNdk.invoke(androidExt) as? String
                    if (configured != null && configured.isNotEmpty()) {
                        val configuredDir = sdkDir.resolve("ndk/$configured")
                        val isMalformed = configuredDir.exists() &&
                            !File(configuredDir, "source.properties").isFile
                        if (isMalformed) {
                            logger.lifecycle(
                                "[Rafiq] Replacing malformed NDK $configured with healthy NDK $fallbackNdk in ${project.path}",
                            )
                            setNdk.invoke(androidExt, fallbackNdk)
                        }
                    }
                } catch (_: Throwable) {
                    // Safe no-op if extension does not expose ndkVersion.
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
