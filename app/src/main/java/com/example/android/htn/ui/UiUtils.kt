package com.example.android.htn.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import com.example.android.htn.AttendanceApp
import com.google.firebase.FirebaseNetworkException
import com.google.firebase.FirebaseTooManyRequestsException
import com.google.firebase.auth.FirebaseAuthInvalidCredentialsException
import com.google.firebase.auth.FirebaseAuthInvalidUserException
import com.google.firebase.auth.FirebaseAuthUserCollisionException
import com.google.firebase.auth.FirebaseAuthWeakPasswordException
import com.google.firebase.firestore.FirebaseFirestoreException
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

@Composable
fun rememberApp(): AttendanceApp = LocalContext.current.applicationContext as AttendanceApp

/** The user's locale, read so that screens update if it changes. */
@Composable
fun currentLocale(): Locale = LocalConfiguration.current.locales[0]

fun todayEpochDay(): Long = LocalDate.now().toEpochDay()

private val dateFormatter = DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM)

fun formatEpochDay(epochDay: Long): String = LocalDate.ofEpochDay(epochDay).format(dateFormatter)

fun percent(rate: Double): String = "${Math.round(rate * 100)}%"

/** What to tell the person when something fails. Raw Firebase messages are mostly jargon. */
fun Throwable.userMessage(): String = when (this) {
    is FirebaseNetworkException -> OFFLINE_MESSAGE
    is FirebaseTooManyRequestsException -> "Too many attempts. Wait a few minutes and try again."
    is FirebaseAuthWeakPasswordException -> "Choose a stronger password (at least 6 characters)."
    is FirebaseAuthUserCollisionException -> "An account with that email already exists. Sign in instead."
    is FirebaseAuthInvalidUserException -> "No account matches that email."
    is FirebaseAuthInvalidCredentialsException -> "That email or password isn't right."
    is FirebaseFirestoreException -> when (code) {
        FirebaseFirestoreException.Code.PERMISSION_DENIED ->
            "You're not allowed to do that. It may no longer be possible, or your role may have changed."
        FirebaseFirestoreException.Code.UNAVAILABLE, FirebaseFirestoreException.Code.DEADLINE_EXCEEDED -> OFFLINE_MESSAGE
        FirebaseFirestoreException.Code.NOT_FOUND -> "That no longer exists. It may have just been removed."
        else -> readableMessage()
    }
    else -> readableMessage()
}

private const val OFFLINE_MESSAGE = "Can't reach the server. Check your connection and try again."

private fun Throwable.readableMessage(): String = localizedMessage?.takeIf { it.isNotBlank() } ?: "Something went wrong"

/** "Sep 11, 2026" for one-day events, "Sep 11, 2026 – Sep 13, 2026" for longer ones. */
fun formatEventDates(event: com.example.android.htn.data.Event): String =
    if (event.endEpochDay == event.startEpochDay) formatEpochDay(event.startEpochDay)
    else "${formatEpochDay(event.startEpochDay)} – ${formatEpochDay(event.endEpochDay)}"

/** A greeting for the hour of the day (0 to 23). */
fun greetingFor(hour: Int): String = when (hour) {
    in 5..11 -> "Good morning"
    in 12..16 -> "Good afternoon"
    in 17..21 -> "Good evening"
    else -> "Hello"
}

/** How far away an event is, in words: "In 12 days", "Tomorrow", "Happening now", "Ended". */
fun countdownLabel(event: com.example.android.htn.data.Event, todayEpochDay: Long): String {
    val days = event.startEpochDay - todayEpochDay
    return when {
        event.isOver(todayEpochDay) -> "Ended"
        days <= 0 && event.startEpochDay == event.endEpochDay -> "Today"
        days <= 0 -> "Happening now"
        days == 1L -> "Tomorrow"
        days < 14 -> "In $days days"
        days < 60 -> "In ${days / 7} weeks"
        else -> "In ${days / 30} months"
    }
}
