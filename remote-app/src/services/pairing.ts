// QR payload: asahitv://pair?host=<ip>&port=<port>&code=<6digits>&nonce=<token>
export interface PairingInfo {
  host: string;
  port: number;
  code: string;
  nonce: string;
  wsUrl: string;
}

export function parsePairingPayload(raw: string): PairingInfo | null {
  try {
    const url = new URL(raw);
    if (url.protocol !== 'asahitv:' || url.hostname !== 'pair') return null;
    const host = url.searchParams.get('host') || '';
    const port = parseInt(url.searchParams.get('port') || '8765', 10);
    const code = url.searchParams.get('code') || '';
    const nonce = url.searchParams.get('nonce') || '';
    if (!host || !code) return null;
    return { host, port, code, nonce, wsUrl: `ws://${host}:${port}` };
  } catch {
    return null;
  }
}
