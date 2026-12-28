import { appendFile, mkdir } from "node:fs/promises";
import { dirname } from "node:path";

export interface AuditEntry {
  tool: string;
  args: Record<string, unknown>;
  ok: boolean;
  error?: string;
  duration_ms: number;
}

/** Keep only validated target IDs. Free text, key sequences and errors may contain secrets. */
export function redactArgs(args: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const key of ["block_id", "session_id"]) {
    const id = args[key];
    if (typeof id === "string" && /^(block|session):[a-f0-9-]+$/.test(id)) out[key] = id;
  }
  return out;
}

export class AuditLog {
  private ready: Promise<unknown> | null = null;
  constructor(readonly path: string) {}

  async write(entry: AuditEntry): Promise<void> {
    try {
      this.ready ??= mkdir(dirname(this.path), { recursive: true, mode: 0o700 });
      await this.ready;
      const line = JSON.stringify({ timestamp: new Date().toISOString(), tool: entry.tool, ok: entry.ok, duration_ms: entry.duration_ms, args: redactArgs(entry.args) });
      await appendFile(this.path, line + "\n", { mode: 0o600 });
    } catch (e) {
      console.error(`audit log write failed: ${(e as Error).message}`);
    }
  }
}
