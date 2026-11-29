-- Pruebas pgTAP de hardening: clave_definida_en en importar_emails_sedes,
-- bloqueo CLAVE_PENDIENTE antes de definir clave, y fin_at en guardar_sesion / obtener_reservas.

begin;
select plan(12);

create temp table _r0 as select public.crear_evento('Hardening Test') as a;
create temp table _k as
  select (a->>'evento_id')::uuid as ea, a->>'clave_supervisor' as ks from _r0;

insert into public.sede (nombre) values ('Sede Alpha'), ('Sede Beta');
create temp table _s as
  select (select id from public.sede where nombre = 'Sede Alpha') as alpha,
         (select id from public.sede where nombre = 'Sede Beta') as beta;

select public.guardar_email_sede((select ks from _k), (select alpha from _s), 'alpha@iglesia.org');
select public.guardar_email_sede((select ks from _k), (select beta from _s), 'beta@iglesia.org');

create temp table _u as select gen_random_uuid() as uid;
insert into auth.users (id, email, aud, role, email_confirmed_at, encrypted_password)
values ((select uid from _u), 'alpha@iglesia.org', 'authenticated', 'authenticated', now(), 'hash');

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select uid from _u)::text,
  'email', 'alpha@iglesia.org',
  'session_id', 'sess-h1',
  'role', 'authenticated',
  'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint))
)::text, true);

select is(public.confirmar_2fa_pastor()->>'success', 'true', 'confirma 2FA con OTP reciente');

-- Antes de definir contraseña: sesion_2fa_valida funciona, pero obtener_eventos_pastor bloquea con CLAVE_PENDIENTE
select is(public.sesion_2fa_valida()->>'success', 'true', 'sesion_2fa_valida aprueba 2FA aun sin clave definida');
select throws_ok(
  $$select public.obtener_eventos_pastor()$$,
  null, 'CLAVE_PENDIENTE',
  'obtener_eventos_pastor bloquea acceso a /sede hasta definir contraseña'
);

-- Tras marcar_clave_pastor_definida: se habilita obtener_eventos_pastor y cuenta_activa pasa a true
select is(public.marcar_clave_pastor_definida()->>'success', 'true', 'marcar_clave_pastor_definida marca la clave');
select is(public.obtener_eventos_pastor()->'sede'->>'nombre', 'Sede Alpha', 'obtener_eventos_pastor habilitado tras definir clave');
select is((public.estado_email_pastor('alpha@iglesia.org')->>'cuenta_activa')::boolean, true, 'cuenta_activa es true tras definir clave');

-- Reimportar planilla manteniendo alpha@iglesia.org y cambiando beta -> beta2@iglesia.org:
-- Primero marcamos clave_definida_en en Sede Beta para verificar que cambiar el email realmente la resetea.
update public.sede_pastor set clave_definida_en = now() where sede_id = (select beta from _s);

-- alpha DEBE conservar clave_definida_en; beta DEBE pasar de true a false.
select is(
  public.importar_emails_sedes(
    (select ks from _k),
    '[{"sede":"Sede Alpha","email":"alpha@iglesia.org"},{"sede":"Sede Beta","email":"beta2@iglesia.org"}]'::jsonb,
    false
  )->>'success',
  'true',
  'importar_emails_sedes aplica lote con sede sin cambios y sede cambiada'
);
select is(
  (public.estado_email_pastor('alpha@iglesia.org')->>'cuenta_activa')::boolean,
  true,
  'importar_emails_sedes preserva clave_definida_en cuando el email no cambia'
);
select is(
  (public.estado_email_pastor('beta2@iglesia.org')->>'cuenta_activa')::boolean,
  false,
  'importar_emails_sedes resetea clave_definida_en cuando el email cambia'
);

-- guardar_sesion con fin_at: rechaza fin <= inicio, acepta fin > inicio y obtener_reservas devuelve fin_at
select is(
  public.guardar_sesion((select ks from _k), 'Ev Malo', '2026-11-30T19:00:00-03:00', '2026-11-30T19:00:00-03:00')->>'error',
  'FIN_INVALIDO',
  'guardar_sesion rechaza fin_at igual o anterior a inicio_at'
);
select is(
  public.guardar_sesion((select ks from _k), 'Ev Bueno', '2026-11-30T19:00:00-03:00', '2026-11-30T21:30:00-03:00')->>'success',
  'true',
  'guardar_sesion guarda fin_at valido'
);
select ok(
  (public.obtener_reservas((select ks from _k))->'sesiones'->0->>'fin_at') is not null,
  'obtener_reservas incluye fin_at en las sesiones'
);

select * from finish();
rollback;
