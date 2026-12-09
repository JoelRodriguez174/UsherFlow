---
type: process
title: Apartado y liberación automática de reservas
description: Calcula cupo reservado por sede hasta libera_at, resincroniza por trigger en sesion y libera sin cron
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
consumes: [../objects/salon/evento.md, ../objects/reservas/sesion.md, ../objects/reservas/reserva.md, ../objects/salon/pendiente.md]
produces: [../objects/salon/estado-salon.md]
---

# Apartado y liberación automática de reservas

Mecanismo que protege los lugares reservados de cada sede en la sesión en curso y los libera automáticamente al llegar a `libera_at` sin necesidad de un cron job.

## Input → Movement → Output

Entran la sesión en curso (`private.sesion_en_curso`), `evento.liberacion_min`, las filas de [Reserva](../objects/reservas/reserva.md) y los [Pendientes](../objects/salon/pendiente.md) en estado `pendiente` o `sentado`. Tanto Postgres (`private.apartado`) como el dominio cliente (`src/domain/sedes.ts`) restan el consumo sobre el total de la sede en la sección y devuelven `0` apenas `ahora >= inicio_at - liberacion_min`. Sale el cupo neto disponible para Puerta y el resync en vivo ante cualquier edición de reservas o tiempos.

## Why this shape

Un cron job de liberación puede retrasarse o fallar en hora pico; calcular `libera_at` dinámicamente en lectura y escritura (`mandar_grupo` y `domain/sedes.ts`) hace la liberación instantánea y determinística. Además, como `public.reserva` no tiene `SELECT` público ni Realtime directo por privacidad, el trigger `reserva_avisa_cambio` toca `public.sesion` (`where true` para cumplir `pg_safeupdate`) para que los clientes abiertos disparen un resync.

## Steps

1. Al editar reservas (Supervisor o Pastor) o cambiar `liberacion_min`, Postgres ejecuta `private.avisar_cambio_reserva()` (o el `update` de `guardar_liberacion`) sobre `public.sesion` con cláusula `where true` (`supabase/migrations/20261030000100_aviso_reserva_con_where.sql:4`, `supabase/migrations/20261023000300_liberacion_realtime.sql:4`).
2. Los clientes conectados a Realtime reciben el evento de `sesion` y disparan un `resync()` con debounce de 150 ms llamando a `obtener_estado_salon` (`src/state/sync.ts:58`).
3. En cada `mandar_grupo`, Postgres calcula `private.apartado(evento, seccion, p_sede)`: agrupa reservas de la sesión en curso por `(sede, sección)` y resta una sola vez sus pendientes `pendiente`/`sentado`, excluyendo la sede que está entrando (`supabase/migrations/20261026000100_sectores.sql:91`, `supabase/migrations/20261023000100_sedes.sql:143`).
4. En el cliente, `apartado()` y `apartarDelFondo()` replican exactamente el cálculo para mostrar disponibilidad y sugerencias coherentes usando `serverNow`/`offsetMs` (`src/domain/sedes.ts:50`, `src/domain/sedes.ts:61`, `src/domain/sedes.ts:87`).
5. Al cumplirse `clock_timestamp() >= inicio_at - liberacion_min`, tanto `private.apartado` como `liberada()` devuelven `0`/`true`, poniendo el sobrante a disposición del público general automáticamente.

## If you change this

- **Hits:** `private.apartado`, `private.sesion_en_curso`, `private.avisar_cambio_reserva` (nunca omitir `WHERE` por `pg_safeupdate`), `src/domain/sedes.ts` (`apartado`, `liberada`, `apartarDelFondo`), `mandar_grupo`, `obtener_estado_salon`
- **Does not hit:** `public.tramo` con `tipo = 'reservado'` (esos son fijos y nunca se liberan automáticamente)

## Surfaces

| Surface | Role |
|---|---|
| Puerta (`/puerta`) | Consume el cupo neto tras descontar `apartado` |
| Supervisor (`/supervisor/sesiones`, `/supervisor/reservas`) | Ajusta `liberacion_min` y reservas, disparando el trigger |
| Postgres (`private.apartado` + trigger) | Autoridad única del cupo y notificación Realtime |

## See

- Objects: [Reserva](../objects/reservas/reserva.md), [Sesión](../objects/reservas/sesion.md), [Evento](../objects/salon/evento.md), [Pendiente](../objects/salon/pendiente.md)
- Source: [20261026000100_sectores.sql](../../../supabase/migrations/20261026000100_sectores.sql)
- Source: [20261030000100_aviso_reserva_con_where.sql](../../../supabase/migrations/20261030000100_aviso_reserva_con_where.sql)
- Source: [sedes.ts](../../../src/domain/sedes.ts)
