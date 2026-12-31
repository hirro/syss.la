package com.arnellconsulting.syssla

import android.app.Application
import android.os.Bundle
import android.view.WindowManager
import android.widget.Toast
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import androidx.biometric.BiometricPrompt
import androidx.compose.runtime.LaunchedEffect
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.arnellconsulting.syssla.ui.SysslaUi
import java.io.File
import java.util.concurrent.Executors

class SysslaApplication : Application() {
    val store by lazy { Store(File(filesDir, "syssla.json"), Executors.newSingleThreadExecutor()) }
}

class MainActivity : FragmentActivity() {
    private val model: AppModel by viewModels {
        viewModelFactory { initializer { AppModel((application as SysslaApplication).store) } }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val bars = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
        enableEdgeToEdge(bars, bars)
        val prompt = amountsPrompt()
        setContent {
            // Keeps amounts out of screenshots and the picture in the list of recent apps.
            LaunchedEffect(model.amountsVisible) {
                if (model.amountsVisible) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
            }
            SysslaUi(model, onShowAmounts = { askToShowAmounts(prompt) })
        }
    }

    // Stopping can come seconds after leaving, so the amounts are hidden already on pause.
    override fun onPause() {
        super.onPause()
        hideAmountsUnlessTurned()
    }

    // The unlock can succeed while the activity is paused behind the screen lock.
    override fun onStop() {
        super.onStop()
        hideAmountsUnlessTurned()
    }

    private fun hideAmountsUnlessTurned() {
        // Turning the phone also stops the activity, but nobody left the app then.
        if (!isChangingConfigurations) model.hideAmounts()
    }

    private fun amountsPrompt() = BiometricPrompt(
        this, ContextCompat.getMainExecutor(this),
        object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = model.showAmounts()
        },
    )

    private fun askToShowAmounts(prompt: BiometricPrompt) {
        val allowed = BIOMETRIC_WEAK or DEVICE_CREDENTIAL
        when (BiometricManager.from(this).canAuthenticate(allowed)) {
            BiometricManager.BIOMETRIC_SUCCESS, BiometricManager.BIOMETRIC_STATUS_UNKNOWN -> prompt.authenticate(
                BiometricPrompt.PromptInfo.Builder()
                    .setTitle("Show amounts")
                    .setAllowedAuthenticators(allowed)
                    .build()
            )
            else -> Toast.makeText(
                this, "Set a screen lock in the phone's settings to see amounts", Toast.LENGTH_LONG,
            ).show()
        }
    }
}
