//
//  CommandPaletteView+CandidateLoading.swift
//  CommandPaletteKit
//

import SwiftUI

extension CommandPaletteView {
    func beginCandidateLoad() -> UInt64 {
        var generation = candidateLoadGeneration
        let token = generation.begin()
        candidateLoadGeneration = generation
        candidateLoadGeneration.markLoadStarted()
        return token
    }

    func invalidateCandidateLoads() {
        candidateLoadGeneration.invalidate()
    }

    func loadAsyncQueryCandidates(
        debounceNanoseconds: UInt64,
        provider: @MainActor (String) async -> [PaletteResult]
    ) async {
        guard !Task.isCancelled else { return }
        let debounce = candidateLoadGeneration.beginDebounce()
        if PaletteCandidateQueryReload.shouldDelay(
            beforeReloadDebounceNanoseconds: debounceNanoseconds
        ) {
            do {
                try await Task.sleep(nanoseconds: debounceNanoseconds)
            } catch {
                return
            }
        }

        guard !Task.isCancelled, candidateLoadGeneration.acceptsDebounce(debounce) else { return }

        // Query-driven reloads bypass the appear rate-limit so each settled query can
        // fetch; generation tokens still drop superseded in-flight results.
        let generation = beginCandidateLoad()
        let loadedCandidates = await provider(query)
        guard candidateLoadGeneration.accepts(
            generation,
            isCancelled: Task.isCancelled
        ) else { return }

        candidates = loadedCandidates
        refreshResultSnapshot(candidates: loadedCandidates)
        candidateLoadGeneration.finish(generation)
    }
}
