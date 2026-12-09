---
type: process
title: Puerta a Sección (flujo en vivo)
description: Envía grupos desde Puerta con cupo apartado y los confirma o corrige en Sección vía RPC + Realtime
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
consumes: [../objects/acceso/acceso.md, ../objects/salon/fila.md, ../objects/salon/tramo.md, ../objects/salon/sector.md, ../objects/reservas/reserva.md]
produces: [../objects/salon/pendiente.md, ../objects/salon/tramo.md, ../objects/salon/fila.md, ../objects/salon/registro.md, ../objects/salon/estado-salon.md]
---

# Puerta a Sección (flujo en vivo)

Flujo central de operación en hora pico: Puerta aparta un grupo en una sección sin elegir fila, y Sección decide el tramo y confirma con un toque.

## Input → Movement → Output

Entra la clave de ujier (`sessionStorage`), la cantidad de personas (1–20), la sección y opcionalmente una sede. Postgres serializa la sección con `pg_advisory_xact_lock`, valida cupo real descontando pendientes y apartado de otras sedes, y emite el cambio por Realtime (mientras el cliente aplica optimismo con reversión ante falla). Sale un [Pendiente](../objects/salon/pendiente.md) resuelto (`sentado`/`cancelado`), `tramo.ocupados` actualizado, `fila.fragmentada` coherente y auditoría en [Registro](../objects/salon/registro.md).

## Why this shape

Dos Puertas pueden mandar grupos a la misma sección en el mismo milisegundo y dos ujieres pueden tocar el mismo pendiente. Resolver concurrencia en el cliente rompería el principio de confianza del dato; por eso el lock y las validaciones viven en `plpgsql` y el cliente difiere eventos Realtime sobre filas con mutaciones en vuelo (`decidirRemoto`).

## Steps

1. Puerta invoca `SalonSync.ejecutar({ tipo: 'mandar', ... })`, que aplica el cambio optimista en `salonReducer.ts`, traduce la mutación (`rpcDeMutacion`) y llama `mandar_grupo` vía `src/lib/rpc.ts` (`src/state/sync.ts:442`, `src/state/sync.ts:68`).
2. `mandar_grupo` valida clave, sección, cantidad y sede, toma `pg_advisory_xact_lock(evento || seccion)`, descuenta `pendientes` vivos + `private.apartado(...)` e inserta `public.pendiente` en estado `'pendiente'` (`supabase/migrations/20261023000100_sedes.sql:107`).
3. Realtime entrega el `pendiente` a `/seccion/[seccion]`; la UI sugiere una fila con `sugerirUbicacion` (saltando filas `fragmentada` para grupos de 2+) sin imponerla (`src/domain/sugerencia.ts:14`).
4. El ujier toca confirmar (`sentar_pendiente`) o cancelar (`cancelar_pendiente`): `sentar_pendiente` bloquea la sección y el tramo (`FOR UPDATE`), incrementa `tramo.ocupados`, resuelve `pendiente.sector_id` y avisa `fuera_de_sector` si corresponde (`supabase/migrations/20261026000500_sentar_sector.sql:11`).
5. Correcciones en sala: `se_levanto` descuenta 1 ocupado y marca `fila.fragmentada = true` si `ocupadosFila >= 4`; `corregir_conteo` ajusta sin fragmentar; `juntar_fila` limpia `fragmentada` (`supabase/migrations/20261022000400_correcciones.sql:50`, `src/domain/fragmentacion.ts:5`).

## If you change this

- **Hits:** `src/state/salonReducer.ts`, `src/state/sync.ts`, `src/lib/rpc.ts` (`MENSAJES` y mapeos), `src/domain/sugerencia.ts`, `src/domain/disponibilidad.ts`, `mandar_grupo`, `sentar_pendiente`, `se_levanto`
- **Does not hit:** `src/app/api/sede/*`, `public.sede_pastor` ni los pasos del Supervisor (`/supervisor/*`)

## Surfaces

| Surface | Role |
|---|---|
| Puerta (`/puerta`) | Dispara `mandar_grupo` |
| Sección (`/seccion/[seccion]`) | Ejecuta `sentar_pendiente`, `cancelar_pendiente`, `se_levanto`, `corregir_conteo`, `juntar_fila`, `verificar_fila` |
| Postgres Realtime | Propaga cambios de `fila`, `tramo` y `pendiente` |

## See

- Objects: [Pendiente](../objects/salon/pendiente.md), [Fila](../objects/salon/fila.md), [Tramo](../objects/salon/tramo.md), [Estado del salón](../objects/salon/estado-salon.md)
- Source: [sync.ts](../../../src/state/sync.ts)
- Source: [20261026000500_sentar_sector.sql](../../../supabase/migrations/20261026000500_sentar_sector.sql)
