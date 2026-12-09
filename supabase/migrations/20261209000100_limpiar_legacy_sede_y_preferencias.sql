-- Limpieza de restos legacy de Etapa 3: retira `public.preferencia`, `public.acceso_sede` y las RPCs
-- de pastor por clave (`generar_acceso_sede`, `obtener_mapa_sede`, `guardar_preferencias`,
-- `guardar_reservas_sede`, `obtener_reservas_sede`, `private.sede_de_clave`).
-- Actualiza `guardar_sectores`, `obtener_mapa_supervisor` y `obtener_mapa_sede_auth` para eliminar
-- toda referencia a esas tablas antes de borrarlas.

-- ---------------------------------------------------------------------------
-- 1. guardar_sectores: misma validación, locks y auditoría, sin tabla preferencia
-- ---------------------------------------------------------------------------
create or replace function public.guardar_sectores(p_clave text, p_sectores jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_evento uuid := private.evento_de_clave(p_clave, true);
  v_errores jsonb;
  v_validos jsonb;
begin
  perform pg_advisory_xact_lock(hashtextextended(v_evento::text || 'izquierda', 0));
  perform pg_advisory_xact_lock(hashtextextended(v_evento::text || 'centro', 0));
  perform pg_advisory_xact_lock(hashtextextended(v_evento::text || 'derecha', 0));

  if jsonb_typeof(p_sectores) is distinct from 'array' then
    return jsonb_build_object('success', false, 'error', 'SECTORES_INVALIDOS',
      'errores', jsonb_build_array(jsonb_build_object('motivo', 'Formato inválido: se esperaba un arreglo')));
  end if;

  with f as (
    select t.ord::integer as ord,
           lower(btrim(coalesce(t.e->>'seccion', ''))) as seccion,
           btrim(coalesce(t.e->>'nombre', '')) as nombre,
           btrim(coalesce(t.e->>'fila_desde', '')) as d_txt,
           btrim(coalesce(t.e->>'fila_hasta', '')) as h_txt
      from jsonb_array_elements(p_sectores) with ordinality t(e, ord)
  ), rg as (
    select fi.seccion, min(fi.numero) as fmin, max(fi.numero) as fmax
      from public.fila fi where fi.evento_id = v_evento group by fi.seccion
  ), q as (
    select f.*, rg.fmin, rg.fmax,
           case
             when f.seccion not in ('izquierda', 'centro', 'derecha') then 'Sección inválida: ' || f.seccion
             when f.nombre = '' then 'Nombre vacío en ' || f.seccion
             when f.d_txt !~ '^[0-9]{1,6}$' or f.h_txt !~ '^[0-9]{1,6}$'
               then format('Filas inválidas en %s %s: %s a %s', f.seccion, f.nombre, f.d_txt, f.h_txt)
             when f.d_txt::integer < 1 or f.d_txt::integer > f.h_txt::integer
               then format('Rango inválido en %s %s: %s a %s', f.seccion, f.nombre, f.d_txt, f.h_txt)
             when rg.fmin is null then 'La sección ' || f.seccion || ' no tiene filas'
           end as motivo
      from f left join rg on rg.seccion = f.seccion
  ), v as (
    select q.ord, q.seccion, q.nombre, q.fmin, q.fmax,
           q.d_txt::integer as desde, q.h_txt::integer as hasta,
           row_number() over (partition by q.seccion, lower(q.nombre) order by q.ord) as rn,
           max(q.h_txt::integer) over (partition by q.seccion order by q.d_txt::integer, q.ord
                                       rows between unbounded preceding and 1 preceding) as prev_max
      from q where q.motivo is null
  ), e as (
    select ord, motivo from q where motivo is not null
    union all
    select ord, 'Nombre repetido en ' || seccion || ': ' || nombre from v where rn > 1
    union all
    select ord, format('Solape en %s: %s empieza en la fila %s, ya cubierta', seccion, nombre, desde)
      from v where prev_max is not null and desde <= prev_max
    union all
    select ord, format('Hueco en %s: faltan las filas %s a %s', seccion, prev_max + 1, desde - 1)
      from v where prev_max is not null and desde > prev_max + 1
    union all
    select min(ord), format('La sección %s debe empezar en la fila %s', seccion, fmin)
      from v group by seccion, fmin having min(desde) <> fmin
    union all
    select min(ord), format('La sección %s debe terminar en la fila %s', seccion, fmax)
      from v group by seccion, fmax having max(hasta) <> fmax
  )
  select (select coalesce(jsonb_agg(jsonb_build_object('motivo', e.motivo) order by e.ord, e.motivo), '[]'::jsonb) from e),
         (select coalesce(jsonb_agg(jsonb_build_object('seccion', v.seccion, 'nombre', v.nombre,
                                                       'fila_desde', v.desde, 'fila_hasta', v.hasta)
                                    order by v.ord), '[]'::jsonb) from v)
    into v_errores, v_validos;

  if jsonb_array_length(v_errores) > 0 then
    return jsonb_build_object('success', false, 'error', 'SECTORES_INVALIDOS', 'errores', v_errores);
  end if;

  if exists (select 1 from public.reserva r join public.sector s on s.id = r.sector_id
              where s.evento_id = v_evento) then
    return jsonb_build_object('success', false, 'error', 'SECTORES_CON_ASIGNACIONES');
  end if;

  delete from public.sector where evento_id = v_evento;

  insert into public.sector (evento_id, seccion, nombre, fila_desde, fila_hasta, orden)
  select v_evento, x.e->>'seccion', x.e->>'nombre', (x.e->>'fila_desde')::integer, (x.e->>'fila_hasta')::integer, x.ord::integer
    from jsonb_array_elements(v_validos) with ordinality x(e, ord);

  insert into public.registro (evento_id, tipo, detalle)
  values (v_evento, 'guardar_sectores', jsonb_build_object('sectores', jsonb_array_length(v_validos)));

  return jsonb_build_object('success', true, 'sectores', jsonb_array_length(v_validos));
end;
$$;

revoke execute on function public.guardar_sectores(text, jsonb) from public, anon, authenticated;
grant execute on function public.guardar_sectores(text, jsonb) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. obtener_mapa_supervisor: sin clave_acceso ni preferencias
-- ---------------------------------------------------------------------------
create or replace function public.obtener_mapa_supervisor(p_clave text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_evento uuid := private.evento_de_clave(p_clave, true);
begin
  return jsonb_build_object(
    'success', true,
    'fecha_limite', (select e.fecha_limite from public.evento e where e.id = v_evento),
    'sectores', coalesce((
      select jsonb_agg(
               jsonb_build_object('id', s.id, 'seccion', s.seccion, 'nombre', s.nombre,
                                  'fila_desde', s.fila_desde, 'fila_hasta', s.fila_hasta,
                                  'capacidad', private.capacidad_sector(s.id))
               order by array_position(array['izquierda', 'centro', 'derecha'], s.seccion), s.orden, s.id)
        from public.sector s where s.evento_id = v_evento), '[]'::jsonb),
    'sedes', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'sede_id', sd.id,
                 'nombre', sd.nombre,
                 'email_autorizado', (select sp.email from public.sede_pastor sp where sp.sede_id = sd.id),
                 'cuenta_activa', exists (
                   select 1 from public.sede_pastor sp
                    where sp.sede_id = sd.id and sp.clave_definida_en is not null))
               order by sd.nombre)
        from public.sede sd), '[]'::jsonb),
    'sesiones', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'id', ss.id,
                 'nombre', ss.nombre,
                 'inicio_at', ss.inicio_at,
                 'asignado', coalesce((
                   select jsonb_agg(
                            jsonb_build_object('sector_id', r.sector_id, 'sede_id', r.sede_id, 'cantidad', r.cantidad)
                            order by r.sector_id, r.sede_id)
                     from public.reserva r
                    where r.sesion_id = ss.id and r.sector_id is not null), '[]'::jsonb))
               order by ss.inicio_at, ss.nombre)
        from public.sesion ss where ss.evento_id = v_evento), '[]'::jsonb));
end;
$$;

revoke execute on function public.obtener_mapa_supervisor(text) from public, anon, authenticated;
grant execute on function public.obtener_mapa_supervisor(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. obtener_mapa_sede_auth: sin preferencias
-- ---------------------------------------------------------------------------
create or replace function public.obtener_mapa_sede_auth(p_evento_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_sede uuid;
  v_limite timestamptz;
begin
  select p.sede_id into v_sede from private.sede_de_pastor_autenticado() p;

  if p_evento_id is null or not exists (select 1 from public.evento e where e.id = p_evento_id) then
    return jsonb_build_object('success', false, 'error', 'EVENTO_INVALIDO');
  end if;

  select e.fecha_limite into v_limite from public.evento e where e.id = p_evento_id;

  return jsonb_build_object(
    'success', true,
    'sede', (select jsonb_build_object('id', sd.id, 'nombre', sd.nombre) from public.sede sd where sd.id = v_sede),
    'fecha_limite', v_limite,
    'abierto', v_limite is null or clock_timestamp() < v_limite,
    'sectores', coalesce((
      select jsonb_agg(
               jsonb_build_object('id', s.id, 'seccion', s.seccion, 'nombre', s.nombre,
                                  'fila_desde', s.fila_desde, 'fila_hasta', s.fila_hasta)
               order by array_position(array['izquierda', 'centro', 'derecha'], s.seccion), s.orden, s.id)
        from public.sector s where s.evento_id = p_evento_id), '[]'::jsonb),
    'sesiones', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'id', ss.id,
                 'nombre', ss.nombre,
                 'inicio_at', ss.inicio_at,
                 'sectores', coalesce((
                   select jsonb_agg(
                            jsonb_build_object(
                              'sector_id', q.id,
                              'agotado', q.total >= q.capacidad,
                              'asignado', q.propio,
                              'capacidad', q.capacidad,
                              'disponibles', greatest(0, q.capacidad - (q.total - q.propio))::integer
                            )
                            order by array_position(array['izquierda', 'centro', 'derecha'], q.seccion), q.orden, q.id)
                     from (select s.id, s.seccion, s.orden,
                                  private.capacidad_sector(s.id) as capacidad,
                                  coalesce(sum(r.cantidad), 0) as total,
                                  coalesce(sum(r.cantidad) filter (where r.sede_id = v_sede), 0)::integer as propio
                             from public.sector s
                             left join public.reserva r on r.sector_id = s.id and r.sesion_id = ss.id
                            where s.evento_id = p_evento_id
                            group by s.id) q), '[]'::jsonb))
               order by ss.inicio_at, ss.nombre)
        from public.sesion ss where ss.evento_id = p_evento_id), '[]'::jsonb));
end;
$$;

revoke execute on function public.obtener_mapa_sede_auth(uuid) from public, anon, authenticated;
grant execute on function public.obtener_mapa_sede_auth(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Retirar funciones y tablas legacy
-- ---------------------------------------------------------------------------
drop function if exists public.generar_acceso_sede(text, uuid, boolean);
drop function if exists public.obtener_mapa_sede(text);
drop function if exists public.guardar_preferencias(text, bigint[]);
drop function if exists public.guardar_reservas_sede(text, jsonb, text[]);
drop function if exists public.obtener_reservas_sede(text);
drop function if exists private.sede_de_clave(text);

drop table if exists public.preferencia;
drop table if exists public.acceso_sede;
