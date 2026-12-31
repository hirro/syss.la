plugins {
    id("com.android.application") version "9.5.3" apply false
    // AGP builds Kotlin itself. This line decides which version it uses.
    id("org.jetbrains.kotlin.android") version "2.4.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.21" apply false
    id("org.jetbrains.kotlin.plugin.serialization") version "2.4.21" apply false
}
