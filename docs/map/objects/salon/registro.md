---
type: object
title: Registro
description: Bitácora interna de auditoría de mutaciones críticas (solo accesible vía RPC)
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000200_salon.sql
---

# Registro

Bitácora append-only de eventos operativos y administrativos (`public.registro`). No está expuesta al cliente ni a Realtime.

## Why this shape

Permite auditar post-evento qué ocurrió (levantamientos, correcciones de conteo, rotaciones de clave, cambios de emails de sedes) sin exponer metadatos internos a `anon`/`authenticated` y sin activar `log_statement` en Postgres (que filtraría las claves de acceso).

## Shape

- `public.registro(id bigint PK, evento_id uuid FK cascade, tipo text, detalle jsonb default '{}', creado_en timestamptz default clock_timestamp())`.
- RLS activada, **cero policies** y privilegios revocados de `public`, `anon` y `authenticated`. Solo escriben funciones `SECURITY DEFINER`.
- Tipos registrados: `se_levanto`, `corregir_conteo`, `juntar_fila`, `verificar_fila`, `email_sede`, `importar_emails_sedes`, entre otros.

Citations: `supabase/migrations/20261022000200_salon.sql:44`, `supabase/migrations/20261022000200_salon.sql:61`, `supabase/migrations/20261125000100_sede_pastor.sql:77`, `supabase/migrations/20261129000100_hardening_auth_y_reservas.sql:145`

## Connected to

- **owns:** ninguno
- **owned-by:** [Evento](evento.md)
- **joins:** ninguno (guarda IDs en `detalle jsonb` sin FKs para no bloquear borrados)
- **looks-like-but-is-not:** `console.log` o logs de Postgres (esto es auditoría de negocio durable y sin claves)

## If you change this

- **Hits:** RPCs `SECURITY DEFINER` que insertan en `public.registro` (`se_levanto`, `corregir_conteo`, `guardar_email_sede`, `importar_emails_sedes`, etc.) y tests `pgTAP` que verifican entradas de auditoría
- **Does not hit:** ningún componente de `src/` ni canales Realtime

## Surfaces

| Surface | Role |
|---|---|
| RPCs `SECURITY DEFINER` | Escriben entradas de auditoría |
| Cliente (`anon` / `authenticated`) | Ninguno (sin SELECT ni Realtime) |

## See

- Source: [20261022000200_salon.sql](../../../../supabase/migrations/20261022000200_salon.sql)
- Source: [20261022000400_correcciones.sql](../../../../supabase/migrations/20261022000400_correcciones.sql)
