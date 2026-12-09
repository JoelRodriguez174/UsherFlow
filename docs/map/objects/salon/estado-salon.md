---
type: object
title: Estado del salón
description: Proyección cliente de filas, pendientes, sesión y reservas con mutaciones optimistas y Realtime
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: src/state/salonReducer.ts
---

# Estado del salón

Estado en memoria del navegador (`SalonState` en `src/state/salonReducer.ts`, sincronizado por `src/state/sync.ts` y expuesto por `SalonProvider.tsx`) que alimenta `/puerta` y `/seccion/[seccion]`.

## Why this shape

En la hora pico la UI no puede esperar un roundtrip por cada toque, pero tampoco puede mostrar datos falsos si la RPC falla o si otro ujier tocó la misma fila al mismo tiempo. Por eso combina aplicación optimista con `Reversion` mínima, difiere eventos Realtime sobre filas con mutaciones en vuelo (`decidirRemoto`), y resincroniza con debounce (150 ms) ante cambios complejos (sesión/reservas/sectores).

## Shape

- `SalonState`: `{ filas: Record<number, Fila>, pendientes: Record<string, Pendiente>, offsetMs, cargado, sesion, reservas, sectores }`.
- Mutaciones soportadas: `mandar`, `sentar`, `noLlegaron`, `seLevanto`, `corregir`, `juntar`.
- Traducción `snake_case → camelCase` centralizada en `src/lib/rpc.ts` (`estadoDesdeServidor`), con timeout fijo `RPC_TIMEOUT_MS = 12_000` y `ClaveInvalidaError`.
- Realtime escucha `fila`, `tramo`, `pendiente`, `sesion` y `sector` (`reserva` se sacó de Realtime por privacidad y notifica tocando `sesion` vía trigger `reserva_avisa_cambio`).

Citations: `src/state/salonReducer.ts:7`, `src/state/sync.ts:53`, `src/state/sync.ts:68`, `src/lib/rpc.ts:16`, `src/lib/rpc.ts:136`, `supabase/migrations/20261026000800_reserva_privada.sql:10`

## Connected to

- **owns:** ninguno (es proyección cliente)
- **owned-by:** ninguno (montado por pantalla en `SalonProvider.tsx`)
- **joins:** [Fila](fila.md), [Tramo](tramo.md), [Pendiente](pendiente.md), [Sector](sector.md), [Sesión](../reservas/sesion.md), [Reserva](../reservas/reserva.md)
- **looks-like-but-is-not:** `usePreparacion` / `useArmado` (el Supervisor **sí** monta `SalonProvider` vía `SupervisorShell.tsx` para leer `filas` y `derivado`, pero sus escrituras van por `useRpcSupervisor`, no por mutaciones optimistas de `salonReducer`)

## If you change this

- **Hits:** `src/lib/rpc.ts` (`EstadoCrudo` / `estadoDesdeServidor`), `obtener_estado_salon` en SQL, `src/state/derivar.ts`, `PuertaPagina.tsx`, `SeccionPagina.tsx`, `SupervisorShell.tsx` (`usePreparacion.ts`, `PasosInicio.tsx`, `SalonPaso.tsx` leen `useSalon()`), [Puerta a Sección](../../processes/puerta-a-seccion.md)
- **Does not hit:** `SedePagina.tsx`, `SedePanel.tsx` ni las RPCs de escritura del Supervisor (`useRpcSupervisor.ts`)

## Surfaces

| Surface | Role |
|---|---|
| Puerta (`/puerta`) | Lee resumen y dispara `mandar` |
| Sección (`/seccion/[seccion]`) | Lee filas/pendientes y dispara `sentar`, `noLlegaron`, `seLevanto`, `corregir`, `juntar` |
| Supervisor (`/supervisor/*`) | Monta `SalonProvider` en `SupervisorShell.tsx:146` y lee `filas` / `derivado` / `cargando` (solo lectura) |

## See

- Source: [salonReducer.ts](../../../../src/state/salonReducer.ts)
- Source: [sync.ts](../../../../src/state/sync.ts)
- Source: [rpc.ts](../../../../src/lib/rpc.ts)
