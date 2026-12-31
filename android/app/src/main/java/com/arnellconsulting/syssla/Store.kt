package com.arnellconsulting.syssla

import android.util.AtomicFile
import java.io.File
import java.io.IOException
import java.util.concurrent.Executor
import kotlinx.serialization.json.Json

/** Keeps the state in a file that only this app can read. */
class Store(file: File, private val executor: Executor) {
    private val file = AtomicFile(file)
    private val json = Json { ignoreUnknownKeys = true }

    /** Throws when there is a file that can't be read, so that it isn't replaced by an empty one. */
    fun load(): AppState {
        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) return AppState()
        return json.decodeFromString(file.readFully().decodeToString())
    }

    /** Saves in the background, in the order of the calls. */
    fun save(state: AppState, onResult: (saved: Boolean) -> Unit) = executor.execute { onResult(write(state)) }

    private fun write(state: AppState): Boolean {
        val stream = try {
            file.startWrite()
        } catch (_: IOException) {
            return false
        }
        return try {
            stream.write(json.encodeToString(AppState.serializer(), state).encodeToByteArray())
            file.finishWrite(stream)
            true
        } catch (_: IOException) {
            file.failWrite(stream)
            false
        }
    }
}
