import SwiftUI
import AttendanceCore

/// Chooses between the sign-in screens and the signed-in app.
struct RootView: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        Group {
            switch session.state {
            case .loading:
                LoadingView().appScreen()
            case .notConfigured:
                NotConfiguredView()
            case .signedOut:
                AuthView()
            case .needsProfile(let user):
                if session.signingUp { LoadingView().appScreen() } else { FinishSetupView(user: user) }
            case .failed(let message):
                ProfileFailedView(message: message)
            case .signedIn(let me):
                // A new identity per account and role, so nothing from the last one lingers.
                MainTabs(me: me).id(me.uid + me.role.rawValue)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session.state)
    }
}

/// Every screen that can be pushed onto a tab's navigation stack.
enum Route: Hashable {
    case event(String)
    /// nil creates a new event.
    case eventEditor(eventId: String?)
    case applications(eventId: String)
    case person(uid: String)
    /// The signed-in participant's team and project for an event.
    case team(eventId: String)
    /// Organizers: judges, leaderboard and publishing for an event. Judges: their assigned projects.
    case eventProjects(eventId: String)
    /// One project: scoring for its judges, details and scores for organizers.
    case project(eventId: String, projectId: String)
    case results(eventId: String)
}

enum AppTab: Hashable {
    case home, events, people, projects
}

/// Lets any screen switch tabs, for shortcuts such as "See everyone".
final class TabSelection: ObservableObject {
    @Published var tab: AppTab = .home
}

/// The tab bar. Each role sees only the tabs it can use.
struct MainTabs: View {
    let me: UserProfile
    @StateObject private var selection = TabSelection()

    private var projectsTitle: String {
        switch me.role {
        case .participant: return "My projects"
        case .judge: return "Judging"
        default: return "Projects"
        }
    }

    var body: some View {
        TabView(selection: $selection.tab) {
            tab { HomeView(me: me) }
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(AppTab.home)
            tab { EventsView(me: me) }
                .tabItem { Label("Events", systemImage: "calendar") }
                .tag(AppTab.events)
            if me.role.canSeeEveryone {
                tab { PeopleView(me: me) }
                    .tabItem { Label("People", systemImage: "person.2.fill") }
                    .tag(AppTab.people)
            }
            if me.role != .volunteer {
                tab { ProjectsView(me: me) }
                    .tabItem { Label(projectsTitle, systemImage: "star.fill") }
                    .tag(AppTab.projects)
            }
        }
        .environmentObject(selection)
    }

    /// A tab's own navigation stack, which knows how to open every route.
    private func tab<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            content()
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                }
        }
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .event(let eventId): EventDetailView(eventId: eventId, me: me)
        case .eventEditor(let eventId): EventEditorView(eventId: eventId, me: me)
        case .applications(let eventId): ApplicationsView(eventId: eventId, me: me)
        case .person(let uid): PersonView(uid: uid, me: me)
        case .team(let eventId): TeamView(eventId: eventId, me: me)
        case .eventProjects(let eventId): EventProjectsView(eventId: eventId, me: me)
        case .project(let eventId, let projectId): ProjectDetailView(eventId: eventId, projectId: projectId, me: me)
        case .results(let eventId): ResultsView(eventId: eventId, me: me)
        }
    }
}
