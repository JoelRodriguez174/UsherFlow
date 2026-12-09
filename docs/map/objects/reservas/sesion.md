---
type: object
title: Sesión
description: Culto o turno individual con horario de inicio/fin ("Eventos" en la UI del Supervisor)
cluster: reservas
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000100_base.sql
---

# Sesión

Culto o turno individual dentro de una conferencia (`public.sesion` / `SesionEnCurso` en `src/domain/sedes.ts`). **Colisión de nombres:** en la pantalla del Supervisor (`/supervisor/sesiones`) se muestra al usuario como **"Eventos"** (`PASOS` en `src/domain/preparacion.ts:36`).

## Why this shape

Las reservas de sedes varían por turno (jueves noche, viernes mañana, domingo tarde) y cada turno tiene su propia ventana de liberación (`libera_at = inicio_at - evento.liberacion_min`). Además `public.sesion` hace de canal indirecto de Realtime para `public.reserva` (que no tiene `SELECT` público): el trigger `reserva_avisa_cambio` hace `update public.sesion set inicio_at = inicio_at where true` para forzar resync en clientes abiertos.

## Shape

- `public.sesion(id uuid PK, evento_id uuid FK cascade, nombre text, inicio_at timestamptz, fin_at timestamptz check (fin_at is null or fin_at > inicio_at), creado_en)`, `unique(evento_id, nombre)`.
- `private.sesion_en_curso(p_evento)`: devuelve la primera sesión por `inicio_at` donde `inicio_at > clock_timestamp() - interval '3 hours'`.
- `guardar_sesion` usa `pg_advisory_xact_lock('sesion:' || evento)` y matchea nombres ignorando mayúsculas/acentos (`extensions.unaccent`).
- Realtime: `SELECT` abierto y en publicación `supabase_realtime`.

Citations: `supabase/migrations/20261022000100_base.sql:41`, `supabase/migrations/20261023000100_sedes.sql:15`, `supabase/migrations/20261023000100_sedes.sql:56`, `supabase/migrations/20261030000100_aviso_reserva_con_where.sql:4`, `supabase/migrations/20261126000100_sesion_fin_at.sql:3`, `supabase/migrations/20261129000100_hardening_auth_y_reservas.sql:265`, `src/domain/preparacion.ts:36`

## Connected to

- **owns:** [Reserva](reserva.md) (`on delete cascade`)
- **owned-by:** [Evento](../salon/evento.md)
- **joins:** [Pendiente](../salon/pendiente.md) (`on delete set null`)
- **looks-like-but-is-not:** [Evento](../salon/evento.md) (la conferencia completa; `sesion` es cada culto)

## If you change this

- **Hits:** `private.sesion_en_curso`, `private.apartado`, `private.avisar_cambio_reserva` (trigger **con `WHERE true`** por `pg_safeupdate`), `guardar_sesion`, `borrar_sesion`, `obtener_reservas`, `obtener_estado_salon`, [Liberación de reservas](../../processes/liberacion-reservas.md)
- **Does not hit:** `public.fila`, `public.tramo` ni `public.sede_pastor`

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/sesiones`) | Crea/edita/borra sesiones y configura `liberacion_min` |
| Pastor de sede (`/sede`) | Elige sesión para cargar reservas |
| Puerta / Sección | Leen `sesion` en curso y `liberaAt` desde `obtener_estado_salon` + Realtime |

## See

- Source: [20261023000100_sedes.sql](../../../../supabase/migrations/20261023000100_sedes.sql)
- Source: [20261030000100_aviso_reserva_con_where.sql](../../../../supabase/migrations/20261030000100_aviso_reserva_con_where.sql)
- Source: [20261126000100_sesion_fin_at.sql](../../../../supabase/migrations/20261126000100_sesion_fin_at.sql)
