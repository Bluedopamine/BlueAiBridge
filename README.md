<h1><img src="docs/assets/banner.png" alt="BlueAIBridge: Claude Code and ChatGPT review and talk to each other. Developed with love by the BlueDopamine team" width="100%"></h1>

<p align="center">
  <b>Claude Code and ChatGPT review and talk to each other, with your own subscriptions and no API keys.</b><br>
  A native macOS app (Swift), a desktop app for Windows and Linux (Flutter) and a web dashboard let you watch every exchange.
</p>

<p align="center">
  <a href="../../actions/workflows/build.yml"><img src="../../actions/workflows/build.yml/badge.svg" alt="build"></a>
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/download-latest%20release-2563eb" alt="Download"></a>
  <img src="https://img.shields.io/badge/macOS-ready-16a34a" alt="macOS: ready">
  <img src="https://img.shields.io/badge/Ubuntu%20·%20Windows%20·%20Web-in%20development-d97706" alt="Ubuntu, Windows and web: in development">
  <a href="#contributing"><img src="https://img.shields.io/badge/PRs-welcome-2563eb" alt="Pull requests welcome"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-2563eb" alt="License: Apache 2.0"></a>
</p>

## Where things stand

| | Status | What to expect |
|---|---|---|
| **macOS app** | 🟢 **Ready to use** | The most complete version, and the one we recommend. |
| **Ubuntu app** | 🟡 **In development** | Usable, but you may run into bugs and rough edges. |
| **Windows app** | 🟡 **In development** | Shares its code with the Ubuntu app, so expect the same. |
| **Web dashboard** | 🟡 **In development** | Usable, but some pages may misbehave or change. |

> [!NOTE]
> **Found something broken? You can help us fix it.** [Open an issue](https://github.com/ahorazahedi/BlueAiBridge/issues/new) and tell us what happened. Already fixed it? [Send a pull request](#contributing). Every idea that could make BlueAIBridge better is welcome.

Features, settings and file formats can still change between releases. Keep your work in git, so you can undo anything an agent changes.

<p align="center">
  <img src="docs/assets/screenshots/macos-overview.jpg" width="900" alt="BlueAIBridge on macOS: overview with traffic by direction, data flow, verdicts and live activity">
</p>

- From **Claude Code**: *"Ask ChatGPT to review this change"*, *"Get the plan reviewed by ChatGPT"*, *"Work with GPT on this"* (auto mode).
- From **ChatGPT** (Codex chats): *"Ask Claude for a second opinion"*, *"Have Claude review my diff"*, *"Work with Claude on this"*.
- Watch it all in the **UI**: conversations side by side, every message's direction, size, latency and outcome, live activity, the health of every piece, and one-click install and uninstall.

## Download

| | Get it | Notes |
|---|---|---|
| **macOS** (Apple silicon) | `BlueAIBridge-<version>-macos-arm64.zip` | Unzip into `~/Applications`. Everything included: the app sets up the bridge on first launch, no Node.js needed. It isn't notarized yet; see [Run the macOS app](#run-the-macos-app). |
| **Windows** (x64) | `BlueAIBridge-<version>-windows-x64-setup.exe` or `.zip` | Everything included: the app sets up the bridge on first launch, no Node.js needed. The setup can start BlueAIBridge in the tray when you sign in. |
| **Ubuntu / Debian** (22.04+) | `blueaibridge_<version>_amd64.deb` or `_arm64.deb` | `sudo apt install ./blueaibridge_<version>_amd64.deb`, then open BlueAIBridge. Everything included: the app sets up the bridge on first launch, no Node.js needed. Also as `.tar.gz`. |
| **The bridge** (all systems) | `BlueAIBridge-<version>-bridge.tar.gz` | Needs Node.js 22.5+. Unpack it, then run `node dist/src/cli.js install`. |

All of these are on the [latest release](../../releases/latest). The apps carry the bridge and their own Node.js, and install it for you the first time they open (and again after an update). Without an app, you install the bridge once per computer (see [Install](#install)).

## Run the macOS app

Needs macOS 14 or later on Apple silicon. Everything else (the bridge and Node.js) is inside the app.

1. Download `BlueAIBridge-<version>-macos-arm64.zip` from the [latest release](../../releases/latest) and unzip it into `~/Applications`:

   ```bash
   mkdir -p ~/Applications && unzip -o ~/Downloads/BlueAIBridge-*-macos-arm64.zip -d ~/Applications
   ```

2. Let macOS open it. The app isn't notarized yet, so macOS blocks it the first time. Remove the download quarantine:

   ```bash
   xattr -dr com.apple.quarantine ~/Applications/BlueAIBridge.app
   ```

   If you put the app in `/Applications` instead, run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/BlueAIBridge.app
   ```

   Or open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**.

3. Open it from `~/Applications` or Spotlight. The first time (and after each update) it sets itself up: it installs the bridge, connects Claude Code and Codex, starts the broker, and adds the menu-bar icon at login. Closing the window keeps it running in the menu bar.

4. Restart Claude Desktop and ChatGPT Desktop, and trust the BlueAIBridge hooks when ChatGPT asks.

To build the app from source instead, see [Install](#install) (`npm run build:mac`, needs Xcode).

## How it works

<p align="center">
  <img src="docs/assets/how-it-works.svg" width="900" alt="Claude Code and ChatGPT each run the BlueAIBridge MCP server and hooks; one local broker stores state, delivers messages visibly or headless, and feeds the macOS app, the desktop app and the web dashboard">
</p>

Each app runs the same MCP server, so its chats get the `blue_*` tools, and a set of hooks. Both connect to one local **broker**, which:

- keeps every link, message and verdict in SQLite;
- delivers a message **visibly**, into the other app's open chat, or **headless**, through a background run of that app's CLI that returns the answer;
- streams every event live to the apps.

More detail is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Screenshots

| macOS (SwiftUI) | Windows / Linux (Flutter) |
|---|---|
| <img src="docs/assets/screenshots/macos-conversation.jpg" alt="A review thread on macOS: request, changes requested, fix, approval"> | <img src="docs/assets/screenshots/desktop-conversations.jpg" alt="The same review thread in the Flutter desktop app"> |
| <img src="docs/assets/screenshots/macos-traffic.jpg" alt="Traffic on macOS: every message with direction, channel, state, size and latency"> | <img src="docs/assets/screenshots/desktop-overview.jpg" alt="Overview in the Flutter desktop app"> |

## Clients

| Client | How it connects |
|---|---|
| Claude Desktop (Code tab) | MCP server (user scope) + hooks in `~/.claude/settings.json` |
| Claude Code CLI | same config as Claude Desktop |
| ChatGPT Desktop | MCP server in `~/.codex/config.toml` + hooks in `~/.codex/hooks.json` |
| Codex CLI | same config as ChatGPT Desktop |

## Install

Requirements: Node.js 22.5+, git, and the apps you want to connect (signed in).

| | macOS | Windows | Linux |
|---|---|---|---|
| Clients | Claude Desktop, Claude Code CLI, ChatGPT Desktop, Codex CLI | Claude Desktop, Claude Code CLI, ChatGPT Desktop, Codex CLI | Claude Code CLI, Codex CLI |
| UI | native Swift app + web | Flutter desktop app + web | Flutter desktop app + web |
| Background service | LaunchAgent | logon task (Task Scheduler) | systemd user service |
| Delivery | visible + headless | visible + headless | headless (no desktop apps on Linux) |

**macOS**

```bash
npm install
npm run build
npm run build:mac
node dist/src/cli.js install
```

`build:mac` needs Xcode's Swift toolchain. The app targets macOS 14+.

**Windows** (PowerShell) and **Linux**

```bash
npm install
npm run build
node dist/src/cli.js install
```

Then install the desktop app: the `.deb` (Ubuntu) or `setup.exe` (Windows) from the latest [GitHub release](../../releases), or build it yourself (see [desktop/README.md](desktop/README.md)) and run `node dist/src/cli.js install desktop`.

Then restart Claude Desktop and ChatGPT Desktop. ChatGPT asks you to trust the BlueAIBridge hooks once; it skips new hooks until you do. Check everything:

```bash
node dist/src/cli.js doctor
```

Open the UI. On macOS this opens the native app; on Windows and Linux, or with `--web`, it opens the browser:

```bash
node dist/src/cli.js ui
```

`install` copies the built app to `~/.blueaibridge/runtime/current` and points every client there, so this folder can move afterwards. Every config file it touches is backed up to `~/.blueaibridge/backups/<time>/` first, and your own settings and hooks are kept. To remove it all:

```bash
node dist/src/cli.js uninstall
```

You can install or remove one piece at a time: `runtime`, `claude`, `codex`, `service`, `menubar` (the macOS app), `desktop` (the Windows/Linux app). The UI's **Clients & Install** page does the same with buttons.

To install on another machine, copy this folder (without `node_modules` and `dist`) and run the commands for that OS.

> Windows and Linux are implemented and covered by installer tests, but they haven't been run on a real Windows or Linux machine yet.

## What it does

| Feature | |
|---|---|
| **Ask** (`blue_ask`) | One question to the other AI, answered in this chat. The other agent reads your files (read-only). Follow-ups continue the same conversation with `session_id`. |
| **Review** (`blue_review`) | Code or plan review. The answer is always `[APPROVED]` or `[CHANGES REQUESTED]` with must-fix items and nits. The reviewer reads the changes itself through ready git commands, so diffs aren't pasted unless you want them. |
| **Fix loop** | After changes are requested, the agent fixes what holds up, pushes back where a finding is wrong, and asks again with `round_of`. The same reviewer remembers the last round. An emergency stop ends the loop after 20 rounds (configurable). |
| **Plan reviews** | The reviewer's approval is not yours: the agent shows you the plan and the verdict and waits for your go-ahead. |
| **Auto mode** (`blue_auto`) | One reviewer chat for a whole piece of work. **Key moments**: the agent asks at the moments that matter, and an end-of-turn check stops a turn once if changes aren't approved. **Every turn**: each turn goes to the reviewer automatically; only `[CHANGES REQUESTED]` interrupts. |
| **Join codes** (`blue_join`) | Any chat (including another chat of the same app) becomes the reviewer by pasting a 6-character code. |
| **Messages** (`blue_send`, `blue_receive`) | Free messages between the two chats between reviews. |
| **Read chats** (`blue_read_chat`) | Read a chat of the other app stored on this Mac, by name or id, even with the app closed. Chats that are reviewing for someone are protected. |
| **Status / unlink** | Open links, health of the other side, ChatGPT usage limits; close links cleanly. |
| **Your rules** | `~/.blueaibridge/rules.md` reaches every linked chat from your own file, never through the other agent. |

### Two ways to deliver

- **Visible**: the message appears in the other app's chat. ChatGPT: queued in the thread through the app's bundled `codex app-server`, then woken with `codex://threads/wake/<id>`. Claude: a background hook (`asyncRewake`) wakes the session.
- **Headless**: the other app's CLI runs in the background (`codex exec` / `claude -p`) and the answer comes back to the asking chat. This needs neither app open, and it is the fallback when visible delivery isn't possible.

`delivery` in Settings picks the default (auto, visible or headless). Each call can override it.

### Reliability

- Closed apps: the agent asks you before opening ChatGPT or a Claude session (or always opens them if you say so). Messages for a closed Claude session wait and arrive when it opens.
- Usage limits: a message waits until ChatGPT's limit resets, and the asking chat is told when that will be.
- Failures retry with backoff. A reviewer turn that ends without an answer is noticed. A verdict written as prose instead of through the tool is still accepted. API errors (`StopFailure`) and tool-approval prompts are reported to the waiting chat.
- The other agent can never call back into the bridge from a run the bridge started.

## The UI (Swift on macOS, Flutter on Windows/Linux, web everywhere)

Both have the same pages, data and actions:

| Page | |
|---|---|
| Overview | KPIs (messages, data, open conversations, review time, failure rate, active chats), traffic by direction, data flow, verdicts, ChatGPT usage, live activity |
| Conversations | Every link as a thread: requests, verdicts with must-fix items, notices, per-message state, channel, size and latency; events; close and retry |
| Traffic | Every message with filters and search, plus breakdowns by direction and channel; CSV/JSON export |
| Activity | The live event stream, with filters and pause |
| Chat library | Read any local Claude Code session or ChatGPT thread |
| Clients & install | Detected clients, install/uninstall per target, every chat seen by the bridge |
| Health | Live checks with a fix for each problem (`blueai doctor`) |
| Settings | Behaviour, models, limits, retention, and your rules |

It has light and dark themes, a ⌘K command palette, and live updates over Server-Sent Events.

## Security

- The broker listens on `127.0.0.1` only and requires a 256-bit token. Host-header checks guard against DNS rebinding, cross-origin writes are refused, and a strict CSP applies. The dashboard uses an HttpOnly, SameSite=Strict cookie.
- Messages from the other agent are framed as peer input that can't authorize anything. Your rules come only from your own file.
- Files whose names suggest secrets (`.env*`, keys, certificates, `*secret*`, `*credential*`, `.ssh/`, `.aws/`…) are left out of listings, diffs, fingerprints and the reviewer's commands.
- Headless reviewers run read-only (`read-only` sandbox; Claude without edit tools).
- **Your code and questions go to the other vendor** whenever one agent asks the other.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how it works and [docs/FEATURES.md](docs/FEATURES.md) for the comparison with agent-review-bridge.

## Development

```bash
npm test
```

```bash
npm run typecheck
```

```bash
node scripts/demo.mjs 7650
```

`npm test` runs 41 tests over real processes, git repos and temp configs, with fake agent CLIs. `scripts/demo.mjs` starts a throwaway broker seeded with sample traffic for dashboard work. Run `npm run dev:ui` for the dashboard with hot reload, against a running broker.

### Releases

CI ([.github/workflows/build.yml](.github/workflows/build.yml)) runs on every push:

- the bridge's tests and typecheck;
- the macOS app (SwiftUI) build;
- the Linux desktop app: analyze, test, then `.deb` and `.tar.gz`;
- the Windows desktop app: `setup.exe` (Inno Setup) and `.zip`.

Pushing a version tag publishes all of them as a GitHub release:

```bash
git tag v1.0.1 && git push origin v1.0.1
```

## Contributing

BlueAIBridge gets better with every person who tries it, and you don't have to write code to help.

- 🐛 **Something broke?** [Open an issue](https://github.com/ahorazahedi/BlueAiBridge/issues/new). Tell us your system, the app version, what you did and what you saw. The output of `blueai doctor` or a screenshot helps a lot; remove anything private first.
- 🔧 **Fixed it?** [Open a pull request](https://github.com/ahorazahedi/BlueAiBridge/pulls). Small fixes are as welcome as big ones, and Ubuntu, Windows and the web dashboard are where help counts most.
- 💡 **Have an idea?** [Share it in an issue](https://github.com/ahorazahedi/BlueAiBridge/issues/new), even if it's only half formed. We're open to anything that could make this better.

To send a change:

1. Fork the repository and create a branch.
2. Make the change, then run `npm test` and `npm run typecheck`. For the Ubuntu and Windows app, also run `flutter analyze` and `flutter test` in `desktop/`.
3. Open a pull request that says what changed and why. Add a screenshot if it changes the UI.

The project lives in two places with the same code: [ahorazahedi/BlueAiBridge](https://github.com/ahorazahedi/BlueAiBridge) and [Bluedopamine/BlueAiBridge](https://github.com/Bluedopamine/BlueAiBridge). Please send issues and pull requests to the first one, so everything stays in one place.

Thank you for helping. 💙

## License

Copyright 2026 Ahora Zahedi and the BlueDopamine team. Licensed under the [Apache License 2.0](LICENSE). The bundled Inter font has its own license, in [Inter-LICENSE.txt](desktop/assets/fonts/Inter-LICENSE.txt).
