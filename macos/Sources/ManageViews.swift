import SwiftUI

// MARK: - Chat library

struct ChatsView: View {
    @Environment(AppModel.self) private var model
    @State private var chats: [ChatSummary] = []
    @State private var total = 0
    @State private var app = ""
    @State private var search = ""
    @State private var error: Error?

    var body: some View {
        @Bindable var model = model
        HSplitView {
            VStack(spacing: 0) {
                VStack(spacing: 8) {
                    TextField("Find a chat by name or id…", text: $search).textFieldStyle(.roundedBorder)
                    HStack {
                        Picker("", selection: $app) { Text("Both apps").tag(""); Text("Claude").tag("claude"); Text("ChatGPT").tag("codex") }.pickerStyle(.segmented).labelsHidden()
                        Text("\(total)").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(10)
                Divider()
                if let error { ErrorBanner(error: error).padding(8) }
                List(chats, selection: $model.selectedChat) { c in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Pill(text: c.app == "claude" ? "Claude" : "ChatGPT", color: Palette.app(c.app))
                            Spacer()
                            Text("\(Fmt.ago(c.updatedAt)) · \(Fmt.bytes(c.size))").font(.caption).foregroundStyle(.secondary)
                        }
                        Text(c.title).font(.callout.weight(.semibold)).lineLimit(2)
                        if let cwd = c.cwd { Text(cwd).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                    }.padding(.vertical, 4).tag(c.key)
                }
            }
            .frame(minWidth: 300, idealWidth: 360, maxWidth: 460)
            Group {
                if let key = model.selectedChat, let i = key.firstIndex(of: ":") {
                    ChatReader(app: String(key[..<i]), id: String(key[key.index(after: i)...]))
                } else {
                    EmptyStateView(icon: "books.vertical", title: "Read any local chat", message: "Every Claude Code session and ChatGPT/Codex thread on this Mac, read-only.")
                }
            }.frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: "\(app)|\(search)") {
            try? await Task.sleep(nanoseconds: 250_000_000)
            let q = search.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            do {
                let r: ChatsResponse = try await model.broker.get("/api/chats?limit=200&app=\(app)&q=\(q)", timeout: 60)
                chats = r.chats
                total = r.total
                error = nil
            } catch { self.error = error }
        }
    }
}

struct ChatReader: View {
    let app: String
    let id: String
    @Environment(AppModel.self) private var model
    @State private var pages: [ChatPage] = []
    @State private var tools = false
    @State private var loading = false
    @State private var error: Error?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Pill(text: app == "claude" ? "Claude Code session" : "ChatGPT thread", color: Palette.app(app))
                    Text(id).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                    Spacer()
                    Toggle("Show tool steps", isOn: $tools).toggleStyle(.checkbox)
                }
                Text(pages.last?.title ?? " ").font(.title3.weight(.semibold))
                if let p = pages.last, let cwd = p.cwd { Label("\(cwd) · \(p.total) messages", systemImage: "folder").font(.caption).foregroundStyle(.secondary) }
                ForEach(pages.last?.notes ?? [], id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
            }.padding(16)
            Divider()
            if let error { ErrorBanner(error: error) { Task { await load(nil) } }.padding(10) }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if let c = pages.first?.nextCursor {
                        Button { Task { await load(c) } } label: { Label("Load older messages (\(pages.first?.start ?? 0) more)", systemImage: "arrow.up") }
                            .frame(maxWidth: .infinity).disabled(loading)
                    }
                    ForEach(Array(pages.flatMap(\.messages).enumerated()), id: \.offset) { _, m in
                        if m.role == "tool" {
                            Label(m.text, systemImage: "terminal").font(.caption.monospaced()).foregroundStyle(.secondary).padding(.leading, 46)
                        } else {
                            HStack(alignment: .top, spacing: 10) {
                                if m.role == "user" { Spacer(minLength: 60) } else { Avatar(app: app) }
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(m.role == "user" ? (m.text.hasPrefix("CLAUDE:") || m.text.hasPrefix("CHATGPT:") ? "Bridge message" : "User") : Fmt.appName(app)).font(.callout.weight(.semibold))
                                        if let ts = m.ts { Text(Fmt.dateTime(ts)).font(.caption).foregroundStyle(.secondary) }
                                        if m.cut == true { Pill(text: "cut at 25k chars", color: Palette.warning) }
                                    }
                                    MarkdownText(text: m.text)
                                }
                                .padding(12)
                                .frame(maxWidth: 860, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14).fill(m.role == "user" ? Palette.brand.opacity(0.08) : Color(nsColor: .controlBackgroundColor)))
                                if m.role == "user" { Avatar(app: nil) } else { Spacer(minLength: 60) }
                            }
                        }
                    }
                    if loading && pages.isEmpty { ProgressView().frame(maxWidth: .infinity) }
                }.padding(20)
            }.background(Color(nsColor: .windowBackgroundColor))
        }
        .task(id: "\(app):\(id):\(tools)") { pages = []; await load(nil) }
    }

    func load(_ cursor: String?) async {
        loading = true
        defer { loading = false }
        let enc = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        do {
            let p: ChatPage = try await model.broker.get("/api/chats/\(app)/\(enc)?\(cursor.map { "cursor=\($0)&" } ?? "")\(tools ? "tools=1" : "")", timeout: 60)
            if cursor != nil { pages.insert(p, at: 0) } else { pages = [p] }
            error = nil
        } catch { self.error = error }
    }
}

// MARK: - Clients & install

struct ClientsView: View {
    @Environment(AppModel.self) private var model
    @State private var status: InstallStatus?
    @State private var clients: [ClientInfo] = []
    @State private var error: Error?
    @State private var busy: String?
    @State private var result: InstallResult?
    @State private var confirm: ConfirmAction?

    static let desc: [String: String] = [
        "claude": "MCP server (user scope), 7 hooks and the tool permission, for Claude Desktop's Code tab and the Claude Code CLI.",
        "codex": "MCP server in ~/.codex/config.toml and 3 hooks in ~/.codex/hooks.json, for ChatGPT Desktop and the Codex CLI.",
        "service": "Keeps the broker running in the background and restarts it if it stops.",
        "menubar": "This app, in ~/Applications: the window you're looking at plus the menu-bar icon. Starts at login.",
    ]
    static let icon: [String: String] = ["claude": "asterisk", "codex": "circle.hexagongrid", "service": "bolt.fill", "menubar": "macwindow"]

    var body: some View {
        PageScroll {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Install BlueAIBridge into each app, see what is detected on this Mac, and every chat that has used the bridge.").foregroundStyle(.secondary)
                }
                Spacer()
                if let busy { ProgressView().controlSize(.small); Text(busy).font(.caption) }
                Button("Uninstall all", systemImage: "trash", role: .destructive) { ask("uninstall", "all", "Uninstall everything") }
                Button("Install all", systemImage: "square.and.arrow.down") { ask("install", "all", "Install everything") }.buttonStyle(.borderedProminent)
            }
            if let error { ErrorBanner(error: error) { Task { await load() } } }
            if let s = status {
                let ok = s.runtime.installed && s.runtime.upToDate
                HStack {
                    Image(systemName: ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill").foregroundStyle(ok ? Palette.good : Palette.warning)
                    Text("Runtime \(s.runtime.installed ? "v\(s.runtime.version ?? "?")" : "not installed")").fontWeight(.semibold)
                    Text(s.runtime.path).font(.caption.monospaced()).foregroundStyle(.secondary)
                    if s.runtime.installed && !s.runtime.upToDate { Text("· this build is v\(s.version)").font(.caption) }
                    Spacer()
                    Button(s.runtime.installed ? "Reinstall" : "Install") { ask("install", "runtime", "Update the runtime") }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill((ok ? Palette.good : Palette.warning).opacity(0.08)))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    ForEach(s.targets) { t in targetCard(t) }
                }
            }
            if let r = result {
                Card("Last \(r.action)", subtitle: r.backupDir.map { "Backups: \($0)" }) {
                    Button("Dismiss") { result = nil }.buttonStyle(.link)
                } content: {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(r.steps, id: \.self) { st in
                            Label { Text("**\(st.target)** — \(st.message)").textSelection(.enabled) } icon: {
                                Image(systemName: st.ok ? "checkmark.circle.fill" : "xmark.octagon.fill").foregroundStyle(st.ok ? Palette.good : Palette.critical)
                            }.font(.callout)
                        }
                    }
                }
            }
            Card("Chats seen by the bridge", subtitle: "Every Claude session and ChatGPT thread that used BlueAIBridge", padded: false) {
                if clients.isEmpty { EmptyStateView(icon: "person.2", title: "No chats yet", message: "Chats show up the first time they use a BlueAIBridge tool.").padding() }
                else {
                    Table(clients) {
                        TableColumn("Chat") { c in HStack { AppBadge(endpoint: c.endpoint, showId: true); if let t = c.title { Text(t).lineLimit(1) } } }.width(min: 200, ideal: 300)
                        TableColumn("Model") { c in Text(Fmt.modelLabel(c.model, c.effort) ?? "—").font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1) }.width(min: 90, ideal: 150)
                        TableColumn("Where") { c in Pill(text: c.surface, filled: false) }.width(70)
                        TableColumn("Folder") { c in Text(c.cwd ?? "—").font(.caption.monospaced()).lineLimit(1).truncationMode(.middle) }
                        TableColumn("Listening") { c in
                            if let l = c.listening { Pill(text: l ? "listening" : "not open", icon: l ? "dot.radiowaves.left.and.right" : nil, color: l ? Palette.good : .secondary) } else { Text("n/a").foregroundStyle(.secondary) }
                        }.width(90)
                        TableColumn("Last seen") { c in Text(Fmt.ago(c.lastSeen)).foregroundStyle(.secondary) }.width(100)
                        TableColumn("") { c in Button("Read chat") { model.open(.chats, chat: c.endpoint.key) }.buttonStyle(.link) }.width(70)
                    }
                    .frame(minHeight: 260)
                }
            }
        }
        .reload(on: "clients", model) { await load() }
        .confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), presenting: confirm) { c in
            Button(c.button, role: c.destructive ? .destructive : nil) { Task { await c.run() } }
        } message: { c in Text(c.message) }
    }

    func load() async {
        do {
            async let s: InstallStatus = model.broker.get("/api/install")
            async let c: ClientsResponse = model.broker.get("/api/clients")
            status = try await s
            clients = try await c.clients
            error = nil
        } catch { self.error = error }
    }

    func ask(_ action: String, _ target: String, _ label: String) {
        let msg = action == "uninstall"
            ? "This removes BlueAIBridge from \(target == "all" ? "every app, the background service and this app" : target). Every changed file is backed up first to ~/.blueaibridge/backups; your history stays.\(target == "all" || target == "service" ? " This window loses its connection once the background service stops." : "")"
            : "This changes your app configuration for \(target == "all" ? "Claude Code, ChatGPT/Codex, the background service and this app" : target). Every file is backed up first. Restart Claude Desktop and ChatGPT Desktop afterwards; ChatGPT asks you to trust the new hooks once."
        confirm = ConfirmAction(title: "\(label)?", message: msg, button: label, destructive: action == "uninstall") {
            busy = "\(action == "install" ? "Installing" : "Uninstalling") \(target)…"
            defer { busy = nil }
            do {
                let r: InstallResult = try await model.broker.post("/api/install", ["target": target, "action": action])
                result = r
                model.notify(r.ok ? "\(label) done" : "\(label) finished with problems", r.ok && action == "install" ? "Restart Claude Desktop and ChatGPT Desktop to load it." : nil, error: !r.ok)
                await load()
            } catch { model.notify("\(label) failed", error.localizedDescription, error: true) }
        }
    }

    func targetCard(_ t: InstallTarget) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(t.id == "claude" ? Palette.claude : t.id == "codex" ? Palette.gpt : t.id == "service" ? Palette.brand : Color.gray)
                    .frame(width: 40, height: 40)
                    .overlay(Image(systemName: Self.icon[t.id] ?? "app").foregroundStyle(.white).font(.system(size: 17, weight: .bold)))
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(t.name).font(.headline)
                        if t.installed { Pill(text: "Installed", icon: "checkmark", color: Palette.good) }
                        else if t.partial { Pill(text: "Partly installed", icon: "exclamationmark", color: Palette.warning) }
                        else { Pill(text: "Not installed") }
                    }
                    Text(Self.desc[t.id] ?? "").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            ForEach(t.clients) { c in
                HStack {
                    Circle().fill(c.detected ? Palette.good : Color.secondary.opacity(0.4)).frame(width: 7, height: 7)
                    Text(c.name).font(.callout)
                    Spacer()
                    Text(c.detected ? "detected" : "not found on this Mac").font(.caption).foregroundStyle(.secondary)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.04)))
                .help(c.path ?? "")
            }
            let details = t.details.filter { !["plist", "app"].contains($0.key) }.sorted { $0.key < $1.key }
            if !details.isEmpty {
                HStack { ForEach(details, id: \.key) { k, v in Pill(text: "\(k): \(v)", color: v.bool == false ? Palette.warning : .secondary, filled: false) } }
            }
            HStack {
                Spacer()
                if t.installed || t.partial { Button("Uninstall", systemImage: "trash", role: .destructive) { ask("uninstall", t.id, "Uninstall \(t.name)") } }
                Button(t.installed ? "Reinstall" : "Install", systemImage: "square.and.arrow.down") { ask("install", t.id, "\(t.installed ? "Reinstall" : "Install") \(t.name)") }
                    .buttonStyle(.borderedProminent)
            }.disabled(busy != nil)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(nsColor: .separatorColor).opacity(0.6)))
    }
}

// MARK: - Health

struct HealthView: View {
    @Environment(AppModel.self) private var model
    @State private var result: DoctorResult?
    @State private var loading = false
    @State private var error: Error?

    var body: some View {
        PageScroll {
            HStack {
                Text("Every piece BlueAIBridge relies on, checked live, with a fix for each problem. Nothing is changed by a check.").foregroundStyle(.secondary)
                Spacer()
                Button { Task { await run() } } label: { Label("Run checks again", systemImage: "arrow.clockwise") }.disabled(loading)
            }
            if let error { ErrorBanner(error: error) { Task { await run() } } }
            HStack(spacing: 12) {
                KPI(label: "Overall", value: result.map { $0.ok ? "Healthy" : "Needs attention" } ?? (loading ? "Checking…" : "—"), icon: "stethoscope", valueColor: result.map { $0.ok ? Palette.good : Palette.critical } ?? .primary)
                KPI(label: "Passing", value: "\(result?.summary["ok"] ?? 0)", icon: "checkmark.circle")
                KPI(label: "Warnings", value: "\(result?.summary["warn"] ?? 0)", icon: "exclamationmark.triangle")
                KPI(label: "Problems", value: "\(result?.summary["fail"] ?? 0)", icon: "xmark.octagon")
            }
            ForEach(groups, id: \.0) { group, checks in
                Card(group, padded: false) {
                    let ok = checks.filter { $0.status == "ok" }.count
                    Pill(text: "\(ok)/\(checks.count) ok", color: checks.contains { $0.status == "fail" } ? Palette.critical : checks.contains { $0.status == "warn" } ? Palette.warning : Palette.good)
                } content: {
                    VStack(spacing: 0) {
                        ForEach(checks, id: \.self) { c in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: c.status == "ok" ? "checkmark.circle.fill" : c.status == "warn" ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                                    .foregroundStyle(c.status == "ok" ? Palette.good : c.status == "warn" ? Palette.warning : Palette.critical)
                                Text(c.name).fontWeight(.semibold).frame(width: 190, alignment: .leading)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(c.detail).textSelection(.enabled)
                                    if let f = c.fix { Text("→ \(f)").font(.caption).foregroundStyle(.secondary) }
                                }
                                Spacer()
                            }
                            .font(.callout)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            Divider()
                        }
                    }
                }
            }
        }
        .task { await run() }
    }

    var groups: [(String, [Check])] {
        var order: [String] = []
        var map: [String: [Check]] = [:]
        for c in result?.checks ?? [] {
            if map[c.group] == nil { order.append(c.group) }
            map[c.group, default: []].append(c)
        }
        return order.map { ($0, map[$0]!) }
    }

    func run() async {
        loading = true
        defer { loading = false }
        do { result = try await model.broker.get("/api/doctor", timeout: 90); error = nil } catch { self.error = error }
    }
}

// MARK: - Settings

struct SettingsPage: View {
    @Environment(AppModel.self) private var model
    @State private var saved: BridgeConfig?
    @State private var draft: BridgeConfig?
    @State private var file = ""
    @State private var rules = ""
    @State private var savedRules = ""
    @State private var rulesFile = ""
    @State private var error: Error?
    @State private var confirmPrune = false
    @State private var catalog: ModelCatalog?

    var body: some View {
        PageScroll {
            HStack {
                Text("Stored in \(file)").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Discard") { draft = saved }.disabled(draft == saved)
                Button("Save changes", systemImage: "checkmark") { Task { await save() } }.buttonStyle(.borderedProminent).disabled(draft == saved)
            }
            if let error { ErrorBanner(error: error) { Task { await load() } } }
            if draft != nil {
                Card("Behaviour") { form }
            }
            Card("Your rules", subtitle: "Standing instructions every linked chat receives from your own file (never from the other agent). Up to 8,000 characters.") {
                Button("Save rules") { Task { await saveRules() } }.disabled(rules == savedRules)
            } content: {
                VStack(alignment: .leading, spacing: 6) {
                    TextEditor(text: $rules).font(.system(.callout, design: .monospaced)).frame(minHeight: 150)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor)))
                    HStack { Text(rulesFile).font(.caption.monospaced()).foregroundStyle(.secondary); Spacer(); Text("\(rules.count) / 8000").font(.caption.monospacedDigit()).foregroundStyle(rules.count > 8000 ? Palette.critical : .secondary) }
                }
            }
            Card("Maintenance") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Delete old history now").fontWeight(.semibold)
                        Text("Removes closed conversations and events older than \(draft?.retentionDays ?? 30) days. This also runs automatically every 6 hours.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Prune now", role: .destructive) { confirmPrune = true }
                }
                Divider().padding(.vertical, 8)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Web dashboard").fontWeight(.semibold)
                        Text("The same dashboard in your browser (used on Windows and Linux).").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Open in browser", systemImage: "safari") { model.broker.openWebDashboard() }
                }
            }
        }
        .task { await load() }
        .confirmationDialog("Delete old history?", isPresented: $confirmPrune) {
            Button("Delete", role: .destructive) {
                Task {
                    do {
                        let r: PruneResult = try await model.broker.post("/api/maintenance/prune")
                        model.notify("History pruned", "\(r.links) conversations and \(r.events) events removed.")
                    } catch { model.notify("Prune failed", error.localizedDescription, error: true) }
                }
            }
        } message: { Text("Closed conversations and events older than \(draft?.retentionDays ?? 30) days are deleted permanently.") }
    }

    @ViewBuilder var form: some View {
        let b = Binding(get: { draft! }, set: { draft = $0 })
        VStack(alignment: .leading, spacing: 4) {
            field("Default delivery", "Visible puts messages into the other app's chat window; headless runs its CLI in the background and returns the answer. Auto uses visible when the app is installed.") {
                Picker("", selection: b.delivery) { Text("Auto").tag("auto"); Text("Visible").tag("visible"); Text("Headless").tag("headless") }.pickerStyle(.segmented).labelsHidden().frame(width: 260)
            }
            field("Auto mode reviews", "Key moments: the agent asks at the moments that matter, checked at the end of each turn. Every turn: each turn goes to the reviewer automatically.") {
                Picker("", selection: b.autoReviews) { Text("Key moments").tag("key-moments"); Text("Every turn").tag("every-turn") }.pickerStyle(.segmented).labelsHidden().frame(width: 260)
            }
            field("When the other app is closed", "Ask: the agent asks you before opening ChatGPT or a Claude session. Always: open it without asking.") {
                Picker("", selection: b.openClosedApps) { Text("Ask me").tag("ask"); Text("Always open").tag("always") }.pickerStyle(.segmented).labelsHidden().frame(width: 260)
            }
            field("Reading reviewer chats", "Whether a chat may read another chat that is currently reviewing for someone.") {
                Picker("", selection: b.readChatsInReviewers) { Text("Refuse").tag("deny"); Text("Allow").tag("allow") }.pickerStyle(.segmented).labelsHidden().frame(width: 260)
            }
            field("Emergency stop", "Rounds without approval before the fix loop stops and the agent must ask you.") {
                Stepper(value: b.maxRounds, in: 1...100) { Text("\(b.wrappedValue.maxRounds) rounds").monospacedDigit() }
            }
            Divider().padding(.vertical, 4)
            Text("Advisors").font(.headline)
            Text("Who a chat consults when the agent names no one, and which models each advisor may use. A model outside an allowlist is refused by the bridge; an empty allowlist allows any model.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            field("Claude chats consult", "Default advisor for Claude Code chats.") { advisorPicker(b.claudeAdvisor) }
            field("ChatGPT chats consult", "Default advisor for ChatGPT / Codex chats. ChatGPT here means another ChatGPT chat, e.g. gpt-6-astra advising a gpt-6-sol chat.") { advisorPicker(b.codexAdvisor) }
            advisorGroup("ChatGPT", app: "codex", model: b.chatgptModel, effort: b.chatgptEffort, allowed: b.chatgptModels, options: catalog?.chatgpt ?? [], modelHint: "id or picker name, e.g. gpt-6-astra")
            advisorGroup("Claude", app: "claude", model: b.claudeModel, effort: b.claudeEffort, allowed: b.claudeModels, options: catalog?.claude ?? [], modelHint: "e.g. opus, sonnet or a full model id")
            advisorGroup("OpenCode", app: "opencode", model: b.opencodeModel, effort: b.opencodeEffort, allowed: b.opencodeModels, options: catalog?.opencode ?? [], modelHint: "provider/model, e.g. openai/gpt-6-luna-fast")
            if let errs = catalog?.errors, !errs.isEmpty {
                Text("Model lists not read: " + errs.map { "\($0.key): \($0.value)" }.sorted().joined(separator: "; ")).font(.caption).foregroundStyle(Palette.warning)
            }
            Divider().padding(.vertical, 4)
            field("Headless time limit", "How long a background run may take before it is given up.") {
                Stepper(value: b.headlessTimeoutSec, in: 60...7200, step: 60) { Text("\(b.wrappedValue.headlessTimeoutSec / 60) minutes").monospacedDigit() }
            }
            field("Paste diffs into requests", "Off: reviewers read the changes themselves with the commands given (smaller messages).") { Toggle("", isOn: b.includeDiff).labelsHidden().toggleStyle(.switch) }
            field("History retention", "Closed conversations and events older than this are deleted.") {
                Stepper(value: b.retentionDays, in: 1...365) { Text("\(b.wrappedValue.retentionDays) days").monospacedDigit() }
            }
            Divider()
            field("Broker port", "Port on 127.0.0.1. Takes effect after the broker restarts.") {
                TextField("", value: b.port, format: .number.grouping(.never)).frame(width: 100)
            }
        }
    }

    /// Efforts the chosen model supports (ChatGPT reports them); otherwise the usual levels.
    func effortsFor(app: String, model: String, options: [ModelOption]) -> [String] {
        let known = options.first { $0.id.lowercased() == model.lowercased() }?.efforts ?? []
        if !known.isEmpty { return known }
        if model.isEmpty, app == "codex" { return Array(Set(options.flatMap(\.efforts))).sorted { EffortSelect.rank($0) < EffortSelect.rank($1) } }
        return app == "claude" ? ["low", "medium", "high", "xhigh", "max"] : ["minimal", "low", "medium", "high", "xhigh"]
    }

    func advisorPicker(_ sel: Binding<String>) -> some View {
        Picker("", selection: sel) { Text("ChatGPT").tag("chatgpt"); Text("Claude").tag("claude"); Text("OpenCode").tag("opencode") }
            .pickerStyle(.segmented).labelsHidden().frame(width: 260)
    }

    @ViewBuilder func advisorGroup(_ name: String, app: String, model: Binding<String>, effort: Binding<String>, allowed: Binding<[String]>, options: [ModelOption], modelHint: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) { AppMark(app: app, size: 12).foregroundStyle(Palette.app(app)); Text(name).font(.subheadline.weight(.semibold)) }.padding(.top, 8)
            field("Default model", "Used when the agent names no model. Default: the first allowed model, else \(name)'s own default. Only allowed models are offered once you restrict them.") {
                ModelSelect(value: model, options: allowed.wrappedValue.isEmpty ? options : allowed.wrappedValue.map { id in options.first { $0.id == id } ?? ModelOption(id: id, name: id, efforts: []) })
            }
            field("Default effort", app == "opencode" ? "The model variant (provider/model#variant). Default: the model's own." : "Reasoning effort. Default: the model's own.") {
                EffortSelect(value: effort, efforts: effortsFor(app: app, model: model.wrappedValue, options: options))
            }
            field("Allowed models", allowed.wrappedValue.isEmpty ? "Any model. Add models to restrict \(name) advisors to them." : "Only these models. The agent sees this list in its tool descriptions.") {
                ModelAllowlist(selection: allowed, options: options) { await loadCatalog(refresh: true) }
            }
        }
    }

    func field<C: View>(_ label: String, _ help: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).fontWeight(.semibold)
                Text(help).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.frame(width: 300, alignment: .leading)
            control()
            Spacer()
        }.padding(.vertical, 6)
    }

    func load() async {
        do {
            let c: ConfigResponse = try await model.broker.get("/api/config")
            let r: RulesResponse = try await model.broker.get("/api/rules")
            saved = c.config; draft = c.config; file = c.file ?? ""
            rules = r.rules; savedRules = r.rules; rulesFile = r.file ?? ""
            error = nil
        } catch { self.error = error }
        await loadCatalog()
    }

    func loadCatalog(refresh: Bool = false) async {
        if let c: ModelCatalog = try? await model.broker.get(refresh ? "/api/models?refresh=1" : "/api/models", timeout: 90) { catalog = c }
    }

    func save() async {
        guard let d = draft else { return }
        do {
            let r: ConfigResponse = try await model.broker.put("/api/config", json: try JSONEncoder().encode(d))
            saved = r.config; draft = r.config
            model.notify("Settings saved", "They apply to the next message.")
        } catch { model.notify("Not saved", error.localizedDescription, error: true) }
    }

    func saveRules() async {
        do {
            let r: RulesResponse = try await model.broker.put("/api/rules", json: try JSONSerialization.data(withJSONObject: ["rules": rules]))
            rules = r.rules; savedRules = r.rules
            model.notify("Rules saved", "Every linked chat gets them with its next prompt.")
        } catch { model.notify("Not saved", error.localizedDescription, error: true) }
    }
}


/// Allowed models of one advisor: chips you can remove, and a picker that lists every model the advisor offers
/// (grouped by provider, searchable), plus any name you type.
struct ModelAllowlist: View {
    @Binding var selection: [String]
    let options: [ModelOption]
    var refresh: () async -> Void = {}
    @State private var browsing = false
    @State private var custom = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !selection.isEmpty {
                FlowLayout(spacing: 4) {
                    ForEach(selection, id: \.self) { id in
                        HStack(spacing: 3) {
                            Text(id).font(.caption.monospaced())
                            Button { selection.removeAll { $0 == id } } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless).help("Remove")
                        }
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(Color.secondary.opacity(0.15)))
                    }
                }
            }
            HStack(spacing: 8) {
                Button(options.isEmpty ? "No model list" : "Choose from \(options.count) models…", systemImage: "list.bullet") { browsing = true }
                    .disabled(options.isEmpty)
                    .popover(isPresented: $browsing, arrowEdge: .bottom) { ModelBrowser(selection: $selection, options: options, refresh: refresh) }
                TextField("or type a name", text: $custom).frame(width: 170).onSubmit(addCustom)
                Button("Add", action: addCustom).disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                if !selection.isEmpty { Button("Clear") { selection = [] }.buttonStyle(.link) }
            }
        }
        .frame(width: 480, alignment: .leading)
    }

    func addCustom() {
        let v = custom.trimmingCharacters(in: .whitespaces)
        if !v.isEmpty && !selection.contains(v) { selection.append(v) }
        custom = ""
    }
}

/// A dropdown of models: "Default" plus the models offered, in submenus per provider when there are many.
struct ModelSelect: View {
    @Binding var value: String
    let options: [ModelOption]

    var groups: [(String, [ModelOption])] {
        Dictionary(grouping: options, by: { ModelBrowser.providerOf($0.id) }).map { ($0.key, $0.value.sorted { $0.id < $1.id }) }.sorted { $0.0 < $1.0 }
    }

    var body: some View {
        Menu {
            Button { value = "" } label: { if value.isEmpty { Label("Default", systemImage: "checkmark") } else { Text("Default") } }
            Divider()
            if options.count > 25 && groups.count > 1 {
                ForEach(groups, id: \.0) { g in
                    Menu("\(g.0.isEmpty ? "other" : g.0) (\(g.1.count))") { ForEach(g.1) { item($0) } }
                }
            } else {
                ForEach(options) { item($0) }
            }
            if !value.isEmpty && !options.contains(where: { $0.id == value }) {
                Divider()
                Label("\(value) (not in the list)", systemImage: "checkmark")
            }
        } label: {
            Text(value.isEmpty ? "Default" : value).font(value.isEmpty ? .body : .body.monospaced())
        }
        .fixedSize()
        .frame(width: 320, alignment: .leading)
    }

    @ViewBuilder func item(_ m: ModelOption) -> some View {
        Button { value = m.id } label: {
            let title = m.name != m.id ? "\(m.id) — \(m.name)" : m.id
            if value == m.id { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }
}

/// A dropdown of reasoning efforts: "Default" plus the levels the model supports.
struct EffortSelect: View {
    @Binding var value: String
    let efforts: [String]
    static func rank(_ e: String) -> Int { ["none", "minimal", "low", "medium", "high", "xhigh", "max"].firstIndex(of: e) ?? 99 }

    var body: some View {
        Picker("", selection: $value) {
            Text("Default").tag("")
            ForEach(efforts, id: \.self) { Text($0).tag($0) }
            if !value.isEmpty && !efforts.contains(value) { Text("\(value) (not offered)").tag(value) }
        }
        .labelsHidden()
        .fixedSize()
        .frame(width: 320, alignment: .leading)
    }
}

/// The popover list: search, provider filter, one checkbox per model.
struct ModelBrowser: View {
    @Binding var selection: [String]
    let options: [ModelOption]
    var refresh: () async -> Void
    @State private var query = ""
    @State private var provider = ""
    @State private var onlySelected = false
    @State private var refreshing = false

    /// "openai/gpt-6-luna-fast" -> "openai"; ChatGPT / Claude ids have no provider.
    static func providerOf(_ id: String) -> String { id.contains("/") ? String(id.split(separator: "/")[0]) : "" }

    var providers: [(String, Int)] {
        Dictionary(grouping: options, by: { Self.providerOf($0.id) }).map { ($0.key, $0.value.count) }.filter { !$0.0.isEmpty }.sorted { $0.0 < $1.0 }
    }

    var shown: [ModelOption] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return options.filter { m in
            (provider.isEmpty || Self.providerOf(m.id) == provider)
                && (!onlySelected || selection.contains(m.id))
                && (q.isEmpty || m.id.lowercased().contains(q) || m.name.lowercased().contains(q))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Search models", text: $query).textFieldStyle(.roundedBorder)
                if providers.count > 1 {
                    Picker("", selection: $provider) {
                        Text("All providers (\(options.count))").tag("")
                        ForEach(providers, id: \.0) { p in Text("\(p.0) (\(p.1))").tag(p.0) }
                    }.labelsHidden().frame(width: 200)
                }
            }
            HStack {
                Toggle("Only selected", isOn: $onlySelected).toggleStyle(.checkbox)
                Spacer()
                Text("\(shown.count) shown · \(selection.count) selected").font(.caption).foregroundStyle(.secondary)
            }
            List {
                ForEach(shown) { m in
                    let on = selection.contains(m.id)
                    Button {
                        if on { selection.removeAll { $0 == m.id } } else { selection.append(m.id) }
                    } label: {
                        HStack {
                            Image(systemName: on ? "checkmark.square.fill" : "square").foregroundStyle(on ? Color.accentColor : .secondary)
                            Text(m.id).font(.callout.monospaced())
                            if m.name != m.id { Text(m.name).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            if !m.efforts.isEmpty { Text(m.efforts.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary) }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .frame(minHeight: 320)
            HStack {
                Button("Select shown") { for m in shown where !selection.contains(m.id) { selection.append(m.id) } }.disabled(shown.isEmpty)
                Button("Unselect shown") { let ids = Set(shown.map(\.id)); selection.removeAll { ids.contains($0) } }.disabled(shown.isEmpty)
                Spacer()
                Button {
                    Task { refreshing = true; await refresh(); refreshing = false }
                } label: { if refreshing { ProgressView().controlSize(.small) } else { Label("Reload list", systemImage: "arrow.clockwise") } }
                    .help("Ask the advisor's CLI again for its models")
            }
            Text("Remember to Save changes in Settings.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 560, height: 520)
    }
}

/// Wraps children onto new lines when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? 420
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, w: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW { x = 0; y += rowH + spacing; rowH = 0 }
            x += s.width + spacing; rowH = max(rowH, s.height); w = max(w, x)
        }
        return CGSize(width: min(w, maxW), height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; rowH = max(rowH, s.height)
        }
    }
}
