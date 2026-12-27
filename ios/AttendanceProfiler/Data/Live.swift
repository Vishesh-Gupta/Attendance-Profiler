import Foundation
import Combine

/// Keeps a listener alive; cancelling (or letting go of it) stops the listener.
final class Subscription {
    private var onCancel: (() -> Void)?
    init(_ onCancel: @escaping () -> Void) { self.onCancel = onCancel }
    func cancel() { onCancel?(); onCancel = nil }
    deinit { cancel() }
}

/// A value that stays up to date with the backend for as long as a screen holds on to it.
///
///     @StateObject private var events: Live<[Event]>
///     init(...) { _events = StateObject(wrappedValue: repository.liveEvents()) }
///
/// `value` is nil until the first answer arrives, which is how screens know to show a spinner.
@MainActor
final class Live<Value>: ObservableObject {
    @Published private(set) var value: Value?
    private var subscription: Subscription?

    /// `subscribe` starts listening and calls its argument with each new value, on the main thread.
    init(_ subscribe: (@escaping (Value) -> Void) -> Subscription) {
        subscription = subscribe { [weak self] newValue in self?.value = newValue }
    }

    /// A fixed value, for roles that aren't allowed to load the real thing.
    init(constant: Value) { value = constant }

    var loaded: Bool { value != nil }
}

extension Live {
    /// The value, or `fallback` while loading.
    func or(_ fallback: Value) -> Value { value ?? fallback }

    /// For something that may legitimately not exist (a deleted event, no team yet): the thing
    /// itself once loaded, or nil.
    func present<Wrapped>() -> Wrapped? where Value == Wrapped? { value ?? nil }
}
