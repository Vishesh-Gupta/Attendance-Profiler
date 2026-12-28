import SwiftUI
import AttendanceCore

@main
struct AttendanceProfilerApp: App {
    @StateObject private var session: Session
    @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.auto

    init() {
        Backend.start()
        _session = StateObject(wrappedValue: Session(services: .shared))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme(themeMode.colorScheme)
                .tint(Palette.primary)
        }
    }
}

/// The app's connections to the backend, shared by every screen through `Session`.
final class Services {
    /// Screens create their live data in `init`, before the environment is available, so they
    /// reach the repository through this.
    static let shared = Services()
    let auth = AuthService()
    let repository = Repository()
}

/// Who is signed in, and their profile. Screens read `session.repository` for data.
@MainActor
final class Session: ObservableObject {
    enum State: Equatable {
        case loading
        case notConfigured
        case signedOut
        /// The account exists but its profile doesn't yet (sign-up was interrupted).
        case needsProfile(AuthUser)
        case signedIn(UserProfile)
        /// Signed in, but the profile couldn't be loaded.
        case failed(String)
    }

    @Published private(set) var state: State = .loading
    /// True while sign-up is creating the profile, so the "finish setting up" screen doesn't flash.
    @Published var signingUp = false
    let services: Services
    var auth: AuthService { services.auth }
    var repository: Repository { services.repository }

    private var authSubscription: Subscription?
    private var profileSubscription: Subscription?

    init(services: Services) {
        self.services = services
        guard Backend.configured else {
            state = .notConfigured
            return
        }
        authSubscription = services.auth.observe { [weak self] user in
            guard let self else { return }
            self.profileSubscription?.cancel()
            self.profileSubscription = nil
            guard let user else {
                self.state = .signedOut
                return
            }
            self.state = .loading
            self.profileSubscription = services.repository.ownProfile(user.uid) { [weak self] result in
                switch result {
                case .success(let profile): self?.state = profile.map(State.signedIn) ?? .needsProfile(user)
                case .failure(let error): self?.state = .failed(userMessage(error))
                }
            }
        }
    }
}
