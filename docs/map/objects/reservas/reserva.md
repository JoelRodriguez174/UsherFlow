---
type: object
title: Reserva
description: Cupo de lugares públicos apartado para una sede en una sesión y sector (sin nombres de personas)
cluster: reservas
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261023000100_sedes.sql
---

# Reserva

Cupo reservado para una [Sede](sede.md) en una [Sesión](sesion.md) y sección (opcionalmente en un [Sector](../salon/sector.md)) (`public.reserva` / `Reserva` en `src/domain/sedes.ts`). Nunca guarda nombres de personas.

## Why this shape

Permite apartar cupo en tramos *públicos* sin bloquear filas fijas y liberarlo automáticamente antes del culto (`libera_at`). Por privacidad (`20261026000800_reserva_privada.sql`), `public.reserva` NO es legible con `anon` key ni está en Realtime: las pantallas la leen vía RPC `SECURITY DEFINER` y se enteran de cambios mediante el trigger `reserva_avisa_cambio` sobre `public.sesion`.

## Shape

- `public.reserva(id bigint PK, sesion_id uuid FK cascade, sede_id uuid FK, seccion, cantidad > 0, sector_id bigint FK restrict)`, `unique nulls not distinct (sesion_id, sede_id, seccion, sector_id)`.
- Sin `SELECT` para `anon`/`authenticated`; trigger `reserva_avisa_cambio` (`after insert/update/delete for each statement`) ejecuta `update public.sesion set inicio_at = inicio_at where true`.
- Cálculo de apartado (`private.apartado` y `src/domain/sedes.ts:61`): suma por `(sede, sección, sesión)` y resta una sola vez los pendientes `pendiente`/`sentado` de esa sede; devuelve `0` desde `libera_at`.
- Escritura centralizada en `private.importar_reservas_core`, invocada por `importar_reservas` (Supervisor), `guardar_reservas_sede_auth` (Pastor 2FA) y `guardar_reservas_sede` (`leftover`).

Citations: `supabase/migrations/20261023000100_sedes.sql:28`, `supabase/migrations/20261026000100_sectores.sql:40`, `supabase/migrations/20261026000100_sectores.sql:91`, `supabase/migrations/20261026000800_reserva_privada.sql:3`, `supabase/migrations/20261027000100_reservas_pastor.sql:11`, `supabase/migrations/20261030000100_aviso_reserva_con_where.sql:4`, `src/domain/sedes.ts:11`, `src/domain/reservasMapa.ts:73`

## Connected to

- **owns:** ninguno
- **owned-by:** [Sesión](sesion.md) (`on delete cascade`)
- **joins:** [Sede](sede.md), [Sector](../salon/sector.md) (`on delete restrict`)
- **looks-like-but-is-not:** [Tramo](../salon/tramo.md) con `tipo = 'reservado'` (bloqueo físico fijo en la fila, nunca se libera automáticamente)

## If you change this

- **Hits:** `private.importar_reservas_core`, `private.apartado`, `obtener_reservas`, `obtener_estado_salon`, `obtener_mapa_sede_auth`, `guardar_reservas_sede_auth`, `src/domain/sedes.ts`, `src/domain/reservasMapa.ts`, `src/domain/preparacion.ts` (`calcularReservas`), [Liberación de reservas](../../processes/liberacion-reservas.md)
- **Does not hit:** `se_levanto`, `corregir_conteo` ni `juntar_fila` (operan sobre `tramo`/`fila`, no modifican `reserva`)

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/reservas`) | Importa/edita en lote vía `importar_reservas` |
| Pastor de sede (`/sede`) | Lee y guarda reservas de su sede vía `/api/sede/mapa` y `/api/sede/reservas` |
| Puerta / Sección | Leen reservas de la sesión en curso para calcular cupo apartado y avisos de sector |

## See

- Source: [20261026000800_reserva_privada.sql](../../../../supabase/migrations/20261026000800_reserva_privada.sql)
- Source: [20261027000100_reservas_pastor.sql](../../../../supabase/migrations/20261027000100_reservas_pastor.sql)
- Source: [sedes.ts](../../../../src/domain/sedes.ts)
