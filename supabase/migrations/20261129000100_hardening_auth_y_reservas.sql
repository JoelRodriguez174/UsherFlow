-- Hardening de seguridad y consistencia post-auditoría:
-- 1. `importar_emails_sedes` preserva `clave_definida_en` cuando el email de la sede no cambia.
-- 2. `private.pastor_con_2fa()` valida auth + lista blanca + 2FA (para definir contraseña),
--    mientras `private.sede_de_pastor_autenticado()` exige además `clave_definida_en is not null`
--    (impide acceder a /sede sin haber definido contraseña tras activar la cuenta).
-- 3. `public.sesion_2fa_valida()` expone esa validación para `/api/sede/auth/definir-clave`.
-- 4. `public.guardar_sesion` revoca EXECUTE de `public` y serializa por evento con advisory lock.

-- ---------------------------------------------------------------------------
-- 1. importar_emails_sedes: preservar clave_definida_en si el email no cambia
-- ---------------------------------------------------------------------------
create or replace function public.importar_emails_sedes(
  p_clave text,
  p_filas jsonb,
  p_simular boolean default false)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_evento uuid := private.evento_de_clave(p_clave, true);
  v_errores jsonb;
  v_validas jsonb;
  v_nuevas jsonb;
  v_cambios integer;
  v_total integer;
begin
  perform pg_advisory_xact_lock(hashtextextended('sede_pastor', 0));

  if jsonb_typeof(p_filas) is distinct from 'array' then
    return jsonb_build_object('success', false, 'error', 'FILAS_INVALIDAS',
      'errores', jsonb_build_array(jsonb_build_object('fila', 0, 'motivo', 'Formato inválido: se esperaba un arreglo')));
  end if;

  with f as (
    select t.ord::integer as ord,
           btrim(coalesce(t.e->>'sede', '')) as sede,
           private.normalizar_email(t.e->>'email') as email
      from jsonb_array_elements(p_filas) with ordinality t(e, ord)
  ), q as (
    select f.ord, f.sede, f.email,
           private.sin_acentos(f.sede) as sede_norm,
           case
             when f.sede = '' then 'Falta el nombre de la sede'
             when f.email = '' then 'Falta el email'
             when not private.es_email_valido(f.email) then 'Email inválido: ' || f.email
           end as motivo
      from f
  ), d as (
    select q.*,
           row_number() over (partition by q.sede_norm order by q.ord) as rn_sede,
           row_number() over (partition by q.email order by q.ord) as rn_email,
           (select sd.id from public.sede sd where private.sin_acentos(sd.nombre) = q.sede_norm order by sd.creado_en, sd.id limit 1) as sede_id
      from q where q.motivo is null
  ), colisiones_db as (
    select d.ord, d.email, sd_otra.nombre as otra_sede
      from d
      join public.sede_pastor sp on sp.email = d.email
      join public.sede sd_otra on sd_otra.id = sp.sede_id
     where d.rn_sede = 1 and d.rn_email = 1
       and (d.sede_id is null or sp.sede_id <> d.sede_id)
       and not exists (select 1 from d d2 where d2.rn_sede = 1 and d2.sede_id = sp.sede_id)
  ), e as (
    select ord, motivo from q where motivo is not null
    union all
    select ord, 'Sede repetida en el archivo: ' || sede from d where rn_sede > 1
    union all
    select ord, 'Email repetido en el archivo: ' || email from d where rn_email > 1
    union all
    select ord, format('El email %s ya está asignado a %s', email, otra_sede) from colisiones_db
  )
  select (select coalesce(jsonb_agg(jsonb_build_object('fila', e.ord, 'motivo', e.motivo) order by e.ord, e.motivo), '[]'::jsonb) from e),
         (select coalesce(jsonb_agg(jsonb_build_object('ord', d.ord, 'sede', d.sede, 'sede_norm', d.sede_norm,
                                                       'email', d.email, 'sede_id', d.sede_id)
                                    order by d.ord), '[]'::jsonb)
            from d where d.rn_sede = 1 and d.rn_email = 1)
    into v_errores, v_validas;

  if jsonb_array_length(v_errores) > 0 then
    return jsonb_build_object('success', false, 'error', 'FILAS_INVALIDAS', 'errores', v_errores);
  end if;

  v_total := jsonb_array_length(v_validas);

  select coalesce(jsonb_agg(x->>'sede' order by (x->>'ord')::integer), '[]'::jsonb)
    into v_nuevas
    from jsonb_array_elements(v_validas) x
   where x->>'sede_id' is null;

  select count(*)::integer
    into v_cambios
    from jsonb_array_elements(v_validas) x
    join public.sede_pastor sp on sp.sede_id = (x->>'sede_id')::uuid
   where sp.email <> (x->>'email');

  if not coalesce(p_simular, false) and v_total > 0 then
    insert into public.sede (nombre)
    select jsonb_array_elements_text(v_nuevas)
    on conflict do nothing;

    -- Preserva clave_definida_en cuando la sede mantiene el mismo email; la limpia si cambió.
    create temp table if not exists _sede_pastor_prev (
      sede_id uuid primary key,
      email text not null,
      clave_definida_en timestamptz
    ) on commit drop;
    truncate table _sede_pastor_prev;

    insert into _sede_pastor_prev (sede_id, email, clave_definida_en)
    select sp.sede_id, sp.email, sp.clave_definida_en
      from public.sede_pastor sp;

    with resueltas as (
      select sd.id as sede_id, x->>'email' as email
        from jsonb_array_elements(v_validas) x
        cross join lateral (
          select s.id from public.sede s
           where private.sin_acentos(s.nombre) = (x->>'sede_norm')
           order by s.creado_en, s.id limit 1
        ) sd
    )
    delete from public.sede_pastor sp
     using resueltas r
     where sp.sede_id = r.sede_id;

    with resueltas as (
      select sd.id as sede_id, x->>'email' as email
        from jsonb_array_elements(v_validas) x
        cross join lateral (
          select s.id from public.sede s
           where private.sin_acentos(s.nombre) = (x->>'sede_norm')
           order by s.creado_en, s.id limit 1
        ) sd
    )
    insert into public.sede_pastor (sede_id, email, clave_definida_en, updated_at)
    select r.sede_id,
           r.email,
           case when p.email = r.email then p.clave_definida_en else null end,
           now()
      from resueltas r
      left join _sede_pastor_prev p on p.sede_id = r.sede_id;

    insert into public.registro (evento_id, tipo, detalle)
    values (v_evento, 'importar_emails_sedes', jsonb_build_object(
      'total', v_total, 'sedes_nuevas', jsonb_array_length(v_nuevas), 'cambios', v_cambios));
  end if;

  return jsonb_build_object('success', true, 'total', v_total, 'sedes_nuevas', v_nuevas, 'cambios', v_cambios);
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Separar validación 2FA (para definir contraseña) de sesión completa (/sede)
-- ---------------------------------------------------------------------------
create or replace function private.pastor_con_2fa()
returns table (user_id uuid, sede_id uuid, email text, session_id text, clave_definida_en timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := private.normalizar_email(auth.jwt()->>'email');
  v_sid text := private.jwt_session_id();
  v_sede uuid;
  v_clave_en timestamptz;
begin
  if v_uid is null or v_email = '' or v_sid = '' then
    raise exception 'NO_AUTENTICADO';
  end if;

  select sp.sede_id, sp.clave_definida_en
    into v_sede, v_clave_en
    from public.sede_pastor sp
   where sp.email = v_email;

  if v_sede is null then
    raise exception 'NO_AUTORIZADO';
  end if;

  if not exists (
    select 1 from private.pastor_sesion_2fa s
     where s.user_id = v_uid
       and s.session_id = v_sid
       and s.expira_en > clock_timestamp()
  ) then
    raise exception 'DOS_FACTORES_REQUERIDO';
  end if;

  return query select v_uid, v_sede, v_email, v_sid, v_clave_en;
end;
$$;

revoke all on function private.pastor_con_2fa() from public, anon, authenticated;

-- Exige además que el pastor haya definido su contraseña antes de acceder al mapa o reservar.
create or replace function private.sede_de_pastor_autenticado()
returns table (user_id uuid, sede_id uuid, email text, session_id text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row record;
begin
  select * into v_row from private.pastor_con_2fa();
  if v_row.clave_definida_en is null then
    raise exception 'CLAVE_PENDIENTE';
  end if;
  return query select v_row.user_id, v_row.sede_id, v_row.email, v_row.session_id;
end;
$$;

revoke all on function private.sede_de_pastor_autenticado() from public, anon, authenticated;

-- Permite a /api/sede/auth/definir-clave comprobar 2FA sin exigir clave_definida_en todavía.
create or replace function public.sesion_2fa_valida()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_sede uuid;
begin
  select p.sede_id into v_sede from private.pastor_con_2fa() p;
  return jsonb_build_object('success', true, 'sede_id', v_sede);
end;
$$;

revoke execute on function public.sesion_2fa_valida() from public, anon, authenticated;
grant execute on function public.sesion_2fa_valida() to authenticated;

-- marcar_clave_pastor_definida usa pastor_con_2fa() (no exige clave_definida_en previa).
create or replace function public.marcar_clave_pastor_definida()
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_sede uuid;
begin
  select p.sede_id into v_sede from private.pastor_con_2fa() p;
  update public.sede_pastor
     set clave_definida_en = now(),
         updated_at = now()
   where sede_id = v_sede;
  return jsonb_build_object('success', true);
end;
$$;

revoke execute on function public.marcar_clave_pastor_definida() from public, anon, authenticated;
grant execute on function public.marcar_clave_pastor_definida() to authenticated;

-- ---------------------------------------------------------------------------
-- 3. guardar_sesion: revocar EXECUTE de PUBLIC + advisory lock anti-colisión
-- ---------------------------------------------------------------------------
create or replace function public.guardar_sesion(
  p_clave text,
  p_nombre text,
  p_inicio_at timestamptz,
  p_fin_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_evento uuid := private.evento_de_clave(p_clave, true);
  v_nombre text := btrim(coalesce(p_nombre, ''));
  v_id uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('sesion:' || v_evento::text, 0));

  if v_nombre = '' then
    return jsonb_build_object('success', false, 'error', 'NOMBRE_INVALIDO');
  end if;
  if p_inicio_at is null then
    return jsonb_build_object('success', false, 'error', 'INICIO_INVALIDO');
  end if;
  if p_fin_at is not null and p_fin_at <= p_inicio_at then
    return jsonb_build_object('success', false, 'error', 'FIN_INVALIDO');
  end if;

  select s.id into v_id
    from public.sesion s
   where s.evento_id = v_evento
     and lower(extensions.unaccent(s.nombre)) = lower(extensions.unaccent(v_nombre))
   order by (s.nombre = v_nombre) desc
   limit 1;

  if found then
    update public.sesion
       set nombre = v_nombre,
           inicio_at = p_inicio_at,
           fin_at = p_fin_at
     where id = v_id;
  else
    insert into public.sesion (evento_id, nombre, inicio_at, fin_at)
    values (v_evento, v_nombre, p_inicio_at, p_fin_at)
    on conflict (evento_id, nombre) do update
       set inicio_at = excluded.inicio_at,
           fin_at = excluded.fin_at
    returning id into v_id;
  end if;

  return jsonb_build_object('success', true, 'sesion_id', v_id);
end;
$$;

revoke execute on function public.guardar_sesion(text, text, timestamptz, timestamptz) from public, anon, authenticated;
grant execute on function public.guardar_sesion(text, text, timestamptz, timestamptz) to anon, authenticated;
