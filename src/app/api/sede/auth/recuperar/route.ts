import { NextResponse } from 'next/server';
import { esEmailValido, ipDeRequest, normalizarEmail, verificarLimite } from '@/lib/pastorAuth';
import { crearSupabaseSinCookies } from '@/lib/supabaseServer';

export async function POST(req: Request) {
  let cuerpo: { email?: unknown };
  try {
    cuerpo = (await req.json()) as { email?: unknown };
  } catch {
    return NextResponse.json({ ok: false, error: 'DATOS_INVALIDOS', mensaje: 'Ingresá un email válido.' }, { status: 400 });
  }

  const email = normalizarEmail(cuerpo.email);
  if (!esEmailValido(email)) {
    return NextResponse.json({ ok: false, error: 'EMAIL_INVALIDO', mensaje: 'Ingresá un email válido.' }, { status: 400 });
  }

  const ip = ipDeRequest(req);
  if (!verificarLimite(`recuperar:${ip}:${email}`, 5, 15 * 60_000) || !verificarLimite(`recuperar:email:${email}`, 10, 15 * 60_000)) {
    return NextResponse.json(
      { ok: false, error: 'DEMASIADOS_INTENTOS', mensaje: 'Demasiados intentos. Esperá unos minutos.' },
      { status: 429 },
    );
  }

  const supabase = crearSupabaseSinCookies();
  const { data } = await supabase.rpc('estado_email_pastor', { p_email: email });
  const estado = (data ?? {}) as { autorizado?: boolean };

  // Si está autorizado envía OTP; ante error de envío avisa para no dejar al usuario esperando un mail que no salió.
  if (estado.autorizado) {
    const { error: otpError } = await supabase.auth.signInWithOtp({ email, options: { shouldCreateUser: true } });
    if (otpError) {
      return NextResponse.json(
        { ok: false, error: 'ENVIO_FALLIDO', mensaje: 'No pudimos enviar el código de recuperación. Probá en un minuto.' },
        { status: 500 },
      );
    }
  }

  return NextResponse.json({ ok: true, paso: 'codigo_recuperacion' });
}
