// Which terminals are open and where the terminal window sits. Kept outside React so any page
// (a task, an exam) can open a terminal, and so shells survive moving between pages.
import { useSyncExternalStore } from 'react';
import { storagePrefix } from '../course';

export const MAX_TERMINALS = 3;
export type TerminalNode = 'cp1' | 'w1' | 'w2';
/** Docked to the right edge, docked to the bottom edge, or a free window you can drag around. */
export type DockPosition = 'right' | 'bottom' | 'float';
export const DOCK_POSITIONS: DockPosition[] = ['right', 'bottom', 'float'];

export interface TerminalTab {
  id: number;
  node: TerminalNode;
  host: string;
}

export interface FloatRect {
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface DockLayout {
  position: DockPosition;
  /** width when docked right */
  width: number;
  /** height when docked at the bottom */
  height: number;
  float: FloatRect;
}

interface DockState extends DockLayout {
  open: boolean;
  tabs: TerminalTab[];
  active: number | null;
}

const LAYOUT_KEY = `${storagePrefix}-terminal-dock-v1`;
const SIDEBAR = 220;
/** The page keeps at least this much width beside a right-docked terminal. */
const MIN_PAGE = 420;
const MIN_W = 320;
const MIN_H = 160;

export const DEFAULT_LAYOUT: DockLayout = {
  position: 'right',
  width: 640,
  height: 340,
  float: { x: 260, y: 80, w: 760, h: 440 },
};

const clamp = (n: number, min: number, max: number) => Math.round(Math.min(Math.max(n, min), Math.max(min, max)));
const num = (v: unknown, fallback: number) => (typeof v === 'number' && Number.isFinite(v) ? v : fallback);

/**
 * Fits a layout into a viewport. A right dock always leaves the page readable, and a floating
 * window always keeps its title bar on screen, so it can never be lost.
 */
export function clampLayout(l: DockLayout, vw: number, vh: number): DockLayout {
  const w = clamp(l.float.w, MIN_W, vw);
  const h = clamp(l.float.h, MIN_H, vh);
  return {
    position: l.position,
    width: clamp(l.width, MIN_W, vw - SIDEBAR - MIN_PAGE),
    height: clamp(l.height, MIN_H, vh - 120),
    float: { w, h, x: clamp(l.float.x, 80 - w, vw - 80), y: clamp(l.float.y, 0, vh - 40) },
  };
}

/** Reads a saved layout, falling back to the defaults for anything missing or malformed. */
export function parseLayout(raw: string | null): DockLayout {
  const d = DEFAULT_LAYOUT;
  try {
    const v = JSON.parse(raw ?? 'null') as Partial<DockLayout> | null;
    if (!v || typeof v !== 'object') return d;
    const f = (v.float && typeof v.float === 'object' ? v.float : {}) as Partial<FloatRect>;
    return {
      position: DOCK_POSITIONS.includes(v.position as DockPosition) ? (v.position as DockPosition) : d.position,
      width: num(v.width, d.width),
      height: num(v.height, d.height),
      float: { x: num(f.x, d.float.x), y: num(f.y, d.float.y), w: num(f.w, d.float.w), h: num(f.h, d.float.h) },
    };
  } catch {
    return d;
  }
}

const hasWindow = typeof window !== 'undefined';
const viewport = (): [number, number] => (hasWindow ? [window.innerWidth, window.innerHeight] : [1280, 800]);

function loadLayout(): DockLayout {
  let raw: string | null = null;
  try {
    raw = hasWindow ? window.localStorage.getItem(LAYOUT_KEY) : null;
  } catch {
    // Storage can be blocked; the defaults are fine.
  }
  return parseLayout(raw);
}

// The layout the user chose. What is shown is this, fitted to the current window; a window that
// was small for a while must not shrink the saved sizes for good.
let wanted: DockLayout = loadLayout();
let state: DockState = { open: false, tabs: [], active: null, ...clampLayout(wanted, ...viewport()) };
let nextId = 1;
const listeners = new Set<() => void>();

function set(next: Partial<DockState>) {
  state = { ...state, ...next };
  listeners.forEach((l) => l());
}

function setLayout(next: Partial<DockLayout>) {
  const fitted = clampLayout({ ...wanted, ...next }, ...viewport());
  // Only what was just changed is saved as fitted; the rest keeps its chosen value.
  wanted = { ...wanted, ...Object.fromEntries(Object.keys(next).map((k) => [k, fitted[k as keyof DockLayout]])) };
  set(fitted);
  if (!Object.keys(next).length) return;
  try {
    window.localStorage.setItem(LAYOUT_KEY, JSON.stringify(wanted));
  } catch {
    // Not saved; the layout still applies until the page is reloaded.
  }
}

// A smaller browser window must not push the terminal out of reach.
if (hasWindow) window.addEventListener('resize', () => setLayout({}));

export function useTerminalDock(): DockState {
  return useSyncExternalStore(
    (cb) => {
      listeners.add(cb);
      return () => listeners.delete(cb);
    },
    () => state,
  );
}

export const terminalDock = {
  /** Adds a terminal on a node and shows the dock. Returns false when the limit is reached. */
  add(node: TerminalNode, host: string): boolean {
    if (state.tabs.length >= MAX_TERMINALS) return false;
    const tab = { id: nextId++, node, host };
    set({ open: true, tabs: [...state.tabs, tab], active: tab.id });
    return true;
  },
  close(id: number) {
    const tabs = state.tabs.filter((t) => t.id !== id);
    const active = state.active === id ? (tabs[tabs.length - 1]?.id ?? null) : state.active;
    set({ tabs, active, open: tabs.length > 0 && state.open });
  },
  select(id: number) {
    set({ active: id, open: true });
  },
  show() {
    set({ open: true });
  },
  hide() {
    set({ open: false });
  },
  setPosition(position: DockPosition) {
    setLayout({ position });
  },
  setWidth(width: number) {
    setLayout({ width });
  },
  setHeight(height: number) {
    setLayout({ height });
  },
  setFloat(float: Partial<FloatRect>) {
    setLayout({ float: { ...state.float, ...float } });
  },
};
