import { createHmac, timingSafeEqual } from 'node:crypto';

const RE_EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const RE_CODIGO = /^\d{6}$/;

export const LARGO_MIN_CLAVE = 8;
export const LARGO_MAX_CLAVE = 128;
export const COOKIE_PASE_LOGIN = 'icc_pwd_ok';
const MAX_CUBETAS = 500;
const TTL_PASE_MS = 10 * 60_000;

export function normalizarEmail(valor: unknown): string {
  return typeof valor === 'string' ? valor.trim().toLowerCase() : '';
}

export function esEmailValido(email: string): boolean {
  return email.length > 0 && email.length <= 254 && RE_EMAIL.test(email);
}

export function esCodigoValido(valor: unknown): valor is string {
  return typeof valor === 'string' && RE_CODIGO.test(valor.trim());
}

export function esContrasenaValida(valor: unknown): valor is string {
  return typeof valor === 'string' && valor.length >= LARGO_MIN_CLAVE && valor.length <= LARGO_MAX_CLAVE;
}

/**
 * Rate limiter en memoria por clave (IP/email) como defensa adicional al límite de Supabase Auth.
 * Purga entradas vencidas para evitar crecimiento indefinido del Map.
 */
type Cubeta = { intentos: number; venceEn: number };
const cubetas = new Map<string, Cubeta>();

function purgarVencidas(ahora: number): void {
  if (cubetas.size < MAX_CUBETAS) return;
  for (const [k, v] of cubetas.entries()) {
    if (v.venceEn <= ahora) cubetas.delete(k);
  }
}

export function verificarLimite(clave: string, maxIntentos = 10, ventanaMs = 10 * 60_000, ahora = Date.now()): boolean {
  purgarVencidas(ahora);
  const actual = cubetas.get(clave);
  if (!actual || actual.venceEn <= ahora) {
    cubetas.set(clave, { intentos: 1, venceEn: ahora + ventanaMs });
    return true;
  }
  if (actual.intentos >= maxIntentos) return false;
  actual.intentos += 1;
  return true;
}

export function limpiarLimites(): void {
  cubetas.clear();
}

/**
 * Prioriza cabeceras de proxy confiables (Vercel / x-real-ip) y toma el último hop de x-forwarded-for
 * en vez del primero (que puede ser falsificado por el cliente).
 */
export function ipDeRequest(req: Request): string {
  const vercelFwd = req.headers.get('x-vercel-forwarded-for');
  if (vercelFwd) {
    const partes = vercelFwd.split(',').map((s) => s.trim()).filter(Boolean);
    if (partes.length > 0) return partes[partes.length - 1];
  }
  const realIp = req.headers.get('x-real-ip')?.trim();
  if (realIp) return realIp;
  const fwd = req.headers.get('x-forwarded-for');
  if (fwd) {
    const partes = fwd.split(',').map((s) => s.trim()).filter(Boolean);
    if (partes.length > 0) return partes[partes.length - 1];
  }
  return 'local';
}

function secretoPase(): string {
  const secreto = process.env.PASTOR_AUTH_SECRET || process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (secreto) return secreto;
  if (process.env.NODE_ENV === 'production') {
    throw new Error('Falta configurar PASTOR_AUTH_SECRET en producción.');
  }
  return 'icc-dev-pase-secret';
}

/** Firma un pase efímero (10 min) que prueba que el pastor ya superó el primer factor (contraseña). */
export function firmarPaseLogin(email: string, ahora = Date.now()): string {
  const exp = ahora + TTL_PASE_MS;
  const payload = `${normalizarEmail(email)}|${exp}`;
  const sig = createHmac('sha256', secretoPase()).update(payload).digest('hex');
  return `${Buffer.from(payload, 'utf8').toString('base64url')}.${sig}`;
}

export function verificarPaseLogin(token: string | null | undefined, email: string, ahora = Date.now()): boolean {
  if (!token) return false;
  const dot = token.indexOf('.');
  if (dot <= 0) return false;
  const payloadB64 = token.slice(0, dot);
  const sig = token.slice(dot + 1);
  let payload: string;
  try {
    payload = Buffer.from(payloadB64, 'base64url').toString('utf8');
  } catch {
    return false;
  }
  const esperado = createHmac('sha256', secretoPase()).update(payload).digest('hex');
  const bufA = Buffer.from(sig, 'utf8');
  const bufB = Buffer.from(esperado, 'utf8');
  if (bufA.length !== bufB.length || !timingSafeEqual(bufA, bufB)) return false;

  const sep = payload.lastIndexOf('|');
  if (sep <= 0) return false;
  const emailToken = payload.slice(0, sep);
  const exp = Number(payload.slice(sep + 1));
  return emailToken === normalizarEmail(email) && Number.isFinite(exp) && exp > ahora;
}

export function leerCookie(req: Request, nombre: string): string | null {
  const header = req.headers.get('cookie');
  if (!header) return null;
  for (const parte of header.split(';')) {
    const idx = parte.indexOf('=');
    if (idx <= 0) continue;
    if (parte.slice(0, idx).trim() === nombre) {
      try {
        return decodeURIComponent(parte.slice(idx + 1).trim());
      } catch {
        return null;
      }
    }
  }
  return null;
}
