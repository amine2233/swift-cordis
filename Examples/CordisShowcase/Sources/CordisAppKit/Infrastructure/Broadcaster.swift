import Cordis
import Foundation

/// Holds a value and replays it, then every change, to any number of `AsyncStream` consumers:
/// the bridge from services on `CordisActor` to view models on the main actor.
@CordisActor
public final class Broadcaster<Value: Sendable> {
    private var continuations: [UUID: AsyncStream<Value>.Continuation] = [:]
    private var isFinished = false
    /// The latest value.
    public private(set) var value: Value

    /// Creates a broadcaster holding `value`.
    public init(_ value: Value) {
        self.value = value
    }

    var subscriberCount: Int {
        continuations.count
    }

    /// Replaces the value and publishes it.
    public func send(_ newValue: Value) {
        value = newValue
        for continuation in continuations.values {
            continuation.yield(newValue)
        }
    }

    /// The current value followed by every later one.
    public func subscribe() -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self)
        continuation.yield(value)
        guard !isFinished else {
            continuation.finish()
            return stream
        }

        let id = UUID()
        continuations[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @CordisActor [weak self] in self?.continuations[id] = nil }
        }
        return stream
    }

    /// Ends every stream.
    public func finish() {
        isFinished = true
        for continuation in continuations.values {
            continuation.finish()
        }
        continuations.removeAll()
    }
}
