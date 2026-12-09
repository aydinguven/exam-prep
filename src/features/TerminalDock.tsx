import { useEffect, useRef } from 'react';
import { Link } from 'react-router-dom';
import type { Terminal } from '@xterm/xterm';
import type { FitAddon } from '@xterm/addon-fit';
import '@xterm/xterm/css/xterm.css';
import { useLab, useLabBridge } from '../lib/labClient';
import { useProgress } from '../lib/store';
import { TerminalConnection } from '../lib/terminalClient';
import {
  DOCK_POSITIONS,
  MAX_TERMINALS,
  terminalDock,
  useTerminalDock,
  type DockPosition,
  type TerminalNode,
  type TerminalTab,
} from '../lib/terminalStore';

const NODES: TerminalNode[] = ['cp1', 'w1', 'w2'];
const POSITION_LABEL: Record<DockPosition, string> = { right: 'Right', bottom: 'Bottom', float: 'Float' };
const POSITION_TITLE: Record<DockPosition, string> = {
  right: 'Dock the terminal on the right',
  bottom: 'Dock the terminal at the bottom',
  float: 'A free window: drag it by this bar, resize it from the corner',
};

/** Where each node's shell connects: straight from this PC, with the same key the lab setup uses. */
export function useTerminalTargets(): Record<TerminalNode, string> {
  const p = useProgress();
  const { cfg: s, labUser } = useLab();
  return {
    cp1: p.settings.labHost.trim() || `${labUser}@${s.ipCp1}`,
    w1: `${labUser}@${s.ipW1}`,
    w2: `${labUser}@${s.ipW2}`,
  };
}

/** Opens the dock, starting a cp1 terminal when none is open yet. For buttons on other pages. */
export function useOpenTerminal() {
  const targets = useTerminalTargets();
  const dock = useTerminalDock();
  return (node: TerminalNode = 'cp1') => {
    const existing = dock.tabs.find((t) => t.node === node);
    if (existing) terminalDock.select(existing.id);
    else if (!terminalDock.add(node, targets[node])) terminalDock.show();
  };
}

function TerminalView({ tab, visible }: { tab: TerminalTab; visible: boolean }) {
  const boxRef = useRef<HTMLDivElement>(null);
  const termRef = useRef<Terminal | null>(null);
  const fitRef = useRef<FitAddon | null>(null);
  const connRef = useRef<TerminalConnection | null>(null);

  const fit = () => {
    const box = boxRef.current;
    // Fitting a hidden terminal would shrink it to nothing.
    if (!box || !box.offsetParent || !fitRef.current || !termRef.current) return;
    fitRef.current.fit();
    connRef.current?.resize(termRef.current.cols, termRef.current.rows);
  };

  useEffect(() => {
    let disposed = false;
    let observer: ResizeObserver | null = null;
    let term: Terminal | null = null;
    let ended = false;

    const connect = () => {
      if (!term) return;
      ended = false;
      const t = term;
      const conn = new TerminalConnection(tab.host, {
        onData: (bytes) => t.write(bytes),
        onExit: (code, hint) => {
          ended = true;
          connRef.current = null;
          const text = (hint || '').trim().replace(/\r?\n/g, '\r\n');
          t.write(
            `\r\n\x1b[33m[${code === 0 ? 'session ended' : 'not connected'}]\x1b[0m` +
              (text ? `\r\n${text}` : '') +
              (code !== 0
                ? `\r\nTarget: ${tab.host}. If that address is wrong, open Lab setup and use the existing lab's settings.`
                : '') +
              '\r\nPress Enter to connect again.\r\n',
          );
        },
      });
      connRef.current = conn;
      void conn.start(t.cols, t.rows);
    };

    const input = (data: string) => {
      if (ended) {
        if (data === '\r' && term) {
          term.reset();
          connect();
        }
        return;
      }
      connRef.current?.send(data);
    };

    // Started a moment later so React's development double-mount does not open (and kill) a shell.
    const timer = setTimeout(async () => {
      const [{ Terminal }, { FitAddon }] = await Promise.all([import('@xterm/xterm'), import('@xterm/addon-fit')]);
      if (disposed || !boxRef.current) return;
      term = new Terminal({
        cursorBlink: true,
        fontFamily: "ui-monospace, 'Cascadia Code', Consolas, monospace",
        fontSize: 13,
        scrollback: 5000,
        theme: { background: '#0c0f16', foreground: '#e6e9f2', cursor: '#e6e9f2', selectionBackground: '#3b4a6b' },
      });
      const fitAddon = new FitAddon();
      term.loadAddon(fitAddon);
      term.open(boxRef.current);
      termRef.current = term;
      fitRef.current = fitAddon;
      if (boxRef.current.offsetParent) fitAddon.fit();

      // Ctrl+C copies when text is selected (otherwise it interrupts, as usual); Ctrl+V and the
      // exam-style Ctrl+Shift+C / Ctrl+Shift+V also work.
      term.attachCustomKeyEventHandler((e) => {
        if (e.type !== 'keydown' || !e.ctrlKey) return true;
        const key = e.key.toLowerCase();
        if (key === 'c' && (e.shiftKey || term!.hasSelection())) {
          void navigator.clipboard?.writeText(term!.getSelection()).catch(() => {});
          term!.clearSelection();
          e.preventDefault();
          return false;
        }
        if (key === 'v') return false; // let the browser's paste event reach the terminal
        // Some input sources (remote desktops, automation) deliver Ctrl+letter without a key
        // code, which the terminal cannot map by itself. Translate those here.
        if (!e.keyCode && !e.shiftKey && !e.altKey && /^[a-z]$/.test(key)) {
          input(String.fromCharCode(key.charCodeAt(0) - 96));
          e.preventDefault();
          return false;
        }
        return true;
      });

      term.onData(input);

      observer = new ResizeObserver(() => fit());
      observer.observe(boxRef.current);
      connect();
      term.focus();
    }, 50);

    return () => {
      disposed = true;
      clearTimeout(timer);
      observer?.disconnect();
      connRef.current?.close();
      connRef.current = null;
      term?.dispose();
      termRef.current = null;
      fitRef.current = null;
    };
  }, [tab.host]);

  useEffect(() => {
    if (!visible) return;
    fit();
    termRef.current?.focus();
  }, [visible]);

  return <div ref={boxRef} className="term-view" style={{ display: visible ? 'block' : 'none' }} />;
}

export function TerminalDock() {
  const dock = useTerminalDock();
  const bridge = useLabBridge();
  const targets = useTerminalTargets();
  // What a drag in progress started from: 'size' for the resize grip, 'move' for the bar.
  const dragRef = useRef<{ kind: 'size' | 'move'; x: number; y: number; from: typeof dock.float & { width: number; height: number } } | null>(null);

  // On a narrow screen the sidebar becomes a top row, so only the bottom dock makes sense.
  // A right dock also needs a window wide enough to leave the page readable beside it.
  const vw = typeof window !== 'undefined' ? window.innerWidth : 1280;
  const narrow = vw <= 760;
  const noRight = vw < 960;
  const position: DockPosition = narrow || (noRight && dock.position === 'right') ? 'bottom' : dock.position;
  const shown = dock.open && dock.tabs.length > 0;

  // Leave room on the page for a docked terminal, so it never covers what you are reading.
  // A floating window sits on top instead and reserves nothing.
  useEffect(() => {
    const root = document.documentElement.style;
    root.setProperty('--dock-height', shown && position === 'bottom' ? `${dock.height}px` : '0px');
    root.setProperty('--dock-width', shown && position === 'right' ? `${dock.width}px` : '0px');
    return () => {
      root.setProperty('--dock-height', '0px');
      root.setProperty('--dock-width', '0px');
    };
  }, [shown, position, dock.height, dock.width]);

  if (!bridge.available || dock.tabs.length === 0) return null;

  const full = dock.tabs.length >= MAX_TERMINALS;
  const box =
    position === 'right'
      ? { width: dock.width }
      : position === 'bottom'
        ? { height: dock.height }
        : { left: dock.float.x, top: dock.float.y, width: dock.float.w, height: dock.float.h };

  const startDrag = (kind: 'size' | 'move', e: React.PointerEvent<HTMLElement>) => {
    dragRef.current = { kind, x: e.clientX, y: e.clientY, from: { ...dock.float, width: dock.width, height: dock.height } };
    e.currentTarget.setPointerCapture(e.pointerId);
  };
  const onDrag = (e: React.PointerEvent) => {
    const d = dragRef.current;
    if (!d) return;
    const dx = e.clientX - d.x;
    const dy = e.clientY - d.y;
    if (d.kind === 'move') terminalDock.setFloat({ x: d.from.x + dx, y: d.from.y + dy });
    else if (position === 'right') terminalDock.setWidth(d.from.width - dx);
    else if (position === 'bottom') terminalDock.setHeight(d.from.height - dy);
    else terminalDock.setFloat({ w: d.from.w + dx, h: d.from.h + dy });
  };
  const endDrag = () => (dragRef.current = null);

  return (
    <div className={`term-dock pos-${position}`} style={{ ...box, display: dock.open ? 'flex' : 'none' }}>
      <div
        className="term-grip"
        title="Drag to resize"
        onPointerDown={(e) => startDrag('size', e)}
        onPointerMove={onDrag}
        onPointerUp={endDrag}
        onPointerCancel={endDrag}
      />
      <div
        className="term-bar"
        onPointerDown={(e) => {
          // Only the empty part of the bar moves the window; buttons and links keep their clicks.
          if (position !== 'float' || (e.target as HTMLElement).closest('button, a')) return;
          startDrag('move', e);
        }}
        onPointerMove={onDrag}
        onPointerUp={endDrag}
        onPointerCancel={endDrag}
      >
        <div className="term-tabs" role="tablist">
          {dock.tabs.map((t) => (
            <span key={t.id} className={`term-tab ${t.id === dock.active ? 'active' : ''}`}>
              <button
                type="button"
                role="tab"
                aria-selected={t.id === dock.active}
                title={t.host}
                onClick={() => terminalDock.select(t.id)}
              >
                {t.node}
              </button>
              <button type="button" className="term-x" aria-label={`Close ${t.node} terminal`} onClick={() => terminalDock.close(t.id)}>
                ×
              </button>
            </span>
          ))}
        </div>
        <span className="term-new">
          {NODES.map((n) => (
            <button
              key={n}
              type="button"
              disabled={full}
              title={full ? `At most ${MAX_TERMINALS} terminals at once` : `New terminal on ${targets[n]}`}
              onClick={() => terminalDock.add(n, targets[n])}
            >
              + {n}
            </button>
          ))}
        </span>
        <span className="term-hint">
          {dock.tabs.find((t) => t.id === dock.active)?.host} · Ctrl+Shift+C / V to copy and paste ·{' '}
          <Link to="/guide/lab-setup">Lab setup</Link>
        </span>
        {!narrow && (
          <span className="term-pos" role="group" aria-label="Terminal position">
            {DOCK_POSITIONS.map((pos) => (
              <button
                key={pos}
                type="button"
                className={pos === position ? 'on' : ''}
                aria-pressed={pos === position}
                disabled={pos === 'right' && noRight}
                title={pos === 'right' && noRight ? 'The window is too narrow for a terminal on the right' : POSITION_TITLE[pos]}
                onClick={() => terminalDock.setPosition(pos)}
              >
                {POSITION_LABEL[pos]}
              </button>
            ))}
          </span>
        )}
        <button type="button" onClick={() => terminalDock.hide()} title="Hide the terminals; the shells keep running">
          Hide
        </button>
      </div>
      <div className="term-body">
        {dock.tabs.map((t) => (
          <TerminalView key={t.id} tab={t} visible={dock.open && t.id === dock.active} />
        ))}
      </div>
    </div>
  );
}

/** Sidebar entry: opens a cp1 terminal, or shows the dock again when shells are already running. */
export function TerminalNavButton() {
  const dock = useTerminalDock();
  const bridge = useLabBridge();
  const open = useOpenTerminal();
  if (!bridge.available) return null;
  return (
    <button
      type="button"
      className={`nav-button ${dock.open && dock.tabs.length ? 'active' : ''}`}
      onClick={() => {
        if (dock.tabs.length === 0) open('cp1');
        else if (dock.open) terminalDock.hide();
        else terminalDock.show();
      }}
    >
      Terminal {dock.tabs.length > 0 && <span className="badge">{dock.tabs.length}</span>}
    </button>
  );
}

/** A button for task and exam pages. */
export function OpenTerminalButton({ label = 'Open terminal on cp1' }: { label?: string }) {
  const bridge = useLabBridge();
  const open = useOpenTerminal();
  if (!bridge.available) return null;
  return (
    <button type="button" onClick={() => open('cp1')}>
      {label}
    </button>
  );
}
