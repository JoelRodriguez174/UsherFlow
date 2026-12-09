-- Pruebas pgTAP de 20261209000100_limpiar_legacy_sede_y_preferencias.sql:
-- 1) verifica eliminación de tablas y RPCs legacy y privilegios EXECUTE tras recrear RPCs vigentes;
-- 2) conserva la cobertura contractual de obtener_mapa_sede_auth (claves JSON, EVENTO_INVALIDO,
--    aislamiento entre eventos, privacidad entre sedes, bordes de abierto/fecha_limite y agotado).

begin;
select plan(30);

-- ---------------------------------------------------------------------------
-- 1. Tablas y funciones legacy eliminadas
-- ---------------------------------------------------------------------------
select hasnt_table('public', 'preferencia', 'public.preferencia fue eliminada');
select hasnt_table('public', 'acceso_sede', 'public.acceso_sede fue eliminada');

select hasnt_function('public', 'generar_acceso_sede', array['text', 'uuid', 'boolean'], 'generar_acceso_sede fue eliminada');
select hasnt_function('public', 'obtener_mapa_sede', array['text'], 'obtener_mapa_sede fue eliminada');
select hasnt_function('public', 'guardar_preferencias', array['text', 'bigint[]'], 'guardar_preferencias fue eliminada');
select hasnt_function('public', 'guardar_reservas_sede', array['text', 'jsonb', 'text[]'], 'guardar_reservas_sede fue eliminada');
select hasnt_function('public', 'obtener_reservas_sede', array['text'], 'obtener_reservas_sede fue eliminada');
select hasnt_function('private', 'sede_de_clave', array['text'], 'private.sede_de_clave fue eliminada');

-- ---------------------------------------------------------------------------
-- 2. Privilegios EXECUTE de las 3 RPCs recreadas
-- ---------------------------------------------------------------------------
select ok(
  has_function_privilege('authenticated', 'public.obtener_mapa_sede_auth(uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.obtener_mapa_sede_auth(uuid)', 'EXECUTE')
  and not has_function_privilege('public', 'public.obtener_mapa_sede_auth(uuid)', 'EXECUTE'),
  'obtener_mapa_sede_auth solo ejecutable por authenticated'
);
select ok(
  has_function_privilege('anon', 'public.guardar_sectores(text, jsonb)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.guardar_sectores(text, jsonb)', 'EXECUTE')
  and not has_function_privilege('public', 'public.guardar_sectores(text, jsonb)', 'EXECUTE'),
  'guardar_sectores ejecutable por anon y authenticated (no PUBLIC)'
);
select ok(
  has_function_privilege('anon', 'public.obtener_mapa_supervisor(text)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.obtener_mapa_supervisor(text)', 'EXECUTE')
  and not has_function_privilege('public', 'public.obtener_mapa_supervisor(text)', 'EXECUTE'),
  'obtener_mapa_supervisor ejecutable por anon y authenticated (no PUBLIC)'
);

-- ---------------------------------------------------------------------------
-- 3. Setup: evento A (con sectores y 2 sesiones) + evento B vacío + 2 sedes
-- ---------------------------------------------------------------------------
create temp table _r0 as
  select public.crear_evento('Limpieza A T22') as a,
         public.crear_evento('Limpieza B T22') as b;
create temp table _k as
  select (a->>'evento_id')::uuid as ea, a->>'clave_supervisor' as ksa,
         (b->>'evento_id')::uuid as eb, b->>'clave_supervisor' as ksb
    from _r0;

select private.aplicar_plantilla((select ea from _k), '{
  "centro": [{"numero": 1, "tramos": [{"tipo": "publico", "capacidad": 10}]}]
}'::jsonb);

select is(
  public.guardar_sectores((select ksa from _k), '[{"seccion":"centro","nombre":"Centro A","fila_desde":1,"fila_hasta":1}]'::jsonb)->>'success',
  'true',
  'guardar_sectores funciona sin tabla preferencia'
);

select public.guardar_sesion((select ksa from _k), 'Sab T22', now() + interval '1 day');
select public.guardar_sesion((select ksa from _k), 'Dom T22', now() + interval '2 days');

insert into public.sede (nombre) values ('Catán T22'), ('Lomas Privada T22');
create temp table _s as
  select (select id from public.sede where nombre = 'Catán T22') as catan,
         (select id from public.sede where nombre = 'Lomas Privada T22') as lomas;

select public.guardar_email_sede((select ksa from _k), (select catan from _s), 'catan.t22@iglesia.org');

-- obtener_mapa_supervisor sin clave_acceso ni preferencias
create temp table _ms_full as select public.obtener_mapa_supervisor((select ksa from _k)) as r;
create temp table _ms as
  select e as sede
    from jsonb_array_elements((select r->'sedes' from _ms_full)) e
   where e->>'sede_id' = (select catan::text from _s);

select is((select r->>'success' from _ms_full), 'true', 'obtener_mapa_supervisor devuelve success=true');
select ok(
  not ((select sede from _ms) ? 'clave_acceso') and not ((select sede from _ms) ? 'preferencias'),
  'obtener_mapa_supervisor no devuelve clave_acceso ni preferencias'
);
select ok(
  ((select sede from _ms) ? 'email_autorizado') and ((select sede from _ms) ? 'cuenta_activa'),
  'obtener_mapa_supervisor conserva email_autorizado y cuenta_activa'
);

-- Autenticar pastor de Catán con 2FA + clave definida
create temp table _u22 as select gen_random_uuid() as uid;
insert into auth.users (id, email, aud, role, email_confirmed_at, encrypted_password)
values ((select uid from _u22), 'catan.t22@iglesia.org', 'authenticated', 'authenticated', now(), 'hash');
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select uid::text from _u22),
  'email', 'catan.t22@iglesia.org',
  'session_id', 'sess-t22',
  'role', 'authenticated',
  'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', extract(epoch from now())::bigint))
)::text, true);
select public.confirmar_2fa_pastor();
select public.marcar_clave_pastor_definida();

-- ---------------------------------------------------------------------------
-- 4. Contrato de obtener_mapa_sede_auth: claves, EVENTO_INVALIDO, aislamiento, privacidad, abierto y agotado
-- ---------------------------------------------------------------------------
-- Lomas reserva 7 en Sab (con sector) y 10 en Dom (sin sector, Etapa 2)
select public.importar_reservas((select ksa from _k), '[
  {"sede":"Lomas Privada T22","seccion":"centro","sesion":"Sab T22","cantidad":7,"sector":"Centro A"},
  {"sede":"Lomas Privada T22","seccion":"centro","sesion":"Dom T22","cantidad":10}
]'::jsonb);
-- Catán reserva 3 en Sab (7 + 3 = 10 = capacidad -> agotado=true)
select public.guardar_reservas_sede_auth(
  (select ea from _k),
  '[{"seccion":"centro","sesion":"Sab T22","cantidad":3,"sector":"Centro A"}]'::jsonb,
  '{"Sab T22"}'
);

create temp table _ma as select public.obtener_mapa_sede_auth((select ea from _k)) as r;

select is((select r->>'success' from _ma), 'true', 'obtener_mapa_sede_auth devuelve success=true');
select is(
  (select array_agg(k order by k) from jsonb_object_keys((select r from _ma)) k),
  array['abierto', 'fecha_limite', 'sectores', 'sede', 'sesiones', 'success'],
  'obtener_mapa_sede_auth tiene exactamente las 6 claves esperadas (sin preferencias)'
);
select ok(
  position('Lomas Privada T22' in (select r::text from _ma)) = 0
  and position((select lomas::text from _s) in (select r::text from _ma)) = 0,
  'obtener_mapa_sede_auth no filtra nombre ni id de otras sedes'
);
select is(
  ((select r->'sesiones'->0->'sectores'->0->>'agotado' from _ma))::boolean,
  true,
  'suma de dos sedes (7 + 3 = 10) marca agotado=true'
);
select is(
  ((select r->'sesiones'->0->'sectores'->0->>'asignado' from _ma))::int,
  3,
  'asignado refleja solo los lugares propios de Catán'
);
select is(
  ((select r->'sesiones'->1->'sectores'->0->>'agotado' from _ma))::boolean,
  false,
  'reservas sin sector (Etapa 2) no agotan sectores'
);
select is(
  ((select r->'sesiones'->1->'sectores'->0->>'asignado' from _ma))::int,
  0,
  'en la segunda sesión sin reservas propias asignado es 0'
);

-- EVENTO_INVALIDO (nulo e inexistente)
select is(
  public.obtener_mapa_sede_auth(null)->>'error',
  'EVENTO_INVALIDO',
  'obtener_mapa_sede_auth con evento null devuelve EVENTO_INVALIDO'
);
select is(
  public.obtener_mapa_sede_auth(gen_random_uuid())->>'error',
  'EVENTO_INVALIDO',
  'obtener_mapa_sede_auth con evento inexistente devuelve EVENTO_INVALIDO'
);
select is(
  public.guardar_reservas_sede_auth(null, '[]'::jsonb)->>'error',
  'EVENTO_INVALIDO',
  'guardar_reservas_sede_auth con evento null devuelve EVENTO_INVALIDO'
);

-- Aislamiento evento B vacío
create temp table _mb as select public.obtener_mapa_sede_auth((select eb from _k)) as r;
select is((select r->>'success' from _mb), 'true', 'evento B vacío devuelve success=true');
select ok(
  (select r->'sectores' from _mb) = '[]'::jsonb and (select r->'sesiones' from _mb) = '[]'::jsonb,
  'evento B no filtra sectores ni sesiones del evento A'
);

-- Bordes de abierto / fecha_limite: null -> true, futura -> true, vencida -> false
select is(((select r->>'abierto' from _ma))::boolean, true, 'con fecha_limite null, abierto es true');

select public.guardar_fecha_limite((select ksa from _k), now() + interval '1 hour');
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->>'abierto')::boolean,
  true,
  'con fecha_limite futura, abierto es true'
);

select public.guardar_fecha_limite((select ksa from _k), now() - interval '1 second');
select is(
  (public.obtener_mapa_sede_auth((select ea from _k))->>'abierto')::boolean,
  false,
  'con fecha_limite vencida, abierto es false'
);

select * from finish();
rollback;
