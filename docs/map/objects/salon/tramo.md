---
type: object
title: Tramo
description: Segmento contiguo de sillas (público o reservado) dentro de una fila; unidad real de cupo
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000200_salon.sql
---

# Tramo

Segmento contiguo de sillas dentro de una [Fila](fila.md) (`public.tramo` / `Tramo` en `src/domain/types.ts`). Es la única unidad donde se cuentan `capacidad` y `ocupados`.

## Why this shape

En un salón con sillas móviles sin numerar, una fila puede tener lugares reservados fijos (ej. Pastores, Sonido) en el medio o en un extremo. Modelar tramos garantiza que un grupo no se parta a través de un bloque reservado y que la disponibilidad pública excluya siempre los tramos reservados.

## Shape

- `public.tramo(id bigint PK, fila_id bigint FK cascade, orden > 0, tipo in ('publico','reservado'), capacidad > 0, ocupados [0..capacidad], etiqueta text)`, `unique(fila_id, orden)`.
- Invariante SQL: `tipo <> 'reservado' or (etiqueta is not null and length(btrim(etiqueta)) > 0)`.
- Invariante de dominio: `libresTramo(t)` devuelve `0` si `t.tipo === 'reservado'`; `sentar_pendiente`, `se_levanto` y `corregir_conteo` rechazan tramos reservados (`TRAMO_RESERVADO`).
- Realtime: `replica identity full` + `SELECT` abierto; toda mutación toma advisory lock por `(evento_id, seccion)` y `FOR UPDATE`.

Citations: `supabase/migrations/20261022000200_salon.sql:17`, `supabase/migrations/20261026000500_sentar_sector.sql:55`, `src/domain/disponibilidad.ts:4`, `src/domain/types.ts:8`

## Connected to

- **owns:** ninguno
- **owned-by:** [Fila](fila.md)
- **joins:** [Sector](sector.md) (vía `private.capacidad_sector`, que suma `capacidad` de tramos `tipo = 'publico'`)
- **looks-like-but-is-not:** [Reserva](../reservas/reserva.md) (un tramo `reservado` es un bloqueo físico fijo; una `reserva` aparta cupo de tramos *públicos* para una sede)

## If you change this

- **Hits:** `src/domain/disponibilidad.ts`, `src/domain/sugerencia.ts`, `src/state/salonReducer.ts`, `src/lib/rpc.ts` (`tramoDesdeServidor`), `mandar_grupo`, `sentar_pendiente`, `se_levanto`, `corregir_conteo`, `modificar_capacidad_tramo`, `private.capacidad_sector`
- **Does not hit:** `public.sede_pastor` ni rutas `/api/sede/auth/*`

## Surfaces

| Surface | Role |
|---|---|
| Sección (`/seccion/[seccion]`) | Lee y muta `ocupados` vía `sentar_pendiente`, `se_levanto`, `corregir_conteo` |
| Supervisor (`/supervisor/salon`) | Edita `capacidad` (`modificar_capacidad_tramo`) o recrea vía plantilla |
| Puerta (`/puerta`) | Lee libres derivados (descontando pendientes y apartado de sedes) |

## See

- Source: [20261022000200_salon.sql](../../../../supabase/migrations/20261022000200_salon.sql)
- Source: [disponibilidad.ts](../../../../src/domain/disponibilidad.ts)
- Source: [types.ts](../../../../src/domain/types.ts)
