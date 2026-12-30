import Foundation
import Security

/// Last known numbers, shown immediately on launch. Never holds the API key.
public struct Snapshot: Codable, Equatable, Sendable {
    public var claude: [UsageLimit]?
    public var claudeAt: Date?
    public var openRouter: OpenRouterCredits?
    public var openRouterAt: Date?
    public init() {}
}

public enum Store {
    static func directory() throws -> URL {
        let d = URL.applicationSupportDirectory.appending(path: "AI Usage", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    public static func load() -> Snapshot {
        guard let f = try? directory().appending(path: "last.json"),
              let d = try? Data(contentsOf: f),
              let s = try? JSONDecoder().decode(Snapshot.self, from: d) else { return Snapshot() }
        return s
    }

    public static func save(_ s: Snapshot) {
        guard let f = try? directory().appending(path: "last.json"),
              let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: f, options: .atomic)
    }
}

/// The OpenRouter key, in the login Keychain.
public enum KeyStore {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "AI Usage",
        kSecAttrAccount as String: "OpenRouter API key",
    ]

    public static func read() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    /// Whether a key is saved, without reading it.
    public static var exists: Bool {
        SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess
    }

    public static func write(_ key: String) throws {
        let data = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, data as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(data) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw UsageError.message("Couldn't save the key to the Keychain (\(status)).")
        }
    }

    /// macOS may refuse this if a different build saved the key.
    public static func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw UsageError.message("macOS didn't let this build remove the key. Delete \u{201C}AI Usage\u{201D} in Keychain Access.")
        }
    }
}
