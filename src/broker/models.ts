// The models each advisor can run, for the Settings screens' allowlist pickers.
// ChatGPT: the app-server's model list. OpenCode: `opencode models`. Claude:
// the CLI's aliases (any full model id is accepted too). Cached for 10 minutes.

import { listModels, withServer } from "../delivery/appserver.js";
import { childEnv, locateCodex, locateOpencode } from "../shared/platform.js";
import { run } from "../shared/util.js";

export interface ModelOption {
  id: string;
  name: string;
  efforts: string[];
}

export interface ModelCatalog {
  chatgpt: ModelOption[];
  claude: ModelOption[];
  opencode: ModelOption[];
  errors: Record<string, string>;
}

const CLAUDE: ModelOption[] = ["fable", "opus", "sonnet", "haiku"].map((id) => ({ id, name: id, efforts: ["low", "medium", "high", "xhigh", "max"] }));
let cache: { at: number; value: ModelCatalog } | null = null;

export async function modelCatalog(refresh = false): Promise<ModelCatalog> {
  if (!refresh && cache && Date.now() - cache.at < 10 * 60_000) return cache.value;
  const errors: Record<string, string> = {};
  const [chatgpt, opencode] = await Promise.all([
    (async () => {
      if (!locateCodex()) return [];
      const list = await withServer((s) => listModels(s), 15_000);
      return (list ?? []).filter((m) => !m.hidden).map((m) => ({ id: m.model, name: m.displayName || m.model, efforts: (m.supportedReasoningEfforts ?? []).map((e) => e.reasoningEffort) }));
    })().catch((e) => ((errors.chatgpt = (e as Error).message), [] as ModelOption[])),
    (async () => {
      const bin = locateOpencode();
      if (!bin) return [];
      // --standalone: the same model list the advisor runs see (they use a private server too)
      const r = await run(bin.path, ["models", "--standalone"], { env: childEnv(), timeoutMs: 60_000 });
      return r.stdout
        .split("\n")
        .map((l) => l.trim())
        .filter((l) => /^[\w.-]+\/\S+$/.test(l))
        .map((id) => ({ id, name: id, efforts: [] }));
    })().catch((e) => ((errors.opencode = (e as Error).message), [] as ModelOption[])),
  ]);
  const value = { chatgpt, claude: CLAUDE, opencode, errors };
  cache = { at: Date.now(), value };
  return value;
}
