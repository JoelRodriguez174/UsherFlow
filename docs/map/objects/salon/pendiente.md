---
type: object
title: Pendiente
description: Grupo enviado por Puerta que aparta cupo en una sección hasta que Sección lo sienta o cancela
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000200_salon.sql
---

# Pendiente

Grupo en tránsito desde Puerta hacia una sección (`public.pendiente` / `Pendiente` en `src/domain/types.ts`). Es la bisagra de confianza del dato: aparta cupo inmediatamente al salir de Puerta y nunca se borra, solo cambia de estado.

## Why this shape

Si Puerta sumara ocupados directo a una fila, violaría el anti-objetivo de imponer la fila; si no apartara nada, dos Puertas sobrevenderían la misma sección. Resolverlo por `UPDATE estado` (`pendiente` → `sentado` | `cancelado`) en vez de `DELETE` permite contabilizar consumo de reservas de [Sede](../reservas/sede.md) (`estado in ('pendiente','sentado')`) y auditar tiempos de confirmación.

## Shape

- `public.pendiente(id uuid PK, evento_id uuid, seccion, cantidad > 0, estado in ('pendiente','sentado','cancelado'), creado_en, resuelto_en, sede_id uuid, sesion_id uuid, sector_id bigint)`.
- En `mandar_grupo`, se toma `pg_advisory_xact_lock(evento || seccion)` y se verifica `cantidad <= libres_publicos - pendientes_vivos - private.apartado(...)`.
- En `sentar_pendiente`, se resuelve `sector_id` según la fila elegida y se informa `fuera_de_sector` si la sede tenía reserva con sector en otro lugar (aviso, nunca bloqueo).
- Realtime: `replica identity full` + `SELECT` abierto. El cliente calcula envejecimiento (~3 min en ámbar) compensando reloj con `offsetMs` (`src/domain/pendientes.ts`).

Citations: `supabase/migrations/20261022000200_salon.sql:32`, `supabase/migrations/20261023000100_sedes.sql:21`, `supabase/migrations/20261023000100_sedes.sql:107`, `supabase/migrations/20261026000100_sectores.sql:47`, `supabase/migrations/20261026000500_sentar_sector.sql:11`, `src/lib/rpc.ts:80`

## Connected to

- **owns:** ninguno
- **owned-by:** [Evento](evento.md)
- **joins:** [Sede](../reservas/sede.md), [Sesión](../reservas/sesion.md), [Sector](sector.md)
- **looks-like-but-is-not:** [Reserva](../reservas/reserva.md) (la reserva es cupo previo al evento; el pendiente es gente caminando ahora mismo por el pasillo)

## If you change this

- **Hits:** `mandar_grupo`, `sentar_pendiente`, `cancelar_pendiente`, `private.apartado`, `src/domain/sedes.ts` (`consumido`, `apartado`), `src/domain/pendientes.ts`, `src/state/salonReducer.ts`, `src/state/sync.ts`, [Puerta a Sección](../../processes/puerta-a-seccion.md)
- **Does not hit:** `src/app/api/sede/*` (el portal de pastores no opera pendientes en vivo)

## Surfaces

| Surface | Role |
|---|---|
| Puerta (`/puerta`) | Crea vía `mandar_grupo` |
| Sección (`/seccion/[seccion]`) | Confirma vía `sentar_pendiente` o cancela vía `cancelar_pendiente` |
| Supervisor (`/supervisor/salon`) | Limpia al ejecutar `reiniciar_salon` |

## See

- Source: [20261022000200_salon.sql](../../../../supabase/migrations/20261022000200_salon.sql)
- Source: [20261026000500_sentar_sector.sql](../../../../supabase/migrations/20261026000500_sentar_sector.sql)
- Source: [sync.ts](../../../../src/state/sync.ts)
