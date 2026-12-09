-- Pruebas pgTAP de disponibilidad en obtener_mapa_sede_auth:
-- devuelve capacidad y disponibles (capacidad - reservas de otras sedes) sin exponer otras sedes.

begin;
select plan(6);

create temp table _r0 as select public.crear_evento('Conferencia Mapa') as a;
create temp table _k as
  select (a->>'evento_id')::uuid as ea, a->>'clave_supervisor' as sa from _r0;

select private.aplicar_plantilla((select ea from _k), '{
  "izquierda": [
    {"numero": 1, "tramos": [{"tipo": "publico", "capacidad": 10}]},
    {"numero": 2, "tramos": [{"tipo": "publico", "capacidad": 10}]}
  ],
  "centro": [
    {"numero": 1, "tramos": [{"tipo": "publico", "capacidad": 10}]}
  ]
}'::jsonb);

select public.guardar_sectores((select sa from _k), '[
  {"seccion": "izquierda", "nombre": "Izquierda A", "fila_desde": 1, "fila_hasta": 2},
  {"seccion": "centro", "nombre": "Centro A", "fila_desde": 1, "fila_hasta": 1}
]'::jsonb);

select public.guardar_sesion((select sa from _k), 'Sab T18', now() + interval '1 day');

insert into public.sede (nombre) values ('Moreno T18'), ('Moron T18');
create temp table _s as
  select (select id from public.sede where nombre = 'Moreno T18') as moreno,
         (select id from public.sede where nombre = 'Moron T18') as moron;

select public.guardar_email_sede((select sa from _k), (select moreno from _s), 'moreno.t18@iglesia.org');
select public.guardar_email_sede((select sa from _k), (select moron from _s), 'moron.t18@iglesia.org');

create temp table _u as select gen_random_uuid() as uid_moreno, gen_random_uuid() as uid_moron;
insert into auth.users (id, email, aud, role, email_confirmed_at, encrypted_password)
values
  ((select uid_moreno from _u), 'moreno.t18@iglesia.org', 'authenticated', 'authenticated', now(), 'hash'),
  ((select uid_moron from _u), 'moron.t18@iglesia.org', 'authenticated', 'authenticated', now(), 'hash');

create function pg_temp.as_pastor(p_uid uuid, p_email text, p_sid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', p_uid::text,
    'email', p_email,
    'session_id', p_sid,
    'role', 'authenticated',
    'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint))
  )::text, true);
end;
$$;

select pg_temp.as_pastor((select uid_moron from _u), 'moron.t18@iglesia.org', 'sess-moron-18');
select public.confirmar_2fa_pastor();
select public.marcar_clave_pastor_definida();

select pg_temp.as_pastor((select uid_moreno from _u), 'moreno.t18@iglesia.org', 'sess-moreno-18');
select public.confirmar_2fa_pastor();
select public.marcar_clave_pastor_definida();

-- 1) Sin reservas: Izquierda A tiene capacidad 20 y disponibles 20.
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->0->>'capacidad')::int,
  20,
  'capacidad inicial del sector es 20'
);
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->0->>'disponibles')::int,
  20,
  'disponibles inicial del sector es 20'
);

-- 2) Morón reserva 7 en Izquierda A y Moreno reserva 5 en Izquierda A.
select pg_temp.as_pastor((select uid_moron from _u), 'moron.t18@iglesia.org', 'sess-moron-18');
select public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"izquierda","sesion":"Sab T18","cantidad":7,"sector":"Izquierda A"}]'::jsonb, '{"Sab T18"}');

select pg_temp.as_pastor((select uid_moreno from _u), 'moreno.t18@iglesia.org', 'sess-moreno-18');
select public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"izquierda","sesion":"Sab T18","cantidad":5,"sector":"Izquierda A"}]'::jsonb, '{"Sab T18"}');

select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->0->>'disponibles')::int,
  13,
  'disponibles descuenta solo otras sedes (20 - 7 = 13)'
);
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->0->>'asignado')::int,
  5,
  'asignado refleja lo propio de la sede'
);
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->0->>'agotado')::boolean,
  false,
  'no está agotado mientras queden lugares'
);

-- 3) Morón llena Centro A (10 de 10): para Moreno disponibles = 0.
select pg_temp.as_pastor((select uid_moron from _u), 'moron.t18@iglesia.org', 'sess-moron-18');
select public.guardar_reservas_sede_auth((select ea from _k),
  '[{"seccion":"izquierda","sesion":"Sab T18","cantidad":7,"sector":"Izquierda A"},{"seccion":"centro","sesion":"Sab T18","cantidad":10,"sector":"Centro A"}]'::jsonb,
  '{"Sab T18"}');

select pg_temp.as_pastor((select uid_moreno from _u), 'moreno.t18@iglesia.org', 'sess-moreno-18');
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->'sesiones'->0->'sectores'->1->>'disponibles')::int,
  0,
  'cuando otra sede llena el sector, disponibles es 0'
);

select * from finish();
rollback;
