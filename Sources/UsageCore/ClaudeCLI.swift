import Foundation

/// Gets subscription limits from the installed Claude Code CLI.
/// `/usage` is handled locally by the CLI, so this spends no tokens.
public enum ClaudeCLI {
    static var searchDirs: [String] {
        let home = NSHomeDirectory()
        return ["/opt/homebrew/bin", "\(home)/.local/bin", "/usr/local/bin", "\(home)/.claude/local"]
    }

    public static func fetch() async throws -> [UsageLimit] {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                cont.resume(with: Result { try ClaudeUsageParser.parse(json: try run()) })
            }
        }
    }

    static func run(timeout: TimeInterval = 20) throws -> Data {
        guard let dir = searchDirs.first(where: { FileManager.default.isExecutableFile(atPath: "\($0)/claude") }) else {
            throw UsageError.message("Couldn't find the `claude` command.")
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "\(dir)/claude")
        // Safe mode: no hooks, plugins or MCP servers start just to read usage.
        p.arguments = ["-p", "/usage", "--output-format", "json", "--no-session-persistence", "--safe-mode"]
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = (searchDirs + ["/usr/bin", "/bin"]).joined(separator: ":")
        // An API key would switch the CLI away from the subscription.
        env["ANTHROPIC_API_KEY"] = nil
        p.environment = env
        p.currentDirectoryURL = try Store.directory()
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        try p.run()

        let killer = DispatchWorkItem { p.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        if p.terminationReason == .uncaughtSignal {
            throw UsageError.message("Claude Code took too long to answer.")
        }
        return data
    }
}
