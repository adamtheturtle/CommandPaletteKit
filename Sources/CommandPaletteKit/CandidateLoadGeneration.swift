//
//  CandidateLoadGeneration.swift
//  CommandPaletteKit
//

import Foundation

/// Identifies the one async candidate request that may update a palette's state.
struct CandidateLoadGeneration {
    private enum Phase {
        case idle
        case awaitingProvider
        case debouncing(UInt64, showIndicator: Bool)
        case fetching(UInt64)
    }

    private var phase = Phase.idle
    private var generation: UInt64 = 0

    var isLoading: Bool {
        switch phase {
        case .awaitingProvider, .fetching: true
        case let .debouncing(_, showIndicator): showIndicator
        case .idle: false
        }
    }

    mutating func awaitProvider() {
        guard case .idle = phase else { return }
        phase = .awaitingProvider
    }

    mutating func beginDebounce() -> UInt64 {
        let showIndicator = isLoading
        generation &+= 1
        phase = .debouncing(generation, showIndicator: showIndicator)
        return generation
    }

    func acceptsDebounce(_ token: UInt64) -> Bool {
        guard case let .debouncing(current, _) = phase else { return false }
        return token == current
    }

    mutating func finish(_ token: UInt64) {
        guard accepts(token) else { return }
        phase = .idle
    }
    private var lastLoadStartTime: Date = .distantPast

    /// Minimum spacing between provider invocations so rapid re-presentations do not start
    /// overlapping loads.
    static let minimumLoadInterval: TimeInterval = 0.05

    mutating func begin() -> UInt64 {
        generation &+= 1
        phase = .fetching(generation)
        return generation
    }

    mutating func invalidate() {
        generation &+= 1
        phase = .idle
        // Keep `lastLoadStartTime` so a disappear/re-appear inside the minimum interval
        // still rate-limits a new provider. The generation bump alone rejects stale results.
    }

    mutating func markLoadStarted(at time: Date = Date()) {
        lastLoadStartTime = time
    }

    func shouldStartLoad(at time: Date = Date()) -> Bool {
        time.timeIntervalSince(lastLoadStartTime) >= Self.minimumLoadInterval
    }

    /// Seconds to wait before another provider may start after the last load began.
    func delayUntilNextLoadAllowed(at time: Date = Date()) -> TimeInterval {
        max(0, Self.minimumLoadInterval - time.timeIntervalSince(lastLoadStartTime))
    }

    func accepts(_ token: UInt64, isCancelled: Bool = false) -> Bool {
        guard case let .fetching(current) = phase else { return false }
        return !isCancelled && token == current
    }
}
