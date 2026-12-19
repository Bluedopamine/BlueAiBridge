// Settings → Advisors: who a chat consults by default, and each advisor's
// default model, effort and allowed models (the broker refuses any other model).

import { useMemo, useState } from "react";
import { api, type Advisor, type Config, type ModelCatalog, type ModelOption } from "../lib/api";
import { useApi } from "../lib/hooks";
import { AppMarkIcon, Badge, Card, Drawer, Segmented } from "../components/ui";
import { IRefresh, ISearch, IX } from "../components/icons";

type Side = { app: "codex" | "claude" | "opencode"; key: Advisor; name: string; model: keyof Config; effort: keyof Config; list: keyof Config };
const SIDES: Side[] = [
  { app: "codex", key: "chatgpt", name: "ChatGPT", model: "chatgptModel", effort: "chatgptEffort", list: "chatgptModels" },
  { app: "claude", key: "claude", name: "Claude", model: "claudeModel", effort: "claudeEffort", list: "claudeModels" },
  { app: "opencode", key: "opencode", name: "OpenCode", model: "opencodeModel", effort: "opencodeEffort", list: "opencodeModels" },
];
const ADVISORS = [
  { value: "chatgpt" as Advisor, label: "ChatGPT" },
  { value: "claude" as Advisor, label: "Claude" },
  { value: "opencode" as Advisor, label: "OpenCode" },
];
const RANK = ["none", "minimal", "low", "medium", "high", "xhigh", "max"];
const providerOf = (id: string) => (id.includes("/") ? id.split("/")[0] : "");

function groupByProvider(options: ModelOption[]): [string, ModelOption[]][] {
  const m = new Map<string, ModelOption[]>();
  for (const o of options) m.set(providerOf(o.id), [...(m.get(providerOf(o.id)) ?? []), o]);
  return [...m.entries()].sort(([a], [b]) => a.localeCompare(b));
}

/** Efforts the chosen model supports (ChatGPT reports them); otherwise the usual levels. */
function effortsFor(side: Side, model: string, options: ModelOption[]): string[] {
  const known = options.find((o) => o.id.toLowerCase() === model.toLowerCase())?.efforts ?? [];
  if (known.length) return known;
  if (!model && side.app === "codex") return [...new Set(options.flatMap((o) => o.efforts))].sort((a, b) => (RANK.indexOf(a) + 1 || 99) - (RANK.indexOf(b) + 1 || 99));
  return side.app === "claude" ? ["low", "medium", "high", "xhigh", "max"] : ["minimal", "low", "medium", "high", "xhigh"];
}

export function AdvisorsCard({ draft, setDraft }: { draft: Config; setDraft: (c: Config) => void }) {
  const catalog = useApi<ModelCatalog>("/api/models");
  const [refreshing, setRefreshing] = useState(false);
  const [browsing, setBrowsing] = useState<Side | null>(null);
  const reload = async () => {
    setRefreshing(true);
    try {
      catalog.setData(await api<ModelCatalog>("/api/models?refresh=1"));
    } finally {
      setRefreshing(false);
    }
  };
  const set = (k: keyof Config, v: unknown) => setDraft({ ...draft, [k]: v });
  const optionsOf = (s: Side): ModelOption[] => catalog.data?.[s.key] ?? [];
  const errors = Object.entries(catalog.data?.errors ?? {});

  return (
    <Card title="Advisors" sub="Who a chat consults when the agent names no one, and which models each advisor may use. A model outside an allowlist is refused by the bridge; an empty allowlist allows any model.">
      <div className="form">
        <div className="field">
          <label>
            Claude chats consult
            <div className="help">Default advisor for Claude Code chats.</div>
          </label>
          <div className="row">
            <Segmented value={draft.claudeAdvisor ?? "chatgpt"} options={ADVISORS} onChange={(v) => set("claudeAdvisor", v)} label="Claude chats consult" />
          </div>
        </div>
        <div className="field">
          <label>
            ChatGPT chats consult
            <div className="help">Default advisor for ChatGPT / Codex chats. ChatGPT here means another ChatGPT chat, e.g. gpt-6-astra advising a gpt-6-sol chat.</div>
          </label>
          <div className="row">
            <Segmented value={draft.codexAdvisor ?? "claude"} options={ADVISORS} onChange={(v) => set("codexAdvisor", v)} label="ChatGPT chats consult" />
          </div>
        </div>
        {SIDES.map((s) => {
          const options = optionsOf(s);
          const allowed = (draft[s.list] as string[] | undefined) ?? [];
          const model = String(draft[s.model] ?? "");
          const effort = String(draft[s.effort] ?? "");
          const offered = allowed.length ? allowed.map((id) => options.find((o) => o.id === id) ?? { id, name: id, efforts: [] }) : options;
          const groups = groupByProvider(offered);
          const efforts = effortsFor(s, model, options);
          return (
            <div key={s.key} className="advisor-group">
              <div className="row advisor-title">
                <AppMarkIcon app={s.app} size={14} /> <strong>{s.name}</strong>
              </div>
              <div className="field">
                <label htmlFor={`m-${s.key}`}>
                  Default model
                  <div className="help">Used when the agent names no model. Default: the first allowed model, else {s.name}'s own default. Only allowed models are offered once you restrict them.</div>
                </label>
                <div className="row">
                  <select id={`m-${s.key}`} className="select" style={{ width: 360 }} value={model} onChange={(e) => set(s.model, e.target.value)}>
                    <option value="">Default</option>
                    {model && !offered.some((o) => o.id === model) && <option value={model}>{model} (not in the list)</option>}
                    {groups.length > 1 && offered.length > 25
                      ? groups.map(([p, items]) => (
                          <optgroup key={p || "other"} label={`${p || "other"} (${items.length})`}>
                            {items.map((o) => (
                              <option key={o.id} value={o.id}>
                                {o.name !== o.id ? `${o.id} — ${o.name}` : o.id}
                              </option>
                            ))}
                          </optgroup>
                        ))
                      : offered.map((o) => (
                          <option key={o.id} value={o.id}>
                            {o.name !== o.id ? `${o.id} — ${o.name}` : o.id}
                          </option>
                        ))}
                  </select>
                </div>
              </div>
              <div className="field">
                <label htmlFor={`e-${s.key}`}>
                  Default effort
                  <div className="help">{s.app === "opencode" ? "The model variant (provider/model#variant). Default: the model's own." : "Reasoning effort. Default: the model's own."}</div>
                </label>
                <div className="row">
                  <select id={`e-${s.key}`} className="select" style={{ width: 200 }} value={effort} onChange={(e) => set(s.effort, e.target.value)}>
                    <option value="">Default</option>
                    {effort && !efforts.includes(effort) && <option value={effort}>{effort} (not offered)</option>}
                    {efforts.map((e) => (
                      <option key={e} value={e}>
                        {e}
                      </option>
                    ))}
                  </select>
                </div>
              </div>
              <div className="field">
                <label>
                  Allowed models
                  <div className="help">{allowed.length ? "Only these models. The agent sees this list in its tool descriptions." : `Any model. Add models to restrict ${s.name} advisors to them.`}</div>
                </label>
                <AllowedModels value={allowed} onChange={(v) => set(s.list, v)} options={options} onBrowse={() => setBrowsing(s)} />
              </div>
            </div>
          );
        })}
        {catalog.error && <div className="small" style={{ color: "var(--warning)" }}>Model lists not read: {catalog.error.message}</div>}
        {errors.length > 0 && <div className="small" style={{ color: "var(--warning)" }}>Model lists not read: {errors.map(([k, v]) => `${k}: ${v}`).join("; ")}</div>}
      </div>
      {browsing && (
        <ModelBrowser
          side={browsing}
          options={optionsOf(browsing)}
          value={(draft[browsing.list] as string[] | undefined) ?? []}
          onChange={(v) => set(browsing.list, v)}
          onClose={() => setBrowsing(null)}
          onReload={reload}
          reloading={refreshing}
        />
      )}
    </Card>
  );
}

function AllowedModels({ value, onChange, options, onBrowse }: { value: string[]; onChange: (v: string[]) => void; options: ModelOption[]; onBrowse: () => void }) {
  const [custom, setCustom] = useState("");
  const add = () => {
    const v = custom.trim();
    if (v && !value.includes(v)) onChange([...value, v]);
    setCustom("");
  };
  return (
    <div style={{ display: "grid", gap: 8, minWidth: 0 }}>
      {value.length > 0 && (
        <div className="row wrap" style={{ gap: 4 }}>
          {value.map((id) => (
            <Badge key={id} tone="outline">
              <span className="mono">{id}</span>
              <button className="icon-btn" aria-label={`Remove ${id}`} onClick={() => onChange(value.filter((x) => x !== id))} style={{ padding: 0, height: 16, width: 16 }}>
                <IX size={11} />
              </button>
            </Badge>
          ))}
        </div>
      )}
      <div className="row wrap">
        <button className="btn" disabled={!options.length} onClick={onBrowse}>
          {options.length ? `Choose from ${options.length} models…` : "No model list"}
        </button>
        <input className="input" style={{ width: 190 }} placeholder="or type a name" value={custom} onChange={(e) => setCustom(e.target.value)} onKeyDown={(e) => e.key === "Enter" && add()} />
        <button className="btn" disabled={!custom.trim()} onClick={add}>
          Add
        </button>
        {value.length > 0 && (
          <button className="btn ghost" onClick={() => onChange([])}>
            Clear
          </button>
        )}
      </div>
    </div>
  );
}

function ModelBrowser({ side, options, value, onChange, onClose, onReload, reloading }: { side: Side; options: ModelOption[]; value: string[]; onChange: (v: string[]) => void; onClose: () => void; onReload: () => void; reloading: boolean }) {
  const [query, setQuery] = useState("");
  const [provider, setProvider] = useState("");
  const [onlySelected, setOnlySelected] = useState(false);
  const providers = useMemo(() => groupByProvider(options).filter(([p]) => p), [options]);
  const q = query.trim().toLowerCase();
  const shown = options.filter((m) => (!provider || providerOf(m.id) === provider) && (!onlySelected || value.includes(m.id)) && (!q || m.id.toLowerCase().includes(q) || m.name.toLowerCase().includes(q)));
  const toggle = (id: string) => onChange(value.includes(id) ? value.filter((x) => x !== id) : [...value, id]);
  return (
    <Drawer
      open
      title={`Allowed ${side.name} models`}
      onClose={onClose}
      actions={
        <button className="btn sm" onClick={onReload} disabled={reloading} title="Ask the advisor's CLI again for its models">
          {reloading ? <span className="spinner" /> : <IRefresh size={13} />} Reload list
        </button>
      }
    >
      <div className="row">
        <div className="row input" style={{ flex: 1, gap: 6 }}>
          <ISearch size={14} />
          <input style={{ border: 0, outline: 0, background: "transparent", color: "inherit", flex: 1 }} placeholder="Search models" value={query} onChange={(e) => setQuery(e.target.value)} autoFocus />
        </div>
        {providers.length > 1 && (
          <select className="select" value={provider} onChange={(e) => setProvider(e.target.value)} aria-label="Provider">
            <option value="">All providers ({options.length})</option>
            {providers.map(([p, items]) => (
              <option key={p} value={p}>
                {p} ({items.length})
              </option>
            ))}
          </select>
        )}
      </div>
      <div className="row small" style={{ justifyContent: "space-between" }}>
        <label className="row" style={{ gap: 6 }}>
          <input type="checkbox" checked={onlySelected} onChange={(e) => setOnlySelected(e.target.checked)} /> Only selected
        </label>
        <span className="muted">
          {shown.length} shown · {value.length} selected
        </span>
      </div>
      <div className="model-list">
        {shown.map((m) => (
          <label key={m.id} className="model-row">
            <input type="checkbox" checked={value.includes(m.id)} onChange={() => toggle(m.id)} />
            <span className="mono">{m.id}</span>
            {m.name !== m.id && <span className="muted small">{m.name}</span>}
            {m.efforts.length > 0 && <span className="muted small" style={{ marginLeft: "auto" }}>{m.efforts.join(" · ")}</span>}
          </label>
        ))}
        {!shown.length && <div className="muted small" style={{ padding: 12 }}>No model matches.</div>}
      </div>
      <div className="row">
        <button className="btn sm" disabled={!shown.length} onClick={() => onChange([...value, ...shown.map((m) => m.id).filter((id) => !value.includes(id))])}>
          Select shown
        </button>
        <button className="btn sm" disabled={!shown.length} onClick={() => onChange(value.filter((id) => !shown.some((m) => m.id === id)))}>
          Unselect shown
        </button>
        <span className="muted small" style={{ marginLeft: "auto" }}>
          Remember to Save changes.
        </span>
      </div>
    </Drawer>
  );
}
