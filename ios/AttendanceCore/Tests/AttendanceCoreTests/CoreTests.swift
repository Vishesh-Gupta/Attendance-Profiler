import XCTest
@testable import AttendanceCore

final class ProfilerTests: XCTestCase {
    private let events = (1...5).map { Event(id: "e\($0)", name: "Event \($0)", startEpochDay: $0 * 10) }

    func testNoEngagementIsEmpty() {
        let profile = Profiler.profile(allEvents: events, attendedEventIds: [], registeredEventIds: [], today: 100)
        XCTAssertEqual(profile.eligibleEvents, 0)
        XCTAssertEqual(profile.tier, .none)
        XCTAssertTrue(profile.timeline.isEmpty)
    }

    func testEventsBeforeFirstEngagementDontCount() {
        let profile = Profiler.profile(allEvents: events, attendedEventIds: ["e3", "e5"], registeredEventIds: ["e4"], today: 100)
        XCTAssertEqual(profile.eligibleEvents, 3)
        XCTAssertEqual(profile.eventsAttended, 2)
        XCTAssertEqual(profile.noShows, 1)
        XCTAssertEqual(profile.currentStreak, 1)
        XCTAssertEqual(profile.longestStreak, 1)
        XCTAssertEqual(profile.firstSeen?.id, "e3")
        XCTAssertEqual(profile.lastSeen?.id, "e5")
        XCTAssertEqual(profile.tier, .returning)
        XCTAssertEqual(profile.timeline.map(\.event.id), ["e5", "e4", "e3"])
        XCTAssertEqual(profile.timeline.map(\.status), [.attended, .noShow, .attended])
    }

    func testUpcomingEventsHaveNoVerdict() {
        let profile = Profiler.profile(allEvents: events, attendedEventIds: ["e1"], registeredEventIds: ["e5"], today: 35)
        XCTAssertEqual(profile.timeline.map(\.event.id), ["e3", "e2", "e1"])
        XCTAssertEqual(profile.noShows, 0)
        XCTAssertEqual(profile.attendanceRate, 1.0 / 3.0, accuracy: 0.0001)
    }

    func testOnlyConfirmedRegistrationsCanBeNoShows() {
        let profile = Profiler.profile(
            userId: "u",
            allEvents: events,
            checkIns: [CheckIn(eventId: "e1", userId: "u")],
            registrations: [
                Registration(eventId: "e2", userId: "u", status: .approved),
                Registration(eventId: "e3", userId: "u", status: .confirmed),
            ],
            today: 100
        )
        XCTAssertEqual(profile.noShows, 1)
    }

    func testTiers() {
        XCTAssertEqual(Profiler.tier(for: 0), .none)
        XCTAssertEqual(Profiler.tier(for: 1), .firstTimer)
        XCTAssertEqual(Profiler.tier(for: 3), .returning)
        XCTAssertEqual(Profiler.tier(for: 4), .veteran)
    }

    func testEventSummary() {
        let users = Dictionary(uniqueKeysWithValues: [
            UserProfile(uid: "a", name: "A", email: "", organization: "", role: .participant),
            UserProfile(uid: "b", name: "B", email: "", organization: "", role: .participant),
            UserProfile(uid: "v", name: "V", email: "", organization: "", role: .volunteer),
        ].map { ($0.uid, $0) })
        let summary = Profiler.summarize(
            event: events[1],
            allEvents: events,
            users: users,
            allCheckIns: [
                CheckIn(eventId: "e1", userId: "a"),
                CheckIn(eventId: "e2", userId: "a"), CheckIn(eventId: "e2", userId: "v"),
            ],
            allRegistrations: [
                Registration(eventId: "e2", userId: "a", status: .confirmed),
                Registration(eventId: "e2", userId: "b", status: .confirmed),
            ]
        )
        XCTAssertEqual(summary.registered, 2)
        XCTAssertEqual(summary.checkedIn, 2)
        XCTAssertEqual(summary.returning, 1)
        XCTAssertEqual(summary.firstTimers, 1)
        XCTAssertEqual(summary.walkIns, 1)
        XCTAssertEqual(summary.notYetArrived, 1)
        XCTAssertEqual(summary.byRole, [.participant: 1, .volunteer: 1])
    }
}

final class JudgingTests: XCTestCase {
    private func project(_ id: String, _ title: String, judges: [String] = []) -> Project {
        Project(id: id, eventId: "e", title: title, assignedJudges: judges)
    }
    private func score(_ projectId: String, _ judge: String, _ each: Int) -> Score {
        Score(eventId: "e", projectId: projectId, judgeId: judge, values: Dictionary(uniqueKeysWithValues: Criterion.allCases.map { ($0, each) }))
    }

    func testLeaderboardSharesRanksAndPutsUnscoredLast() {
        let board = Judging.leaderboard(
            projects: [project("p1", "Zeta"), project("p2", "Alpha"), project("p3", "Beta"), project("p4", "None")],
            scores: [score("p1", "j1", 8), score("p2", "j1", 8), score("p3", "j1", 9), score("p3", "j2", 10)]
        )
        XCTAssertEqual(board.map(\.project.id), ["p3", "p2", "p1", "p4"])
        XCTAssertEqual(board.map(\.rank), [1, 2, 2, 4])
        XCTAssertEqual(board[0].averageTotal, 38)
        XCTAssertNil(board[3].averageTotal)
        XCTAssertEqual(Judging.resultEntries(board).map(\.rank), [1, 2, 2, nil])
    }

    func testAutoAssignBalancesAndKeepsExisting() {
        let changes = Judging.autoAssign(
            projects: [project("p1", "A", judges: ["j1"]), project("p2", "B"), project("p3", "C")],
            judgeIds: ["j1", "j2", "j3"],
            judgesPerProject: 2
        )
        XCTAssertEqual(changes["p1"]?.first, "j1")
        XCTAssertTrue(changes.values.allSatisfy { $0.count == 2 && Set($0).count == 2 })
        var load: [String: Int] = [:]
        for judges in changes.values { for judge in judges { load[judge, default: 0] += 1 } }
        XCTAssertEqual(load.values.sorted(), [2, 2, 2])
        XCTAssertTrue(Judging.autoAssign(projects: [project("p", "A")], judgeIds: [], judgesPerProject: 2).isEmpty)
    }

    func testProgress() {
        let progress = Judging.progress(judgeId: "j1", projects: [project("p1", "A"), project("p2", "B")], scores: [score("p1", "j1", 5), score("p9", "j1", 5)])
        XCTAssertEqual(progress.scored, 1)
        XCTAssertEqual(progress.remaining, 1)
    }
}

final class CodesAndDatesTests: XCTestCase {
    func testQrPassRoundTrip() {
        XCTAssertEqual(QrPass.encode("abc_DEF-123"), "attendance-profiler:v1:abc_DEF-123")
        XCTAssertEqual(QrPass.decode(" attendance-profiler:v1:abc_DEF-123\n"), "abc_DEF-123")
        XCTAssertNil(QrPass.decode("abc"))
        XCTAssertNil(QrPass.decode("attendance-profiler:v1:has space"))
        XCTAssertNil(QrPass.encode("no/slash"))
    }

    func testTeamCodes() {
        let code = TeamCode.generate()
        XCTAssertEqual(TeamCode.normalize(code), code)
        XCTAssertEqual(TeamCode.normalize("abcde-fghjk"), "ABCDEFGHJK")
        XCTAssertNil(TeamCode.normalize("ABCDE-FGHI0"))
        XCTAssertEqual(TeamCode.display("ABCDEFGHJK"), "ABCDE-FGHJK")
        let decoded = TeamCode.decodeQr(TeamCode.qrPayload(eventId: "ev1", code: "ABCDEFGHJK"))
        XCTAssertEqual(decoded?.eventId, "ev1")
        XCTAssertEqual(decoded?.code, "ABCDEFGHJK")
        XCTAssertNil(TeamCode.decodeQr("attendance-profiler:team:v1:ev1"))
    }

    func testEventWindows() {
        let event = Event(id: "e", name: "E", startEpochDay: 100, endEpochDay: 102)
        XCTAssertTrue(event.teamsOpen(86))
        XCTAssertFalse(event.teamsOpen(87))
        XCTAssertFalse(event.checkInOpen(98))
        XCTAssertTrue(event.checkInOpen(99))
        XCTAssertTrue(event.checkInOpen(102))
        XCTAssertFalse(event.checkInOpen(103))
        XCTAssertTrue(event.isOn(101))
        XCTAssertTrue(event.isOver(103))
    }

    func testEpochDaysMatchAndroid() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        // 2026-12-27 is day 20814 (LocalDate.of(2026, 12, 27).toEpochDay()).
        let lateEvening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 23, minute: 30))!
        XCTAssertEqual(EpochDay.from(lateEvening, calendar: calendar), 20814)
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day, .hour], from: EpochDay.date(20814, calendar: calendar)),
                       DateComponents(year: 2026, month: 12, day: 27, hour: 0))
    }

    func testWording() {
        XCTAssertEqual(Format.greeting(hour: 8), "Good morning")
        XCTAssertEqual(Format.greeting(hour: 23), "Hello")
        let event = Event(id: "e", name: "E", startEpochDay: 100, endEpochDay: 102)
        XCTAssertEqual(Format.countdown(event, today: 99), "Tomorrow")
        XCTAssertEqual(Format.countdown(event, today: 101), "Happening now")
        XCTAssertEqual(Format.countdown(event, today: 90), "In 10 days")
        XCTAssertEqual(Format.countdown(event, today: 70), "In 4 weeks")
        XCTAssertEqual(Format.countdown(event, today: 103), "Ended")
        XCTAssertEqual(Format.percent(0.825), "83%")
        XCTAssertEqual(Role.parse("JUDGE"), .judge)
        XCTAssertEqual(Role.parse(nil), .participant)
        XCTAssertEqual(RegistrationStatus.parse("nonsense"), .pending)
    }
}
