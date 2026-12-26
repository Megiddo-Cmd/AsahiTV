import { AppState } from 'react-native';

export type RemoteMessage =
  | { type: 'paired'; device: string; session: string }
  | { type: 'pairing_pending'; device: string }
  | { type: 'pairing_denied' }
  | { type: 'pairing_failed'; message: string }
  | { type: 'pong' }
  | { type: 'error'; message: string };

type Handler = (msg: RemoteMessage) => void;

const RECONNECT_DELAYS = [1000, 2000, 4000, 8000, 15000];

export class RemoteSocket {
  private ws: WebSocket | null = null;
  private url = '';
  private handlers = new Set<Handler>();
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private attempt = 0;
  private closedByUser = false;
  private pingTimer: ReturnType<typeof setInterval> | null = null;
  session: string | null = null;
  deviceName = '';

  onMessage(h: Handler) {
    this.handlers.add(h);
    return () => { this.handlers.delete(h); };
  }

  connect(url: string) {
    this.url = url;
    this.closedByUser = false;
    this.open();
  }

  private open() {
    this.closeSocketOnly();
    try {
      this.ws = new WebSocket(this.url);
    } catch {
      this.scheduleReconnect();
      return;
    }
    this.ws.onopen = () => {
      this.attempt = 0;
      this.startPing();
    };
    this.ws.onmessage = (ev) => {
      try {
        const msg = JSON.parse(String(ev.data)) as RemoteMessage;
        if (msg.type === 'paired') { this.session = msg.session; this.deviceName = msg.device; }
        this.handlers.forEach((h) => h(msg));
      } catch { /* ignore non-JSON */ }
    };
    this.ws.onclose = () => {
      this.stopPing();
      if (!this.closedByUser) this.scheduleReconnect();
    };
    this.ws.onerror = () => { try { this.ws?.close(); } catch {} };
  }

  private startPing() {
    this.stopPing();
    this.pingTimer = setInterval(() => this.send({ type: 'ping' }), 20000);
  }
  private stopPing() {
    if (this.pingTimer) { clearInterval(this.pingTimer); this.pingTimer = null; }
  }

  private scheduleReconnect() {
    if (this.reconnectTimer || this.closedByUser || !this.url) return;
    const delay = RECONNECT_DELAYS[Math.min(this.attempt, RECONNECT_DELAYS.length - 1)];
    this.attempt += 1;
    this.reconnectTimer = setTimeout(() => { this.reconnectTimer = null; this.open(); }, delay);
  }

  private closeSocketOnly() {
    try { this.ws?.close(); } catch {}
    this.ws = null;
  }

  disconnect() {
    this.closedByUser = true;
    this.stopPing();
    if (this.reconnectTimer) { clearTimeout(this.reconnectTimer); this.reconnectTimer = null; }
    this.closeSocketOnly();
    this.session = null;
  }

  get connected() { return this.ws?.readyState === WebSocket.OPEN; }

  send(obj: Record<string, unknown>) {
    if (this.ws?.readyState === WebSocket.OPEN) {
      this.ws.send(JSON.stringify(obj));
    }
  }

  pair(code: string, nonce: string, device: string) {
    this.send({ type: 'pair', code, nonce, device });
  }
  key(k: string) { this.send({ type: 'key', key: k, session: this.session }); }
  pointer(dx: number, dy: number) { this.send({ type: 'pointer', dx, dy, session: this.session }); }
  click() { this.send({ type: 'click', session: this.session }); }
  scroll(dy: number) { this.send({ type: 'scroll', dy, session: this.session }); }
  text(t: string) { this.send({ type: 'text', text: t, session: this.session }); }
  volume(delta: number) { this.send({ type: 'volume', delta, session: this.session }); }
}

export const remoteSocket = new RemoteSocket();
