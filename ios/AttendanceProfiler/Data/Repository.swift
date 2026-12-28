import Foundation
import FirebaseFirestore
import AttendanceCore
import OSLog

private let log = Logger(subsystem: "com.example.attendanceprofiler", category: "firestore")

// Cloud Firestore layout (see firebase/firestore.rules for who can do what). It is shared with the
// Android app, whose AttendanceRepository.kt this file follows function for function.
//
//   users/{uid}                                  name, email, organization, role, createdAt
//   events/{eventId}                             name, location, description, startEpochDay, endEpochDay,
//                                                createdBy, createdAt
//   events/{eventId}/checkIns/{uid}              userId, checkedInAt, checkedInBy, method
//   events/{eventId}/registrations/{uid}         userId, registeredAt, status, reviewedBy, reviewedAt,
//                                                notifiedStatus, notifiedAt (set by Cloud Functions)
//   events/{eventId}/projects/{teamCode}         title, description, link, memberIds, members {uid: name},
//                                                createdBy, assignedJudges, createdAt, updatedAt
//   events/{eventId}/projects/{teamCode}/scores/{judgeUid}
//                                                judgeId, innovation, technical, design, impact, comment,
//                                                updatedAt
//   events/{eventId}/teamMembers/{uid}           projectId (at most one team per person per event)
//   events/{eventId}/results/leaderboard         entries, publishedAt, publishedBy

final class Repository {
    private var db: Firestore { Firestore.firestore() }
    private var users: CollectionReference { db.collection("users") }
    private var events: CollectionReference { db.collection("events") }

    // MARK: Listening

    /// Listens to a query. A failed listener (typically permission denied right after sign-out or a
    /// role change) reports an empty list rather than leaving the screen loading.
    ///
    /// Until the server has answered once, what arrives is whatever the offline cache happens to
    /// hold, which can be a fragment (one person, no projects). Those early answers are held back
    /// so screens don't flash wrong totals; offline, the cached answer is shown after a short wait.
    private func listen<T>(_ query: Query, _ parse: @escaping (DocumentSnapshot) -> T?, _ onChange: @escaping ([T]) -> Void) -> Subscription {
        var delivered = false
        var held: DispatchWorkItem?
        // Metadata changes are included so the listener hears when the server confirms the cache.
        let registration = query.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
            if let error { log.error("Firestore listener failed: \(String(describing: error), privacy: .public)") }
            let items = snapshot?.documents.compactMap(parse) ?? []
            held?.cancel()
            held = nil
            if !delivered, snapshot?.metadata.isFromCache == true {
                let work = DispatchWorkItem {
                    delivered = true
                    onChange(items)
                }
                held = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
            } else {
                delivered = true
                onChange(items)
            }
        }
        return Subscription {
            held?.cancel()
            registration.remove()
        }
    }

    private func listen<T>(_ document: DocumentReference, _ parse: @escaping (DocumentSnapshot) -> T?, _ onChange: @escaping (T?) -> Void) -> Subscription {
        let registration = document.addSnapshotListener { snapshot, error in
            if let error { log.error("Firestore listener failed: \(String(describing: error), privacy: .public)") }
            onChange(snapshot.flatMap(parse))
        }
        return Subscription { registration.remove() }
    }

    // MARK: People

    func user(_ uid: String, _ onChange: @escaping (UserProfile?) -> Void) -> Subscription {
        listen(users.document(uid), Parse.user, onChange)
    }

    /// The signed-in person's own profile. Unlike `user`, this tells "there is no profile" apart
    /// from "couldn't find out": an answer from the offline cache saying it doesn't exist is ignored,
    /// and a failure is reported, so nobody is asked to set up a profile they already have.
    func ownProfile(_ uid: String, _ onChange: @escaping (Result<UserProfile?, Error>) -> Void) -> Subscription {
        let registration = users.document(uid).addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
            if let error {
                log.error("Profile listener failed: \(String(describing: error), privacy: .public)")
                onChange(.failure(error))
                return
            }
            guard let snapshot else { return }
            if !snapshot.exists && snapshot.metadata.isFromCache { return }
            onChange(.success(Parse.user(snapshot)))
        }
        return Subscription { registration.remove() }
    }

    /// Volunteers and organizers only.
    func users(_ onChange: @escaping ([UserProfile]) -> Void) -> Subscription {
        listen(users.order(by: "name"), Parse.user, onChange)
    }

    func updateProfile(uid: String, name: String, organization: String) async throws {
        try await users.document(uid).updateData(["name": name.trimmed, "organization": organization.trimmed])
    }

    func setRole(uid: String, role: Role) async throws {
        try await users.document(uid).updateData(["role": role.rawValue])
    }

    // MARK: Events

    func events(_ onChange: @escaping ([Event]) -> Void) -> Subscription {
        listen(events.order(by: "startEpochDay", descending: true), Parse.event, onChange)
    }

    func event(_ eventId: String, _ onChange: @escaping (Event?) -> Void) -> Subscription {
        listen(events.document(eventId), Parse.event, onChange)
    }

    func createEvent(name: String, location: String, description: String, startEpochDay: Int, endEpochDay: Int, createdBy: String) async throws -> String {
        let ref = events.document()
        try await ref.setData([
            "name": name.trimmed,
            "location": location.trimmed,
            "description": description.trimmed,
            "startEpochDay": startEpochDay,
            "endEpochDay": endEpochDay,
            "createdBy": createdBy,
            "createdAt": FieldValue.serverTimestamp(),
        ])
        return ref.documentID
    }

    /// Organizers only. Moving the start date moves the team deadline with it.
    func updateEvent(eventId: String, name: String, location: String, description: String, startEpochDay: Int, endEpochDay: Int) async throws {
        try await events.document(eventId).updateData([
            "name": name.trimmed,
            "location": location.trimmed,
            "description": description.trimmed,
            "startEpochDay": startEpochDay,
            "endEpochDay": endEpochDay,
        ])
    }

    /// Organizers only. Firestore doesn't delete subcollections with their parent, so remove them first.
    func deleteEvent(_ eventId: String) async throws {
        let ref = events.document(eventId)
        let projects = try await ref.collection("projects").getDocuments().documents
        var children: [DocumentReference] = []
        for project in projects {
            children += try await project.reference.collection("scores").getDocuments().documents.map(\.reference)
        }
        children += projects.map(\.reference)
        for name in ["teamMembers", "results", "checkIns", "registrations"] {
            children += try await ref.collection(name).getDocuments().documents.map(\.reference)
        }
        for start in stride(from: 0, to: children.count, by: 400) {
            let batch = db.batch()
            children[start..<min(start + 400, children.count)].forEach { batch.deleteDocument($0) }
            try await batch.commit()
        }
        try await ref.delete()
    }

    // MARK: Check-ins and applications

    /// Volunteers and organizers only.
    func allCheckIns(_ onChange: @escaping ([CheckIn]) -> Void) -> Subscription {
        listen(db.collectionGroup("checkIns"), Parse.checkIn, onChange)
    }

    /// Volunteers and organizers only.
    func allRegistrations(_ onChange: @escaping ([Registration]) -> Void) -> Subscription {
        listen(db.collectionGroup("registrations"), Parse.registration, onChange)
    }

    /// Volunteers and organizers only.
    func checkIns(forEvent eventId: String, _ onChange: @escaping ([CheckIn]) -> Void) -> Subscription {
        listen(events.document(eventId).collection("checkIns"), Parse.checkIn, onChange)
    }

    /// Volunteers and organizers only.
    func registrations(forEvent eventId: String, _ onChange: @escaping ([Registration]) -> Void) -> Subscription {
        listen(events.document(eventId).collection("registrations"), Parse.registration, onChange)
    }

    func checkIns(of uid: String, _ onChange: @escaping ([CheckIn]) -> Void) -> Subscription {
        listen(db.collectionGroup("checkIns").whereField("userId", isEqualTo: uid), Parse.checkIn, onChange)
    }

    func registrations(of uid: String, _ onChange: @escaping ([Registration]) -> Void) -> Subscription {
        listen(db.collectionGroup("registrations").whereField("userId", isEqualTo: uid), Parse.registration, onChange)
    }

    private func registrationRef(_ eventId: String, _ uid: String) -> DocumentReference {
        events.document(eventId).collection("registrations").document(uid)
    }

    /// Applies to attend. Organizers then approve, waitlist or decline.
    func register(eventId: String, uid: String) async throws {
        try await registrationRef(eventId, uid).setData([
            "userId": uid,
            "registeredAt": FieldValue.serverTimestamp(),
            "status": RegistrationStatus.pending.rawValue,
        ])
    }

    /// Approved applicants who lost the email: sends the "confirm my spot" email again. The rules
    /// allow this once every 5 minutes.
    func resendConfirmationEmail(eventId: String, uid: String) async throws {
        do {
            try await registrationRef(eventId, uid).updateData(["resendRequestedAt": FieldValue.serverTimestamp()])
        } catch let error where isFirestoreError(error, .permissionDenied) {
            throw FriendlyError(message: "The email was sent recently. Check your inbox and spam folder, or try again in a few minutes.")
        }
    }

    /// Organizers only: records a decision for someone who never applied, such as a walk-in. Like
    /// `setRegistrationStatus`, this emails them.
    func registerOnBehalf(eventId: String, uid: String, status: RegistrationStatus, reviewer: String) async throws {
        try await registrationRef(eventId, uid).setData([
            "userId": uid,
            "registeredAt": FieldValue.serverTimestamp(),
            "status": status.rawValue,
            "reviewedBy": reviewer,
            "reviewedAt": FieldValue.serverTimestamp(),
        ])
    }

    /// Organizers only. Changing the status to approved, waitlisted or declined emails the applicant
    /// (see firebase/functions).
    func setRegistrationStatus(eventId: String, uid: String, status: RegistrationStatus, reviewer: String) async throws {
        try await registrationRef(eventId, uid).updateData([
            "status": status.rawValue,
            "reviewedBy": reviewer,
            "reviewedAt": FieldValue.serverTimestamp(),
        ])
    }

    func unregister(eventId: String, uid: String) async throws {
        try await registrationRef(eventId, uid).delete()
    }

    /// Volunteers and organizers only, while the desk is open (see `Event.checkInOpen`). Participants
    /// must have confirmed their spot. Needs a connection, since it checks for an existing check-in.
    func checkIn(eventId: String, userId: String, checkedInBy: String, method: CheckInMethod) async throws -> CheckInResult {
        let userRef = users.document(userId)
        let checkInRef = events.document(eventId).collection("checkIns").document(userId)
        let registrationRef = registrationRef(eventId, userId)
        let outcome = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                guard let user = Parse.user(try transaction.getDocument(userRef)) else { return CheckInResult.unknownUser }
                if try transaction.getDocument(checkInRef).exists { return CheckInResult.alreadyCheckedIn(user) }
                if user.role == .participant {
                    let registration = Parse.registration(try transaction.getDocument(registrationRef))
                    if registration?.confirmed != true { return CheckInResult.notApproved(user, registration?.status) }
                }
                transaction.setData([
                    "userId": userId,
                    "checkedInAt": FieldValue.serverTimestamp(),
                    "checkedInBy": checkedInBy,
                    "method": method.rawValue,
                ], forDocument: checkInRef)
                return CheckInResult.checkedIn(user)
            } catch let error as NSError {
                errorPointer?.pointee = error
                return nil
            }
        }
        guard let result = outcome as? CheckInResult else { throw FriendlyError(message: "Something went wrong") }
        return result
    }

    func undoCheckIn(eventId: String, userId: String) async throws {
        try await events.document(eventId).collection("checkIns").document(userId).delete()
    }

    // MARK: Teams and projects

    private func projectRef(_ eventId: String, _ projectId: String) -> DocumentReference {
        events.document(eventId).collection("projects").document(projectId)
    }

    private func membershipRef(_ eventId: String, _ uid: String) -> DocumentReference {
        events.document(eventId).collection("teamMembers").document(uid)
    }

    /// Organizers only.
    func projects(forEvent eventId: String, _ onChange: @escaping ([Project]) -> Void) -> Subscription {
        listen(events.document(eventId).collection("projects"), Parse.project, onChange)
    }

    /// Organizers only.
    func allProjects(_ onChange: @escaping ([Project]) -> Void) -> Subscription {
        listen(db.collectionGroup("projects"), Parse.project, onChange)
    }

    /// Projects whose team includes `uid`, across all events.
    func projects(of uid: String, _ onChange: @escaping ([Project]) -> Void) -> Subscription {
        listen(db.collectionGroup("projects").whereField("memberIds", arrayContains: uid), Parse.project, onChange)
    }

    /// Projects assigned to a judge, across all events or for one event.
    func assignedProjects(judgeId: String, eventId: String? = nil, _ onChange: @escaping ([Project]) -> Void) -> Subscription {
        let base: Query = eventId.map { events.document($0).collection("projects") } ?? db.collectionGroup("projects")
        return listen(base.whereField("assignedJudges", arrayContains: judgeId), Parse.project, onChange)
    }

    func project(eventId: String, projectId: String, _ onChange: @escaping (Project?) -> Void) -> Subscription {
        listen(projectRef(eventId, projectId), Parse.project, onChange)
    }

    /// The team `uid` is on at `eventId`, if any.
    func team(eventId: String, uid: String, _ onChange: @escaping (Project?) -> Void) -> Subscription {
        var inner: Subscription?
        var currentProjectId: String?? = nil // nil = nothing seen yet
        // Only act on membership the server has confirmed. Right after creating or joining a team the
        // membership exists locally first, and watching the team before the server has saved it is
        // refused (the read rule needs the team to exist), which would leave this stuck on nil.
        let registration = membershipRef(eventId, uid).addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, _ in
            guard let self else { return }
            if let snapshot, snapshot.metadata.hasPendingWrites { return }
            let projectId = snapshot?.get("projectId") as? String
            if let seen = currentProjectId, seen == projectId { return }
            currentProjectId = .some(projectId)
            inner?.cancel()
            inner = nil
            if let projectId {
                inner = self.project(eventId: eventId, projectId: projectId, onChange)
            } else {
                onChange(nil)
            }
        }
        return Subscription {
            registration.remove()
            inner?.cancel()
        }
    }

    /// Starts a team project with `me` as its first member. Returns the team code. `me` must be
    /// confirmed for the event and not on another team.
    func createProject(eventId: String, me: UserProfile, title: String, description: String, link: String) async throws -> String {
        let code = TeamCode.generate()
        let batch = db.batch()
        batch.setData([
            "title": title.trimmed,
            "description": description.trimmed,
            "link": link.trimmed,
            "memberIds": [me.uid],
            "members": [me.uid: me.name],
            "createdBy": me.uid,
            "assignedJudges": [String](),
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
        ], forDocument: projectRef(eventId, code))
        batch.setData(["projectId": code], forDocument: membershipRef(eventId, me.uid))
        try await batch.commit()
        return code
    }

    func updateProject(eventId: String, projectId: String, title: String, description: String, link: String) async throws {
        try await projectRef(eventId, projectId).updateData([
            "title": title.trimmed,
            "description": description.trimmed,
            "link": link.trimmed,
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    /// Adds `me` to the team with `code`. `me` must be confirmed for the event, and must have left any
    /// other team for this event first. People can't read a team before joining it, so a wrong code
    /// and a full team look the same from here.
    func joinTeam(eventId: String, code: String, me: UserProfile) async throws {
        let batch = db.batch()
        batch.updateData([
            "memberIds": FieldValue.arrayUnion([me.uid]),
            FieldPath(["members", me.uid]): me.name,
        ], forDocument: projectRef(eventId, code))
        batch.setData(["projectId": code], forDocument: membershipRef(eventId, me.uid))
        do {
            try await batch.commit()
        } catch let error where isFirestoreError(error, .notFound, .permissionDenied) {
            throw FriendlyError(message: "Couldn't join. Check the code with your teammate: either no team has that code for this event, or the team is already full (max \(Project.maxTeamSize)).")
        }
    }

    /// Removes `me` from `project`; the last member leaving deletes the project.
    func leaveTeam(_ project: Project, me: UserProfile) async throws {
        let ref = projectRef(project.eventId, project.id)
        let batch = db.batch()
        if project.memberIds == [me.uid] {
            batch.deleteDocument(ref)
        } else {
            batch.updateData([
                "memberIds": FieldValue.arrayRemove([me.uid]),
                FieldPath(["members", me.uid]): FieldValue.delete(),
            ], forDocument: ref)
        }
        batch.deleteDocument(membershipRef(project.eventId, me.uid))
        try await batch.commit()
    }

    /// Organizers only: removes the project, its scores and its members' team records.
    func deleteProject(_ project: Project) async throws {
        let ref = projectRef(project.eventId, project.id)
        let scores = try await ref.collection("scores").getDocuments().documents.map(\.reference)
        let batch = db.batch()
        scores.forEach { batch.deleteDocument($0) }
        project.memberIds.forEach { batch.deleteDocument(membershipRef(project.eventId, $0)) }
        batch.deleteDocument(ref)
        try await batch.commit()
    }

    /// Organizers only. `assignments` maps project ids to their judges.
    func setAssignedJudges(eventId: String, assignments: [String: [String]]) async throws {
        let entries = Array(assignments)
        for start in stride(from: 0, to: entries.count, by: 400) {
            let batch = db.batch()
            for (projectId, judges) in entries[start..<min(start + 400, entries.count)] {
                batch.updateData(["assignedJudges": judges], forDocument: projectRef(eventId, projectId))
            }
            try await batch.commit()
        }
    }

    // MARK: Scores and results

    /// Organizers only.
    func allScores(_ onChange: @escaping ([Score]) -> Void) -> Subscription {
        listen(db.collectionGroup("scores"), Parse.score, onChange)
    }

    func scores(by judgeId: String, _ onChange: @escaping ([Score]) -> Void) -> Subscription {
        listen(db.collectionGroup("scores").whereField("judgeId", isEqualTo: judgeId), Parse.score, onChange)
    }

    /// Team members, once results are published.
    func scores(eventId: String, projectId: String, _ onChange: @escaping ([Score]) -> Void) -> Subscription {
        listen(projectRef(eventId, projectId).collection("scores"), Parse.score, onChange)
    }

    /// Judges only, for projects assigned to them; replaces the judge's previous score.
    func saveScore(eventId: String, projectId: String, judgeId: String, values: [Criterion: Int], comment: String) async throws {
        var data: [String: Any] = [
            "judgeId": judgeId,
            "comment": comment.trimmed,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
        for criterion in Criterion.allCases { data[criterion.rawValue] = values[criterion] ?? Score.min }
        try await projectRef(eventId, projectId).collection("scores").document(judgeId).setData(data)
    }

    private func resultsRef(_ eventId: String) -> DocumentReference {
        events.document(eventId).collection("results").document("leaderboard")
    }

    func results(eventId: String, _ onChange: @escaping (PublishedResults?) -> Void) -> Subscription {
        listen(resultsRef(eventId), Parse.results, onChange)
    }

    /// Organizers only. Publishing again replaces the previous snapshot.
    func publishResults(eventId: String, entries: [ResultEntry], publishedBy: String) async throws {
        try await resultsRef(eventId).setData([
            "entries": entries.map { entry -> [String: Any] in
                [
                    "projectId": entry.projectId,
                    "title": entry.title,
                    "members": entry.members,
                    "rank": entry.rank ?? NSNull(),
                    "average": entry.average ?? NSNull(),
                    "judgeCount": entry.judgeCount,
                ]
            },
            "publishedAt": FieldValue.serverTimestamp(),
            "publishedBy": publishedBy,
        ])
    }

    func unpublishResults(eventId: String) async throws {
        try await resultsRef(eventId).delete()
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

// MARK: - Reading documents

private enum Parse {
    private static func int(_ value: Any?) -> Int? { (value as? NSNumber)?.intValue }

    private static func date(_ snapshot: DocumentSnapshot, _ field: String) -> Date {
        (snapshot.get(field, serverTimestampBehavior: .estimate) as? Timestamp)?.dateValue() ?? Date(timeIntervalSince1970: 0)
    }

    /// The event a document in one of its subcollections belongs to.
    private static func eventId(_ snapshot: DocumentSnapshot) -> String? { snapshot.reference.parent.parent?.documentID }

    static func user(_ snapshot: DocumentSnapshot) -> UserProfile? {
        guard snapshot.exists, let data = snapshot.data() else { return nil }
        return UserProfile(
            uid: snapshot.documentID,
            name: data["name"] as? String ?? "",
            email: data["email"] as? String ?? "",
            organization: data["organization"] as? String ?? "",
            role: Role.parse(data["role"] as? String)
        )
    }

    static func event(_ snapshot: DocumentSnapshot) -> Event? {
        guard snapshot.exists, let data = snapshot.data(), let start = int(data["startEpochDay"]) else { return nil }
        return Event(
            id: snapshot.documentID,
            name: data["name"] as? String ?? "",
            location: data["location"] as? String ?? "",
            startEpochDay: start,
            // Events created before multi-day support have no end date.
            endEpochDay: int(data["endEpochDay"]) ?? start,
            description: data["description"] as? String ?? ""
        )
    }

    static func checkIn(_ snapshot: DocumentSnapshot) -> CheckIn? {
        guard snapshot.exists, let data = snapshot.data(), let eventId = eventId(snapshot), let userId = data["userId"] as? String else { return nil }
        return CheckIn(
            eventId: eventId,
            userId: userId,
            checkedInAt: date(snapshot, "checkedInAt"),
            checkedInBy: data["checkedInBy"] as? String ?? "",
            method: data["method"] as? String == CheckInMethod.qr.rawValue ? .qr : .manual
        )
    }

    static func registration(_ snapshot: DocumentSnapshot) -> Registration? {
        guard snapshot.exists, let data = snapshot.data(), let eventId = eventId(snapshot), let userId = data["userId"] as? String else { return nil }
        return Registration(
            eventId: eventId,
            userId: userId,
            status: RegistrationStatus.parse(data["status"] as? String),
            registeredAt: date(snapshot, "registeredAt"),
            notifiedStatus: (data["notifiedStatus"] as? String).map(RegistrationStatus.parse),
            confirmedVia: data["confirmedVia"] as? String
        )
    }

    static func project(_ snapshot: DocumentSnapshot) -> Project? {
        guard snapshot.exists, let data = snapshot.data(), let eventId = eventId(snapshot) else { return nil }
        let memberIds = data["memberIds"] as? [String] ?? []
        let names = data["members"] as? [String: Any] ?? [:]
        return Project(
            id: snapshot.documentID,
            eventId: eventId,
            title: data["title"] as? String ?? "",
            description: data["description"] as? String ?? "",
            link: data["link"] as? String ?? "",
            members: memberIds.map { TeamMember(uid: $0, name: names[$0] as? String ?? "Teammate") },
            createdBy: data["createdBy"] as? String ?? "",
            assignedJudges: data["assignedJudges"] as? [String] ?? [],
            updatedAt: date(snapshot, "updatedAt")
        )
    }

    static func results(_ snapshot: DocumentSnapshot) -> PublishedResults? {
        guard snapshot.exists, let data = snapshot.data() else { return nil }
        let entries = (data["entries"] as? [[String: Any]] ?? []).compactMap { raw -> ResultEntry? in
            guard let projectId = raw["projectId"] as? String else { return nil }
            return ResultEntry(
                projectId: projectId,
                title: raw["title"] as? String ?? "",
                members: raw["members"] as? [String] ?? [],
                rank: int(raw["rank"]),
                average: (raw["average"] as? NSNumber)?.doubleValue,
                judgeCount: int(raw["judgeCount"]) ?? 0
            )
        }
        return PublishedResults(entries: entries, publishedAt: date(snapshot, "publishedAt"))
    }

    static func score(_ snapshot: DocumentSnapshot) -> Score? {
        guard snapshot.exists, let data = snapshot.data(),
              let projectRef = snapshot.reference.parent.parent,
              let eventId = projectRef.parent.parent?.documentID,
              let judgeId = data["judgeId"] as? String else { return nil }
        var values: [Criterion: Int] = [:]
        for criterion in Criterion.allCases {
            guard let value = int(data[criterion.rawValue]) else { return nil }
            values[criterion] = value
        }
        return Score(eventId: eventId, projectId: projectRef.documentID, judgeId: judgeId, values: values, comment: data["comment"] as? String ?? "")
    }
}

// MARK: - Live values for screens

// Live is tied to the main thread, like the screens that create these.
@MainActor
extension Repository {
    func liveUser(_ uid: String) -> Live<UserProfile?> { Live { self.user(uid, $0) } }
    func liveUsers() -> Live<[UserProfile]> { Live { self.users($0) } }
    func liveEvents() -> Live<[Event]> { Live { self.events($0) } }
    func liveEvent(_ eventId: String) -> Live<Event?> { Live { self.event(eventId, $0) } }
    func liveAllCheckIns() -> Live<[CheckIn]> { Live { self.allCheckIns($0) } }
    func liveAllRegistrations() -> Live<[Registration]> { Live { self.allRegistrations($0) } }
    func liveCheckIns(forEvent eventId: String) -> Live<[CheckIn]> { Live { self.checkIns(forEvent: eventId, $0) } }
    func liveRegistrations(forEvent eventId: String) -> Live<[Registration]> { Live { self.registrations(forEvent: eventId, $0) } }
    func liveCheckIns(of uid: String) -> Live<[CheckIn]> { Live { self.checkIns(of: uid, $0) } }
    func liveRegistrations(of uid: String) -> Live<[Registration]> { Live { self.registrations(of: uid, $0) } }
    func liveProjects(forEvent eventId: String) -> Live<[Project]> { Live { self.projects(forEvent: eventId, $0) } }
    func liveAllProjects() -> Live<[Project]> { Live { self.allProjects($0) } }
    func liveProjects(of uid: String) -> Live<[Project]> { Live { self.projects(of: uid, $0) } }
    func liveAssignedProjects(judgeId: String, eventId: String? = nil) -> Live<[Project]> {
        Live { self.assignedProjects(judgeId: judgeId, eventId: eventId, $0) }
    }
    func liveProject(eventId: String, projectId: String) -> Live<Project?> { Live { self.project(eventId: eventId, projectId: projectId, $0) } }
    func liveTeam(eventId: String, uid: String) -> Live<Project?> { Live { self.team(eventId: eventId, uid: uid, $0) } }
    func liveAllScores() -> Live<[Score]> { Live { self.allScores($0) } }
    func liveScores(by judgeId: String) -> Live<[Score]> { Live { self.scores(by: judgeId, $0) } }
    func liveScores(eventId: String, projectId: String) -> Live<[Score]> { Live { self.scores(eventId: eventId, projectId: projectId, $0) } }
    func liveResults(eventId: String) -> Live<PublishedResults?> { Live { self.results(eventId: eventId, $0) } }
}
