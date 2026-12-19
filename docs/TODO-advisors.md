# TODO: advisors in the Windows/Linux app and the web dashboard

Release 1.1.0 adds three things to the bridge. They are done in the bridge and in the macOS app only:

- **Same-app advisors.** A ChatGPT (Codex) chat can be advised by another ChatGPT chat on another model, for example `gpt-6-astra` advising a `gpt-6-sol` chat.
- **OpenCode advisors.** `opencode run` runs in the background as a reviewer or advisor, for any provider OpenCode is signed in to.
- **Model allowlists and model history.** Each advisor has an allowlist, and every conversation records the model and reasoning effort of each end.

The Windows/Linux Flutter app (`desktop/`) and the web dashboard (`dashboard/`) still need the work below. Both already decode the new data: `app` is a plain string in Dart, and the dashboard types include `"opencode"`. So nothing breaks, but nothing new shows yet either.

## What the bridge now returns

| Where | New fields |
|---|---|
| `GET /api/links` (each link) and `GET /api/links/:id` (`link`) | `reviewerApp`, `model`, `effort` (what was asked for the advisor); `requesterModel`, `requesterEffort`, `reviewerModel`, `reviewerEffort` (what each end last ran with, else what was asked) |
| messages (`/api/links/:id`, `/api/messages`) | `model`, `effort`: the sender's model and effort when it wrote the message |
| `GET /api/clients` | `model`, `effort` per chat |
| `GET /api/config` / `PUT /api/config` | `claudeEffort`, `opencodeModel`, `opencodeEffort`, `claudeAdvisor` and `codexAdvisor` (`"chatgpt"`, `"claude"` or `"opencode"`), and `chatgptModels`, `claudeModels`, `opencodeModels` (string arrays; empty means any model) |
| `GET /api/models[?refresh=1]` (new) | `{ chatgpt, claude, opencode: [{ id, name, efforts }], errors }`: the model lists that feed the allowlist pickers |
| apps | `"opencode"` is a new value of `app` |

## Flutter app (`desktop/lib/src/`) — written, not yet compiled

The code below was written without a Flutter SDK. CI (`flutter analyze`, `flutter test`, the builds) checks it for the first time.

- [x] `api/models.dart`: the new fields on `Link`, `Message`, `ClientInfo` and `BridgeConfig`, plus `ModelCatalog` and `ModelOption`. `fromJson` is tolerant: an older broker leaves the fields out, and the advisor keys then get their defaults. Tests are in `test/models_test.dart`.
- [x] App name, colour and icon for `opencode` ("OpenCode", violet `#7C3AED` / dark `#A78BFA`, `LucideIcons.codeXml`). These are set in `Fmt.appName`, `Endpoint.appName`, `Tokens.app`, `appIcon`, `Avatar`, the chat library pills and the install target cards.
- [x] Conversations: the participant chips show `App · model · effort` (`AppBadge` with `model`/`effort`, and `LinkParticipants`).
  - The chips always stay on one line. With less room a chip drops the provider prefix, then the id, then the model. The tooltip shows the full text.
  - Each message header shows a model pill.
  - The Details tab shows the rows "Requester model", "Reviewer model" and "Asked for".
- [x] Overview: the recent-link rows show the model on both chips. They use the same `LinkRow`.
- [x] Clients: a Model column.
- [x] Settings → Advisors (`widgets/advisors.dart`):
  - "Claude chats consult" and "ChatGPT chats consult" are segmented controls: ChatGPT / Claude / OpenCode.
  - Each advisor has a default model. It is a dropdown for up to 25 models. With more models it is a searchable picker with a provider filter.
  - Each advisor has a default effort, offered as a dropdown.
  - Each advisor has an allowed-models editor. It has removable chips, a "Choose from N models…" dialog, a free-text Add field and Clear. The dialog has search, a provider filter, checkboxes, "Only selected", "Select shown", "Unselect shown" and "Reload list" (`?refresh=1`).
  - The three free-text model/effort fields in Behaviour are gone, as in the macOS app.
- [ ] Traffic / Overview charts: the direction series still only know Claude→ChatGPT and ChatGPT→Claude. Nothing has decided where ChatGPT→ChatGPT and →OpenCode traffic goes; the Overview "Data flow" still counts by `from` app (claude / codex) only. What changed: the Traffic "by direction" list now labels OpenCode correctly and gives it its own colour, the message inspector shows a Model row, and an unknown app falls back to "BlueAIBridge" instead of crashing.

## Web dashboard (`dashboard/src/`) — done in 1.1.2

- [x] `lib/api.ts`: new fields (`LinkModels`, `ModelCatalog`, advisor config keys).
- [x] `components/ui.tsx` `AppBadge`: OpenCode tone and icon, model and effort on one line (ellipsis when narrow).
- [x] `views/Conversations.tsx`: models on participants and message headers; details rows Requester model / Reviewer model / Asked for.
- [x] `views/Advisors.tsx` (in Settings): default advisor per side, default model and effort dropdowns, allowlist chips and a model browser drawer (search, provider filter, checkboxes, reload).
- [x] `views/Clients.tsx`: Model column. `views/Overview.tsx`, `views/Traffic.tsx`: models on chips, OpenCode directions.
- [x] Overview KPI sparkline no longer covers the card title.

## Check before release

- [ ] `npm run typecheck && npm test`.
- [ ] Build both Flutter targets in CI (`build.yml`), then open Conversations against a 1.1 broker that has an OpenCode link and a ChatGPT→ChatGPT link.
