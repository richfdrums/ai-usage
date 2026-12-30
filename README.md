# AI Usage

A small macOS panel that shows how close you are to your Claude limits and how much OpenRouter credit you have left. Open it from Alfred, Raycast or Spotlight, glance, and press Esc.

<img src="docs/screenshot.png" width="520" alt="The AI Usage panel, showing Claude session and weekly limits as bars and the remaining OpenRouter balance">

## What it shows

- **Claude subscription limits:** percent used and time until reset, for your current session and week. The tick on each bar marks how much of the window has gone by.
- **Pace:** whether you'll run out before the reset at your average rate so far, and roughly when.
- **OpenRouter credits (optional):** dollars left, used and purchased.

Your last known numbers appear immediately, then refresh. The app quits when you dismiss it, so nothing runs in the background.

## Requirements

- macOS 26 or later
- [Claude Code](https://claude.com/claude-code), signed in with a Claude subscription
- Xcode 26 or later, to build the app

## Install

```bash
git clone https://github.com/richfdrums/ai-usage.git
cd ai-usage
./build.sh --install
```

This builds the app and copies it to `~/Applications`, replacing any earlier version. Then open **AI Usage** from your launcher. If it isn't listed, check that your launcher searches `~/Applications`.

## Add OpenRouter

Click **Add key** in the panel and paste an [OpenRouter API key](https://openrouter.ai/settings/keys). A regular key works for a personal account. Organization accounts may need a management key.

## Shortcuts

| Key | Action |
|---|---|
| ⌘R | Refresh |
| Esc, ⌘W, or click away | Close |

While you're adding a key, the panel stays open when you click away, and Esc cancels the edit.

## Where the numbers come from

- **Claude:** the app runs `claude -p /usage` and reads the result. This uses no tokens, and the app never handles your Claude login.
- **OpenRouter:** the app calls OpenRouter's [credits endpoint](https://openrouter.ai/docs/api-reference/credits/get-credits). Your key is stored in the macOS Keychain and sent only to OpenRouter.

The last known numbers are saved in `~/Library/Application Support/AI Usage/last.json`.

## Troubleshooting

- **Claude limits show an error:** run `claude -p /usage` in a terminal. If it isn't signed in, run `claude` and sign in. If it prints your limits, a Claude Code update may have changed the wording, which is parsed in `Sources/UsageCore/ClaudeUsage.swift`.
- **macOS keeps asking for Keychain access:** this happens when the app is rebuilt without a signing certificate, because each build then looks like a new app. `build.sh` uses an Apple Development certificate if you have one, which you can create in Xcode under Settings → Accounts. Rebuild, delete the "AI Usage" item in Keychain Access, then add your key again.

## Development

```bash
swift test    # run the tests
./build.sh    # build to .build/AI Usage.app without installing
```

The icon is drawn by `icon/make-icon.swift`.

## License

[MIT](LICENSE)

---

This is an unofficial project, not affiliated with Anthropic or OpenRouter.
