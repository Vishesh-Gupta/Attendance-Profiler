import Foundation
import FirebaseAuth
import FirebaseFirestore
import AttendanceCore

struct AuthUser: Equatable {
    let uid: String
    let email: String
}

/// Sign-in, sign-up and the account's profile document.
final class AuthService {
    private var auth: Auth { Auth.auth() }
    private var db: Firestore { Firestore.firestore() }

    /// Calls `onChange` now and whenever someone signs in or out.
    func observe(_ onChange: @escaping (AuthUser?) -> Void) -> Subscription {
        let handle = auth.addStateDidChangeListener { _, user in
            onChange(user.map { AuthUser(uid: $0.uid, email: $0.email ?? "") })
        }
        return Subscription { [auth] in auth.removeStateDidChangeListener(handle) }
    }

    func signIn(email: String, password: String) async throws {
        try await auth.signIn(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
    }

    /// Creates the account and its participant profile. Roles are assigned later by an organizer.
    func signUp(name: String, email: String, password: String, organization: String) async throws {
        let result = try await auth.createUser(withEmail: email.trimmingCharacters(in: .whitespaces), password: password)
        try await createProfile(uid: result.user.uid, email: result.user.email ?? "", name: name, organization: organization)
    }

    /// Also used to finish setup if sign-up was interrupted after the account was created.
    func createProfile(uid: String, email: String, name: String, organization: String) async throws {
        try await db.collection("users").document(uid).setData([
            "name": name.trimmingCharacters(in: .whitespaces),
            "email": email,
            "organization": organization.trimmingCharacters(in: .whitespaces),
            "role": Role.participant.rawValue,
            "createdAt": FieldValue.serverTimestamp(),
        ])
    }

    func sendPasswordReset(email: String) async throws {
        try await auth.sendPasswordReset(withEmail: email.trimmingCharacters(in: .whitespaces))
    }

    func signOut() {
        try? auth.signOut()
    }
}
