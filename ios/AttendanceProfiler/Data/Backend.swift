import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Connects Firebase when the app starts. Mirrors the Android app: a real project needs its config
/// file, and a build can instead be pointed at the local emulators.
enum Backend {
    /// False when the app has no GoogleService-Info.plist and isn't using the emulators.
    private(set) static var configured = false

    /// True when a UI test is driving the app. It swaps the password field for a plain one, because a secure field's "Save
    /// Password?" prompt would cover the screen.
    static let underTest = ProcessInfo.processInfo.environment["UI_TESTING"] == "1"

    static func start() {
        guard FirebaseApp.app() == nil else { configured = true; return }
        let emulatorHost = ProcessInfo.processInfo.environment["FIREBASE_EMULATOR_HOST"] ?? ""
        if !emulatorHost.isEmpty {
            // The project id must match the one `npm run emulators` uses in firebase/.
            let options = FirebaseOptions(googleAppID: "1:123456789012:ios:abcdef0123456789", gcmSenderID: "123456789012")
            options.projectID = "demo-attendance"
            options.apiKey = "emulator"
            FirebaseApp.configure(options: options)
            Auth.auth().useEmulator(withHost: emulatorHost, port: 9099)
            // Set directly rather than with useEmulator(), which left TLS switched on.
            let settings = FirestoreSettings()
            settings.host = "\(emulatorHost):8080"
            settings.isSSLEnabled = false
            settings.cacheSettings = MemoryCacheSettings()
            Firestore.firestore().settings = settings
            configured = true
        } else if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
            configured = true
        }
    }
}

/// What to tell the person when something fails. Raw Firebase messages are mostly jargon.
func userMessage(_ error: Error) -> String {
    if let friendly = error as? FriendlyError { return friendly.message }
    let offline = "Can't reach the server. Check your connection and try again."
    let nsError = error as NSError
    if nsError.domain == AuthErrorDomain {
        switch AuthErrorCode(rawValue: nsError.code) {
        case .networkError: return offline
        case .tooManyRequests: return "Too many attempts. Wait a few minutes and try again."
        case .weakPassword: return "Choose a stronger password (at least 6 characters)."
        case .emailAlreadyInUse: return "An account with that email already exists. Sign in instead."
        case .userNotFound: return "No account matches that email."
        case .wrongPassword, .invalidCredential, .invalidEmail: return "That email or password isn't right."
        default: break
        }
    }
    if nsError.domain == FirestoreErrorDomain {
        switch FirestoreErrorCode.Code(rawValue: nsError.code) {
        case .permissionDenied: return "You're not allowed to do that. It may no longer be possible, or your role may have changed."
        case .unavailable, .deadlineExceeded: return offline
        case .notFound: return "That no longer exists. It may have just been removed."
        default: break
        }
    }
    let message = nsError.localizedDescription
    return message.isEmpty ? "Something went wrong" : message
}

/// An error whose message is already written for the person using the app.
struct FriendlyError: Error {
    let message: String
}

func isFirestoreError(_ error: Error, _ codes: FirestoreErrorCode.Code...) -> Bool {
    let nsError = error as NSError
    guard nsError.domain == FirestoreErrorDomain, let code = FirestoreErrorCode.Code(rawValue: nsError.code) else { return false }
    return codes.contains(code)
}
