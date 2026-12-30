import SwiftUI
import UsageCore

private extension Color {
    /// Supporting text. Brighter than `.secondary`, which fades out on glass.
    static let quiet = Color.white.opacity(0.8)
}

struct PanelView: View {
    /// Clear space around the glass, so its shadow isn't cut off at the window's edge.
    static let margin: CGFloat = 40

    @ObservedObject var model: Model
    @State private var newKey = ""
    @FocusState private var keyFocused: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { ctx in
            VStack(alignment: .leading, spacing: 20) {
                header(now: ctx.date)
                claude(now: ctx.date)
                Divider()
                openRouter
            }
            .padding(24)
        }
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        // Clear glass stays see-through; the heavy tint keeps the panel's own text readable.
        .glassEffect(.clear.tint(.black.opacity(0.85)), in: .rect(cornerRadius: 28))
        .padding(Self.margin)
    }

    private func header(now: Date) -> some View {
        HStack(spacing: 10) {
            Text("AI Usage").font(.headline)
            Spacer()
            if let at = model.snapshot.claudeAt {
                Text("Updated \(ago(at, now: now))").font(.caption).foregroundStyle(Color.quiet)
            }
            Button { model.refresh() } label: {
                ZStack {
                    Image(systemName: "arrow.clockwise").opacity(model.loading ? 0 : 1)
                    if model.loading { ProgressView().controlSize(.small) }
                }
                .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.quiet)
            .disabled(model.loading)
            .help("Refresh (⌘R)")
            .accessibilityLabel("Refresh")
        }
    }

    @ViewBuilder
    private func claude(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Claude").font(.subheadline.weight(.semibold)).foregroundStyle(Color.quiet)
            if let limits = model.snapshot.claude {
                ForEach(limits) { LimitRow(limit: $0, fetchedAt: model.snapshot.claudeAt ?? now, now: now) }
            } else if model.claudeError == nil {
                Text("Checking Claude Code…").foregroundStyle(Color.quiet)
            }
            if let e = model.claudeError { ErrorText(e) }
        }
    }

    private var openRouter: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("OpenRouter").font(.subheadline.weight(.semibold)).foregroundStyle(Color.quiet)
                Spacer()
                if model.hasKey && !model.editingKey {
                    Button("Change key") { startEditing() }
                        .buttonStyle(.plain).font(.caption).foregroundStyle(Color.quiet)
                }
            }
            if model.editingKey {
                keyEditor
            } else if !model.hasKey {
                HStack {
                    Text("Add a key to see your balance.").foregroundStyle(Color.quiet)
                    Spacer()
                    Button("Add key") { startEditing() }
                }
            } else if let c = model.snapshot.openRouter {
                HStack(alignment: .firstTextBaseline) {
                    Text(c.remaining, format: .currency(code: "USD"))
                        .font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text("left").foregroundStyle(Color.quiet)
                    Spacer()
                    Text("\(c.used.formatted(.currency(code: "USD"))) used of \(c.purchased.formatted(.currency(code: "USD")))")
                        .font(.caption).foregroundStyle(Color.quiet)
                }
                .accessibilityElement(children: .combine)
            } else if model.openRouterError == nil {
                Text("Checking balance…").foregroundStyle(Color.quiet)
            }
            if let e = model.openRouterError { ErrorText(e) }
        }
    }

    private var keyEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            SecureField("OpenRouter API key", text: $newKey)
                .textFieldStyle(.roundedBorder)
                .focused($keyFocused)
                .onSubmit(save)
            HStack {
                Link("Create a key", destination: URL(string: "https://openrouter.ai/settings/keys")!)
                    .font(.caption)
                Spacer()
                if model.hasKey { Button("Remove", role: .destructive) { model.removeKey() } }
                Button("Cancel") { model.editingKey = false }
                Button("Save", action: save)
                    .buttonStyle(.borderedProminent)
                    .disabled(newKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            Text("Stored in your Mac's Keychain.").font(.caption).foregroundStyle(Color.quiet)
        }
        .onAppear { keyFocused = true }
        .onDisappear { newKey = "" }
    }

    private func startEditing() { model.editingKey = true }
    private func save() { model.saveKey(newKey) }
}

private struct LimitRow: View {
    let limit: UsageLimit
    let fetchedAt: Date
    let now: Date

    private var hasReset: Bool { limit.resetsAt.map { $0 <= now } ?? false }
    private var color: Color {
        if hasReset { return .secondary }
        return limit.percentUsed >= 90 ? .red : limit.percentUsed >= 75 ? .orange : .accentColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(limit.label)
                Spacer()
                Text("\(Int(limit.percentUsed.rounded()))%")
                    .font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("used").font(.caption).foregroundStyle(Color.quiet)
            }
            bar
            HStack {
                Text(resetText)
                Spacer()
                if let pace { Text(pace).foregroundStyle(paceIsWarning ? Color.orange : .quiet) }
            }
            .font(.caption).foregroundStyle(Color.quiet)
        }
        .accessibilityElement(children: .combine)
    }

    private var bar: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.12)).frame(height: 8)
                Capsule().fill(color)
                    .frame(width: limit.percentUsed > 0 ? max(8, g.size.width * min(1, limit.percentUsed / 100)) : 0, height: 8)
                if let f = limit.elapsedFraction(at: now) {
                    RoundedRectangle(cornerRadius: 1).fill(.primary.opacity(0.65))
                        .frame(width: 2, height: 14)
                        .offset(x: g.size.width * f - 1)
                }
            }
            .frame(height: 8)
        }
        .frame(height: 8)
        .help("The tick marks how much of this window has gone by.")
        .accessibilityHidden(true)
    }

    private var resetText: String {
        guard let r = limit.resetsAt else { return "No reset time reported" }
        if hasReset { return "Has reset since the last update" }
        let when = Calendar.current.isDateInToday(r)
            ? r.formatted(date: .omitted, time: .shortened)
            : r.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return "Resets in \(duration(r.timeIntervalSince(now))) · \(when)"
    }

    private var projected: Date? { limit.projectedLimitDate(asOf: fetchedAt) }
    private var paceIsWarning: Bool { limit.percentUsed >= 100 || projected != nil }
    private var pace: String? {
        if hasReset { return nil }
        if limit.percentUsed >= 100 { return "Limit reached" }
        if let p = projected {
            let f = Calendar.current.isDateInToday(p)
                ? p.formatted(date: .omitted, time: .shortened)
                : p.formatted(.dateTime.weekday(.abbreviated).hour())
            return "At this pace, full by \(f)"
        }
        guard let e = limit.elapsedFraction(at: fetchedAt), e >= 0.05 else { return nil }
        return "Won't run out at this pace"
    }
}

private struct ErrorText: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.caption).foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private func duration(_ t: TimeInterval) -> String {
    let m = max(1, Int((t / 60).rounded(.up)))
    if m >= 1440 { return "\(m / 1440)d \(m % 1440 / 60)h" }
    return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
}

private func ago(_ d: Date, now: Date) -> String {
    let s = now.timeIntervalSince(d)
    return s < 60 ? "just now" : "\(duration(s - 59)) ago"
}
