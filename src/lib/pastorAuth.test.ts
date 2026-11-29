import { afterEach, describe, expect, it } from 'vitest';
import {
  esCodigoValido,
  esContrasenaValida,
  esEmailValido,
  firmarPaseLogin,
  ipDeRequest,
  leerCookie,
  limpiarLimites,
  normalizarEmail,
  verificarLimite,
  verificarPaseLogin,
} from './pastorAuth';

afterEach(() => limpiarLimites());

describe('pastorAuth', () => {
  it('normaliza y valida emails', () => {
    expect(normalizarEmail('  Pastor@Iglesia.ORG ')).toBe('pastor@iglesia.org');
    expect(normalizarEmail(null)).toBe('');
    expect(esEmailValido('pastor@iglesia.org')).toBe(true);
    expect(esEmailValido('invalido')).toBe(false);
    expect(esEmailValido('')).toBe(false);
  });

  it('valida códigos OTP de exactamente 6 dígitos', () => {
    expect(esCodigoValido('123456')).toBe(true);
    expect(esCodigoValido(' 004299 ')).toBe(true);
    expect(esCodigoValido('12345')).toBe(false);
    expect(esCodigoValido('12345a')).toBe(false);
    expect(esCodigoValido(123456)).toBe(false);
  });

  it('valida contraseñas de 8 a 128 caracteres', () => {
    expect(esContrasenaValida('1234567')).toBe(false);
    expect(esContrasenaValida('clave123')).toBe(true);
    expect(esContrasenaValida('a'.repeat(129))).toBe(false);
  });

  it('aplica rate limit y reinicia al vencer la ventana', () => {
    expect(verificarLimite('k', 2, 1000, 100)).toBe(true);
    expect(verificarLimite('k', 2, 1000, 200)).toBe(true);
    expect(verificarLimite('k', 2, 1000, 300)).toBe(false);
    expect(verificarLimite('k', 2, 1000, 1200)).toBe(true);
  });

  it('ipDeRequest prioriza x-vercel-forwarded-for / x-real-ip y toma el último hop de x-forwarded-for', () => {
    const rVercel = new Request('http://localhost', {
      headers: { 'x-forwarded-for': '1.1.1.1, 2.2.2.2', 'x-vercel-forwarded-for': '9.9.9.9' },
    });
    expect(ipDeRequest(rVercel)).toBe('9.9.9.9');

    const rSpoof = new Request('http://localhost', {
      headers: { 'x-forwarded-for': 'spoofed, 200.10.20.30' },
    });
    expect(ipDeRequest(rSpoof)).toBe('200.10.20.30');

    expect(ipDeRequest(new Request('http://localhost'))).toBe('local');
  });

  it('firma y verifica el pase de login efímero (rechaza expirado, manipulado o de otro email)', () => {
    const token = firmarPaseLogin('pastor@iglesia.org', 10_000);
    expect(verificarPaseLogin(token, 'PASTOR@IGLESIA.ORG', 15_000)).toBe(true);
    expect(verificarPaseLogin(token, 'otro@iglesia.org', 15_000)).toBe(false);
    expect(verificarPaseLogin(`${token}x`, 'pastor@iglesia.org', 15_000)).toBe(false);
    expect(verificarPaseLogin(token, 'pastor@iglesia.org', 10_000 + 11 * 60_000)).toBe(false);
  });

  it('leerCookie extrae solo la cookie buscada y tolera codificación malformada', () => {
    const req = new Request('http://localhost', { headers: { cookie: 'a=1; icc_pwd_ok=abc%2E123; rota=%ZZ; b=2' } });
    expect(leerCookie(req, 'icc_pwd_ok')).toBe('abc.123');
    expect(leerCookie(req, 'rota')).toBeNull();
    expect(leerCookie(req, 'otra')).toBeNull();
  });
});
