-- El pastor autenticado (2FA) carga las reservas de su sede (guardar_reservas_sede_auth) y el Excel no pisa otras sedes.
begin;
select plan(14);

-- Centro: 10 públicos. Dos sesiones.
create temp table _r0 as select public.crear_evento('Pastor reservas') as a;
create temp table _k as
  select (a->>'evento_id')::uuid as ea, a->>'clave_supervisor' as sa from _r0;
select private.aplicar_plantilla((select ea from _k),
  '{"centro":[{"numero":1,"tramos":[{"tipo":"publico","capacidad":10}]}]}'::jsonb);
select public.guardar_sesion((select sa from _k), 'Sab T17', now() + interval '3 hours');
select public.guardar_sesion((select sa from _k), 'Dom T17', now() + interval '1 day');

insert into public.sede (nombre) values ('Catan T17'), ('Lomas T17');
create temp table _s as
  select (select id from public.sede where nombre = 'Catan T17') as catan,
         (select id from public.sede where nombre = 'Lomas T17') as lomas;

select public.guardar_email_sede((select sa from _k), (select catan from _s), 'catan.t17@iglesia.org');

create temp table _u as select gen_random_uuid() as uid;
insert into auth.users (id, email, aud, role, email_confirmed_at, encrypted_password)
values ((select uid from _u), 'catan.t17@iglesia.org', 'authenticated', 'authenticated', now(), 'hash');

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select uid::text from _u),
  'email', 'catan.t17@iglesia.org',
  'session_id', 'sess-t17',
  'role', 'authenticated',
  'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint))
)::text, true);
select public.confirmar_2fa_pastor();
select public.marcar_clave_pastor_definida();

-- Lomas la carga el supervisor; el pastor de Catán carga la suya.
select public.importar_reservas((select sa from _k),
  '[{"sede":"Lomas T17","seccion":"centro","sesion":"Sab T17","cantidad":4}]'::jsonb);

select is(public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"centro","sesion":"Sab T17","cantidad":5}]'::jsonb, '{"Sab T17"}'),
  '{"success":true,"sedes_nuevas":[],"reservas":1}'::jsonb, 'el pastor guarda su reserva');
select is((select count(*)::int from public.reserva where sede_id = (select lomas from _s)), 1, 'la reserva de Lomas sigue');
select is((select jsonb_agg(r->>'sede' order by r->>'sede')
             from jsonb_array_elements(public.obtener_reservas((select sa from _k))->'sesiones'->0->'reservas') r),
  '["Catan T17", "Lomas T17"]'::jsonb, 'el supervisor ve las reservas de las dos sedes');

-- El nombre de sede de las filas se ignora: no puede escribir en otra sede.
select public.guardar_reservas_sede_auth((select ea from _k),
  '[{"sede":"Lomas T17","seccion":"centro","sesion":"Sab T17","cantidad":3}]'::jsonb, '{"Sab T17"}');
select is((select cantidad from public.reserva where sede_id = (select catan from _s)), 3, 'la fila quedó en la sede del pastor');
select is((select cantidad from public.reserva where sede_id = (select lomas from _s)), 4, 'Lomas no se tocó');

-- Capacidad: cuenta lo de las otras sedes (7 + 4 > 10).
select is(public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"centro","sesion":"Sab T17","cantidad":7}]'::jsonb, '{"Sab T17"}')->'errores'->0->>'motivo',
  'Excede la capacidad de centro en Sab T17: 11 > 10', 'la capacidad suma a las otras sedes');
select is((select cantidad from public.reserva where sede_id = (select catan from _s)), 3, 'el rechazo no escribió');

-- Excel/CSV del supervisor: sólo pisa las sedes que trae.
select public.importar_reservas((select sa from _k),
  '[{"sede":"Lomas T17","seccion":"centro","sesion":"Sab T17","cantidad":2}]'::jsonb);
select is((select cantidad from public.reserva where sede_id = (select lomas from _s)), 2, 'el Excel reemplazó a Lomas');
select is((select cantidad from public.reserva where sede_id = (select catan from _s)), 3, 'y no pisó a Catán');

-- Vaciar la propia sede.
select is(public.guardar_reservas_sede_auth((select ea from _k), '[]'::jsonb, '{"Sab T17"}')->>'success', 'true', 'el pastor vacía su sesión');
select is((select count(*)::int from public.reserva where sede_id = (select catan from _s)), 0, 'Catán sin reservas');
select is((select count(*)::int from public.reserva where sede_id = (select lomas from _s)), 1, 'Lomas sigue');

-- Fecha límite vencida y sin sesión autenticada.
update public.evento set fecha_limite = now() - interval '1 minute' where id = (select ea from _k);
select is(public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"centro","sesion":"Sab T17","cantidad":1}]'::jsonb, '{"Sab T17"}'),
  '{"success":false,"error":"FECHA_LIMITE_VENCIDA"}'::jsonb, 'vencida la fecha límite no se guarda');

select set_config('request.jwt.claims', '', true);
select throws_ok(format($f$select public.guardar_reservas_sede_auth(%L::uuid, '[]'::jsonb)$f$, (select ea from _k)),
  null, 'NO_AUTENTICADO', 'sin JWT autenticado rechaza');

select * from finish();
rollback;
