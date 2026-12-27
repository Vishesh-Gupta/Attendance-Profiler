package com.example.android.htn

import com.example.android.htn.data.ThemeSettings
import android.app.Application
import com.example.android.htn.data.AttendanceRepository
import com.example.android.htn.data.AuthRepository
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FirebaseFirestore

class AttendanceApp : Application() {

    /** False when the app was built without app/google-services.json and isn't using the emulators. */
    val firebaseConfigured: Boolean by lazy {
        val emulatorHost = BuildConfig.FIREBASE_EMULATOR_HOST
        if (emulatorHost.isEmpty()) {
            FirebaseApp.getApps(this).isNotEmpty() || FirebaseApp.initializeApp(this) != null
        } else {
            useEmulators(emulatorHost)
            true
        }
    }

    /** Points the app at `npm run emulators` in firebase/. The project id must match the one used there. */
    private fun useEmulators(host: String) {
        if (FirebaseApp.getApps(this).isEmpty()) {
            FirebaseApp.initializeApp(
                this,
                FirebaseOptions.Builder()
                    .setProjectId("demo-attendance")
                    .setApplicationId("1:1:android:1")
                    .setApiKey("emulator")
                    .build(),
            )
        }
        // Firebase only accepts this once per process, and tests create the application more than once.
        if (emulatorsConfigured) return
        emulatorsConfigured = true
        FirebaseFirestore.getInstance().useEmulator(host, 8080)
        FirebaseAuth.getInstance().useEmulator(host, 9099)
    }

    private companion object {
        var emulatorsConfigured = false
    }

    val themeSettings: ThemeSettings by lazy { ThemeSettings(this) }

    val authRepository: AuthRepository by lazy {
        AuthRepository(FirebaseAuth.getInstance(), FirebaseFirestore.getInstance())
    }

    val repository: AttendanceRepository by lazy {
        AttendanceRepository(FirebaseFirestore.getInstance())
    }
}
