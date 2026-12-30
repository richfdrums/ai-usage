import SwiftUI
import UsageCore

@MainActor
final class Model: ObservableObject {
    @Published var snapshot = Store.load()
    @Published var claudeError: String?
    @Published var openRouterError: String?
    @Published var loadingClaude = false
    @Published var loadingOpenRouter = false
    @Published var hasKey = KeyStore.exists
    @Published var editingKey = false

    var loading: Bool { loadingClaude || loadingOpenRouter }

    func refresh() {
        refreshClaude()
        refreshOpenRouter()
    }

    private func refreshClaude() {
        guard !loadingClaude else { return }
        loadingClaude = true
        Task {
            do {
                snapshot.claude = try await ClaudeCLI.fetch()
                snapshot.claudeAt = Date()
                claudeError = nil
                Store.save(snapshot)
            } catch { claudeError = error.localizedDescription }
            loadingClaude = false
        }
    }

    private func refreshOpenRouter() {
        guard hasKey, !loadingOpenRouter else { return }
        loadingOpenRouter = true
        Task {
            do {
                // Off the main thread: macOS may show a Keychain prompt here.
                guard let key = await Task.detached(operation: { KeyStore.read() }).value else {
                    throw UsageError.message("Couldn't read the key from the Keychain.")
                }
                snapshot.openRouter = try await OpenRouter.fetch(key: key)
                snapshot.openRouterAt = Date()
                openRouterError = nil
                Store.save(snapshot)
            } catch { openRouterError = error.localizedDescription }
            loadingOpenRouter = false
        }
    }

    func saveKey(_ raw: String) {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        do {
            try KeyStore.write(key)
            hasKey = true
            editingKey = false
            clearOpenRouter()
            refreshOpenRouter()
        } catch { openRouterError = error.localizedDescription }
    }

    func removeKey() {
        do {
            try KeyStore.delete()
            hasKey = false
            editingKey = false
            clearOpenRouter()
        } catch { openRouterError = error.localizedDescription }
    }

    private func clearOpenRouter() {
        snapshot.openRouter = nil
        snapshot.openRouterAt = nil
        openRouterError = nil
        Store.save(snapshot)
    }
}
