// Which model and reasoning effort a chat runs with, read from its own
// transcript: the latest `turn_context` of a Codex rollout, the latest
// assistant model and effort of a Claude Code transcript. Only the end of the
// file is read (the latest turn wins).

import fs from "node:fs";
import type { Endpoint } from "../shared/types.js";
import { rolloutOf } from "../delivery/rollout.js";
import { claudeFileOf } from "../chats/index.js";

export interface ModelInfo {
  model: string | null;
  effort: string | null;
}

const TAIL = 512 * 1024;
const FULL_MAX = 16 * 1024 * 1024;

function readTail(file: string, bytes: number): string {
  const fd = fs.openSync(file, "r");
  try {
    const size = fs.fstatSync(fd).size;
    const len = Math.min(size, bytes);
    const buf = Buffer.alloc(len);
    fs.readSync(fd, buf, 0, len, size - len);
    return buf.toString("utf8");
  } finally {
    fs.closeSync(fd);
  }
}

/** Latest model / effort in a Codex rollout (`turn_context` records). */
export function codexModelIn(text: string): ModelInfo {
  const lines = text.split("\n");
  for (let i = lines.length - 1; i >= 0; i--) {
    const l = lines[i];
    if (!l.includes('"turn_context"')) continue;
    try {
      const r = JSON.parse(l) as { type?: string; payload?: { model?: string; effort?: string; reasoning_effort?: string } };
      if (r.type !== "turn_context") continue;
      return { model: r.payload?.model ?? null, effort: r.payload?.effort ?? r.payload?.reasoning_effort ?? null };
    } catch {
      /* a cut first line */
    }
  }
  return { model: null, effort: null };
}

/** Latest model / effort in a Claude Code transcript. */
export function claudeModelIn(text: string): ModelInfo {
  let model: string | null = null;
  let effort: string | null = null;
  for (const m of text.matchAll(/"model":"([^"]+)"/g)) if (m[1] !== "<synthetic>") model = m[1];
  for (const m of text.matchAll(/"effort":"([a-z]+)"/g)) effort = m[1];
  return { model, effort };
}

// chat -> its transcript file (found once), and the last answer per file size + mtime
const files = new Map<string, { file: string | null; at: number }>();
const answers = new Map<string, { stamp: string; info: ModelInfo }>();

function fileOf(e: Endpoint): string | null {
  const key = `${e.app}:${e.id}`;
  const hit = files.get(key);
  if (hit?.file && fs.existsSync(hit.file)) return hit.file;
  if (hit && !hit.file && Date.now() - hit.at < 30_000) return null; // not there a moment ago
  const file = e.app === "codex" ? rolloutOf(e.id) : e.app === "claude" ? claudeFileOf(e.id) : null;
  files.set(key, { file, at: Date.now() });
  return file;
}

/** Model and effort of a chat from its transcript on this computer; null fields when unknown. */
export function modelOf(e: Endpoint): ModelInfo {
  try {
    if (e.app === "opencode") return { model: null, effort: null };
    const file = fileOf(e);
    if (!file) return { model: null, effort: null };
    const st = fs.statSync(file);
    const stamp = `${st.size}:${st.mtimeMs}`;
    const cached = answers.get(file);
    if (cached?.stamp === stamp) return cached.info;
    const parse = e.app === "codex" ? codexModelIn : claudeModelIn;
    let info = parse(readTail(file, TAIL));
    if (!info.model) info = parse(readTail(file, FULL_MAX));
    answers.set(file, { stamp, info });
    return info;
  } catch {
    return { model: null, effort: null };
  }
}
