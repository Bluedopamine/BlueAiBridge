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

## Flutter app (`desktop/lib/src/`)

- [ ] `api/models.dart`: add the new fields to `Link`, `Message`, `ClientInfo` and `BridgeConfig`, and a `ModelCatalog` / `ModelOption` model. Keep `fromJson` tolerant: an older broker leaves the fields out.
- [ ] App name, colour and icon for `opencode` ("OpenCode", violet `#7C3AED` / dark `#A78BFA`, a `</>` icon), wherever the app name is mapped (Claude / ChatGPT).
- [ ] Conversations: the participant chips show `App · model · effort` (as the macOS app's `AppBadge` does). Each message header shows a model pill. The Details tab gets the rows "Requester model", "Reviewer model" and "Asked for".
- [ ] Overview: the recent-link rows show the model on both chips.
- [ ] Clients: add a Model column.
- [ ] Settings → Advisors:
  - "Claude chats consult" and "ChatGPT chats consult": segmented ChatGPT / Claude / OpenCode.
  - For each advisor: a default model, a default effort, and an allowed-models editor (removable chips, plus a search over `/api/models` and free text).
  - Port the macOS app's `ModelAllowlist` (`macos/Sources/ManageViews.swift`).
- [ ] Traffic / Overview charts: the direction series only know Claude→ChatGPT and ChatGPT→Claude. Decide where ChatGPT→ChatGPT and →OpenCode traffic goes. Today it is counted by `from` app only.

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
