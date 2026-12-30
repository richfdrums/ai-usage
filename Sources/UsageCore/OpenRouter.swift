import Foundation

public struct OpenRouterCredits: Codable, Equatable, Sendable {
    public var purchased: Double
    public var used: Double
    public var remaining: Double { purchased - used }

    public init(purchased: Double, used: Double) {
        self.purchased = purchased
        self.used = used
    }
}

public enum OpenRouter {
    public static func fetch(key: String) async throws -> OpenRouterCredits {
        var req = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/credits")!, timeoutInterval: 15)
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession(configuration: .ephemeral).data(for: req)
        return try parse(data, status: (resp as? HTTPURLResponse)?.statusCode ?? 0)
    }

    static func parse(_ data: Data, status: Int) throws -> OpenRouterCredits {
        switch status {
        case 200: break
        case 401: throw UsageError.message("OpenRouter rejected this key.")
        case 403: throw UsageError.message("This key can't read credits. Organization accounts may need a management key.")
        case 429: throw UsageError.message("OpenRouter is rate limiting. Try again shortly.")
        default: throw UsageError.message("OpenRouter returned an error (\(status)).")
        }
        struct Body: Decodable {
            struct D: Decodable { var total_credits: Double; var total_usage: Double }
            var data: D
        }
        guard let b = try? JSONDecoder().decode(Body.self, from: data) else {
            throw UsageError.message("OpenRouter returned data this app doesn't understand.")
        }
        return OpenRouterCredits(purchased: b.data.total_credits, used: b.data.total_usage)
    }
}
