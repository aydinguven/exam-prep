// Browser side of one in-app terminal: a long-lived streamed response carries the shell's output,
// and small POSTs carry keystrokes and window-size changes. See scripts/lab-terminal.mjs.
import { labUrl } from '../course';

const INPUT_CHUNK = 4000;

export interface TerminalHandlers {
  onData: (bytes: Uint8Array) => void;
  /** code is null when the stream broke without the shell reporting an exit */
  onExit: (code: number | null, hint: string) => void;
}

export class TerminalConnection {
  private id: string | null = null;
  private abort = new AbortController();
  private queue = '';
  private sending = false;
  private size: { cols: number; rows: number } | null = null;
  private resizeTimer: ReturnType<typeof setTimeout> | null = null;
  private closed = false;

  constructor(
    private host: string,
    private handlers: TerminalHandlers,
  ) {}

  async start(cols: number, rows: number) {
    let exited = false;
    try {
      const res = await fetch(labUrl('/__lab/term/open'), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ host: this.host, cols, rows }),
        signal: this.abort.signal,
      });
      if (!res.ok || !res.body) {
        let msg = `Could not open a terminal (HTTP ${res.status}).`;
        try {
          msg = ((await res.json()) as { error?: string }).error ?? msg;
        } catch {
          // Keep the generic message.
        }
        this.handlers.onExit(null, msg);
        return;
      }
      const reader = res.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        let nl = buffer.indexOf('\n');
        while (nl >= 0) {
          const line = buffer.slice(0, nl);
          buffer = buffer.slice(nl + 1);
          nl = buffer.indexOf('\n');
          if (!line) continue;
          const msg = JSON.parse(line) as
            | { type: 'open'; id: string }
            | { type: 'data'; b64: string }
            | { type: 'exit'; code: number; hint?: string };
          if (msg.type === 'open') {
            this.id = msg.id;
            void this.flush();
            if (this.size) this.sendResize();
          } else if (msg.type === 'data') {
            this.handlers.onData(Uint8Array.from(atob(msg.b64), (c) => c.charCodeAt(0)));
          } else {
            exited = true;
            this.handlers.onExit(msg.code, msg.hint ?? '');
          }
        }
      }
      if (!exited && !this.closed) this.handlers.onExit(null, 'The connection to the dev server was lost.');
    } catch (err) {
      if (!this.closed && (err as Error)?.name !== 'AbortError') {
        this.handlers.onExit(null, (err as Error)?.message || 'The connection to the dev server was lost.');
      }
    } finally {
      this.id = null;
    }
  }

  /** Keystrokes are sent one request at a time, in order; whatever is typed meanwhile is batched. */
  send(data: string) {
    this.queue += data;
    void this.flush();
  }

  private async flush() {
    if (this.sending || !this.id) return;
    this.sending = true;
    try {
      while (this.queue && this.id) {
        const chunk = this.queue.slice(0, INPUT_CHUNK);
        this.queue = this.queue.slice(chunk.length);
        await this.post({ id: this.id, data: chunk });
      }
    } finally {
      this.sending = false;
    }
  }

  resize(cols: number, rows: number) {
    if (this.size && this.size.cols === cols && this.size.rows === rows) return;
    this.size = { cols, rows };
    if (this.resizeTimer) clearTimeout(this.resizeTimer);
    this.resizeTimer = setTimeout(() => this.sendResize(), 200);
  }

  private sendResize() {
    if (this.id && this.size) void this.post({ id: this.id, resize: true, ...this.size });
  }

  private async post(body: unknown) {
    try {
      await fetch('/__lab/term/input', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      });
    } catch {
      // The output stream reports a lost connection; nothing more to say here.
    }
  }

  close() {
    this.closed = true;
    if (this.resizeTimer) clearTimeout(this.resizeTimer);
    this.abort.abort();
  }
}
