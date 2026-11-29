import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { COOKIE_PASE_LOGIN, firmarPaseLogin, limpiarLimites } from '@/lib/pastorAuth';

const mockServidor = {
  rpc: vi.fn(),
  auth: {
    verifyOtp: vi.fn(),
    updateUser: vi.fn(),
    signOut: vi.fn(),
  },
};

const mockSinCookies = {
  rpc: vi.fn(),
  auth: {
    signInWithPassword: vi.fn(),
    signInWithOtp: vi.fn(),
  },
};

vi.mock('@/lib/supabaseServer', () => ({
  crearSupabaseServidor: vi.fn(async () => mockServidor),
  crearSupabaseSinCookies: vi.fn(() => mockSinCookies),
}));

import { POST as iniciar } from './iniciar/route';
import { POST as login } from './login/route';
import { POST as recuperar } from './recuperar/route';
import { POST as verificarCodigo } from './verificar-codigo/route';
import { POST as definirClave } from './definir-clave/route';
import { POST as salir } from './salir/route';

function reqJson(body: unknown, headers: Record<string, string> = {}) {
  return new Request('http://localhost/api/sede/auth', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(body),
  });
}

beforeEach(() => {
  limpiarLimites();
  vi.clearAllMocks();
});

afterEach(() => limpiarLimites());

describe('API Auth Pastor + 2FA', () => {
  it('iniciar: rechaza email fuera de la lista blanca (403)', async () => {
    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: false, cuenta_activa: false }, error: null });
    const res = await iniciar(reqJson({ email: 'intruso@gmail.com' }));
    expect(res.status).toBe(403);
    expect((await res.json()).error).toBe('NO_AUTORIZADO');
    expect(mockSinCookies.auth.signInWithOtp).not.toHaveBeenCalled();
  });

  it('iniciar: primera vez manda código OTP y pide activación', async () => {
    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: true, cuenta_activa: false }, error: null });
    mockSinCookies.auth.signInWithOtp.mockResolvedValue({ error: null });
    const res = await iniciar(reqJson({ email: 'pastor@iglesia.org' }));
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true, paso: 'codigo_activacion' });
    expect(mockSinCookies.auth.signInWithOtp).toHaveBeenCalledWith({
      email: 'pastor@iglesia.org',
      options: { shouldCreateUser: true },
    });
  });

  it('iniciar: cuenta activa pasa directo a pedir contraseña sin mandar OTP aún', async () => {
    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: true, cuenta_activa: true }, error: null });
    const res = await iniciar(reqJson({ email: 'pastor@iglesia.org' }));
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true, paso: 'contrasena' });
    expect(mockSinCookies.auth.signInWithOtp).not.toHaveBeenCalled();
  });

  it('login: valida contraseña, dispara OTP 2FA y emite cookie HttpOnly firmada icc_pwd_ok', async () => {
    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: true }, error: null });
    mockSinCookies.auth.signInWithPassword.mockResolvedValue({ error: null });
    mockSinCookies.auth.signInWithOtp.mockResolvedValue({ error: null });

    const res = await login(reqJson({ email: 'pastor@iglesia.org', password: 'mi-password-123' }));
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true, paso: 'codigo_2fa' });
    expect(res.headers.get('set-cookie')).toContain(`${COOKIE_PASE_LOGIN}=`);
    expect(res.headers.get('set-cookie')).toContain('HttpOnly');
    expect(mockServidor.rpc).not.toHaveBeenCalled();
  });

  it('login: si la contraseña falla devuelve 401 y no manda OTP ni cookie', async () => {
    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: true }, error: null });
    mockSinCookies.auth.signInWithPassword.mockResolvedValue({ error: { message: 'Invalid' } });

    const res = await login(reqJson({ email: 'pastor@iglesia.org', password: 'mal' }));
    expect(res.status).toBe(401);
    expect(res.headers.get('set-cookie')).toBeNull();
    expect(mockSinCookies.auth.signInWithOtp).not.toHaveBeenCalled();
  });

  it('recuperar: valida email, envía OTP si está autorizado, propaga fallo 500 y aplica rate limit 429', async () => {
    const malo = await recuperar(reqJson({ email: 'no-es-email' }));
    expect(malo.status).toBe(400);

    mockSinCookies.rpc.mockResolvedValueOnce({ data: { autorizado: false }, error: null });
    const noAut = await recuperar(reqJson({ email: 'intruso@iglesia.org' }));
    expect(noAut.status).toBe(200);
    expect(mockSinCookies.auth.signInWithOtp).not.toHaveBeenCalled();

    mockSinCookies.rpc.mockResolvedValueOnce({ data: { autorizado: true }, error: null });
    mockSinCookies.auth.signInWithOtp.mockResolvedValueOnce({ error: { message: 'SMTP down' } });
    const fallo = await recuperar(reqJson({ email: 'pastor@iglesia.org' }));
    expect(fallo.status).toBe(500);

    mockSinCookies.rpc.mockResolvedValue({ data: { autorizado: true }, error: null });
    mockSinCookies.auth.signInWithOtp.mockResolvedValue({ error: null });
    for (let i = 0; i < 4; i++) {
      const r = await recuperar(reqJson({ email: 'pastor@iglesia.org' }));
      expect(r.status).toBe(200);
    }
    const limitado = await recuperar(reqJson({ email: 'pastor@iglesia.org' }));
    expect(limitado.status).toBe(429);
  });

  it('verificar-codigo: exige pase firmado en modo login (bloquea bypass de contraseña) y confirma 2FA', async () => {
    const malo = await verificarCodigo(reqJson({ email: 'pastor@iglesia.org', codigo: '123', modo: 'login' }));
    expect(malo.status).toBe(400);

    // Sin cookie icc_pwd_ok -> 401 CONTRASENA_REQUERIDA (no permite usar OTP de recuperación como login)
    const sinPase = await verificarCodigo(reqJson({ email: 'pastor@iglesia.org', codigo: '123456', modo: 'login' }));
    expect(sinPase.status).toBe(401);
    expect((await sinPase.json()).error).toBe('CONTRASENA_REQUERIDA');
    expect(mockServidor.auth.verifyOtp).not.toHaveBeenCalled();

    const paseValido = `${COOKIE_PASE_LOGIN}=${encodeURIComponent(firmarPaseLogin('pastor@iglesia.org'))}`;

    mockServidor.auth.verifyOtp.mockResolvedValue({ error: null });
    mockServidor.rpc.mockResolvedValue({ data: { success: false, error: 'OTP_REQUERIDO' }, error: null });
    const rechazado = await verificarCodigo(
      reqJson({ email: 'pastor@iglesia.org', codigo: '123456', modo: 'login' }, { cookie: paseValido }),
    );
    expect(rechazado.status).toBe(403);
    expect(mockServidor.auth.signOut).toHaveBeenCalledTimes(1);

    mockServidor.rpc.mockResolvedValue({ data: { success: true }, error: null });
    const okLogin = await verificarCodigo(
      reqJson({ email: 'pastor@iglesia.org', codigo: '123456', modo: 'login' }, { cookie: paseValido }),
    );
    expect(okLogin.status).toBe(200);
    expect(await okLogin.json()).toEqual({ ok: true, requiereContrasena: false });
    expect(okLogin.headers.get('set-cookie')).toContain('Max-Age=0');

    // modo='activacion' sobre cuenta ya activa es rechazado (evita saltear icc_pwd_ok)
    mockSinCookies.rpc.mockResolvedValueOnce({ data: { autorizado: true, cuenta_activa: true }, error: null });
    const actActiva = await verificarCodigo(reqJson({ email: 'pastor@iglesia.org', codigo: '123456', modo: 'activacion' }));
    expect(actActiva.status).toBe(401);
    expect((await actActiva.json()).error).toBe('CONTRASENA_REQUERIDA');

    mockSinCookies.rpc.mockResolvedValueOnce({ data: { autorizado: true, cuenta_activa: false }, error: null });
    const okAct = await verificarCodigo(reqJson({ email: 'pastor@iglesia.org', codigo: '123456', modo: 'activacion' }));
    expect(okAct.status).toBe(200);
    expect(await okAct.json()).toEqual({ ok: true, requiereContrasena: true });
  });

  it('definir-clave: exige 8 chars, valida sesion_2fa_valida, actualiza clave y verifica marcar_clave_pastor_definida', async () => {
    const corta = await definirClave(reqJson({ password: '1234567' }));
    expect(corta.status).toBe(400);

    mockServidor.rpc.mockResolvedValueOnce({ data: null, error: { message: 'DOS_FACTORES_REQUERIDO' } });
    const sin2fa = await definirClave(reqJson({ password: 'password-segura' }));
    expect(sin2fa.status).toBe(401);
    expect(mockServidor.rpc).toHaveBeenCalledWith('sesion_2fa_valida');
    expect(mockServidor.auth.updateUser).not.toHaveBeenCalled();

    // Si marcar_clave_pastor_definida falla -> 500 (no responde 200 silenciosamente)
    mockServidor.rpc
      .mockResolvedValueOnce({ data: { success: true }, error: null })
      .mockResolvedValueOnce({ data: null, error: { message: 'DB error' } });
    mockServidor.auth.updateUser.mockResolvedValueOnce({ error: null });
    const falloMarca = await definirClave(reqJson({ password: 'password-segura' }));
    expect(falloMarca.status).toBe(500);

    mockServidor.rpc
      .mockResolvedValueOnce({ data: { success: true }, error: null })
      .mockResolvedValueOnce({ data: { success: true }, error: null });
    mockServidor.auth.updateUser.mockResolvedValueOnce({ error: null });
    const ok = await definirClave(reqJson({ password: 'password-segura' }));
    expect(ok.status).toBe(200);
    expect(mockServidor.auth.updateUser).toHaveBeenLastCalledWith({ password: 'password-segura' });
    expect(mockServidor.rpc).toHaveBeenLastCalledWith('marcar_clave_pastor_definida');
  });

  it('salir: revoca 2FA en Postgres y cierra sesión', async () => {
    mockServidor.rpc.mockResolvedValue({ data: { success: true }, error: null });
    mockServidor.auth.signOut.mockResolvedValue({ error: null });
    const res = await salir();
    expect(res.status).toBe(200);
    expect(mockServidor.rpc).toHaveBeenCalledWith('revocar_2fa_pastor');
    expect(mockServidor.auth.signOut).toHaveBeenCalledTimes(1);
  });
});
