import SwiftUI
import AttendanceCore

private let minPasswordLength = 6

/// Sign in or create an account.
struct AuthView: View {
    @EnvironmentObject private var session: Session
    @State private var signUp = false
    @State private var name = ""
    @State private var organization = ""
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var message: String?

    private var canSubmit: Bool {
        guard !busy, !email.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        if signUp { return !name.trimmingCharacters(in: .whitespaces).isEmpty && password.count >= minPasswordLength }
        return !password.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Illustration(systemImage: "checkmark", size: 88).padding(.top, 32)
                Text("Attendance Profiler").font(.largeTitle.weight(.bold)).foregroundStyle(Palette.onSurface)
                Text("One app for organizers, participants, judges and volunteers.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                Picker("Mode", selection: $signUp) {
                    Text("Sign in").tag(false)
                    Text("Create account").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.top, 6)
                fields
                actions
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreen()
        .messageBanner($message)
        .animation(.easeInOut(duration: 0.2), value: signUp)
    }

    @ViewBuilder
    private var fields: some View {
        if signUp {
            TextField("Full name", text: $name)
                .textContentType(.name)
                .appField()
            TextField("School / company (optional)", text: $organization)
                .textContentType(.organizationName)
                .appField()
        }
        TextField("Email", text: $email)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .appField()
        if Backend.underTest {
            TextField("Password", text: $password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .appField()
        } else {
            SecureField("Password", text: $password)
                .textContentType(signUp ? .newPassword : .password)
                .appField()
        }
        if signUp {
            Text("At least \(minPasswordLength) characters")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: submit) {
            Text(signUp ? "Create account" : "Sign in").frame(maxWidth: .infinity).frame(minHeight: 48)
        }
        .buttonStyle(.primary)
        .disabled(!canSubmit)
        // The segmented control above has the same words, so tests find this one by identifier.
        .accessibilityIdentifier("auth.submit")
        if signUp {
            Text("Everyone starts as a participant. An organizer can make you a judge, volunteer or organizer.")
                .font(.caption)
                .foregroundStyle(Palette.onSurfaceVariant)
                .multilineTextAlignment(.center)
        } else {
            Button("Forgot password?", action: resetPassword)
                .font(.subheadline)
                .disabled(busy || email.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func submit() {
        busy = true
        let creating = signUp
        if creating { session.signingUp = true }
        Task {
            do {
                if creating {
                    try await session.auth.signUp(name: name, email: email, password: password, organization: organization)
                } else {
                    try await session.auth.signIn(email: email, password: password)
                }
            } catch {
                message = userMessage(error)
            }
            session.signingUp = false
            busy = false
        }
    }

    private func resetPassword() {
        busy = true
        Task {
            do {
                try await session.auth.sendPasswordReset(email: email)
                message = "Password reset email sent."
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }
}

/// Shown when an account exists without a profile, which happens if sign-up was interrupted.
struct FinishSetupView: View {
    let user: AuthUser
    @EnvironmentObject private var session: Session
    @State private var name = ""
    @State private var organization = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Finish setting up").font(.largeTitle.weight(.bold)).foregroundStyle(Palette.onSurface)
                Text("Signed in as \(user.email)").foregroundStyle(Palette.onSurfaceVariant)
                TextField("Full name", text: $name).textContentType(.name).appField()
                TextField("School / company (optional)", text: $organization).textContentType(.organizationName).appField()
                Button(action: save) {
                    Text("Continue").frame(maxWidth: .infinity).frame(minHeight: 48)
                }
                .buttonStyle(.primary)
                .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Sign out") { session.auth.signOut() }
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .appScreen()
        .messageBanner($message)
    }

    private func save() {
        busy = true
        Task {
            do {
                try await session.auth.createProfile(uid: user.uid, email: user.email, name: name, organization: organization)
            } catch {
                message = userMessage(error)
            }
            busy = false
        }
    }
}

/// Shown when someone is signed in but their profile couldn't be loaded.
struct ProfileFailedView: View {
    let message: String
    @EnvironmentObject private var session: Session

    var body: some View {
        VStack(spacing: 12) {
            Illustration(systemImage: "wifi.exclamationmark")
            Text("Couldn't load your profile").font(.title2.weight(.bold)).foregroundStyle(Palette.onSurface)
            Text(message).foregroundStyle(Palette.onSurfaceVariant).multilineTextAlignment(.center)
            Text("It will load by itself once the connection is back.")
                .font(.footnote).foregroundStyle(Palette.onSurfaceVariant).multilineTextAlignment(.center)
            Button("Sign out") { session.auth.signOut() }.buttonStyle(.outline)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appScreen()
    }
}

/// Shown when the app was built without a Firebase configuration.
struct NotConfiguredView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Backend not configured").font(.largeTitle.weight(.bold)).foregroundStyle(Palette.onSurface)
            Text("This build has no Firebase configuration. Create a Firebase project, enable Email/Password sign-in and Cloud Firestore, download GoogleService-Info.plist into ios/AttendanceProfiler/ and build again, or run against the local emulators. See ios/README.md for the full steps.")
                .foregroundStyle(Palette.onSurfaceVariant)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .appScreen()
    }
}
