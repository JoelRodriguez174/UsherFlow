---
type: object
title: Evento
description: Conferencia raíz que agrupa salón, sesiones, sectores, claves y configuración de liberación
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000100_base.sql
---

# Evento

Conferencia completa (`public.evento`). **No confundir** con "Eventos" en la UI del Supervisor (`/supervisor/sesiones`), que son filas de [Sesión](../reservas/sesion.md).

## Why this shape

Aísla toda la operación por `evento_id` para soportar múltiples conferencias en la misma base sin que las claves de un evento puedan leer o mutar otro. Además centraliza los dos relojes globales de preparación y operación: `liberacion_min` (liberación automática de reservas) y `fecha_limite` (cierre de carga para pastores).

## Shape

- `public.evento(id uuid PK, nombre text, creado_en, liberacion_min int [0..180, default 20], fecha_limite timestamptz)`.
- RLS activada sin policies; solo `crear_evento` (rol `service_role`) crea eventos y su fila hermana en `public.acceso`.
- Borrar un evento borra en cascada `sesion`, `acceso`, `acceso_sede`, `fila`, `sector`, `pendiente` y `registro` (pero **no** `public.sede`, que es global).

Citations: `supabase/migrations/20261022000100_base.sql:35`, `supabase/migrations/20261022000100_base.sql:114`, `supabase/migrations/20261023000100_sedes.sql:18`, `supabase/migrations/20261026000100_sectores.sql:37`

## Connected to

- **owns:** [Fila](fila.md), [Sector](sector.md), [Pendiente](pendiente.md), [Registro](registro.md), [Sesión](../reservas/sesion.md), [Acceso](../acceso/acceso.md), [Acceso Sede](../acceso/acceso-sede.md)
- **owned-by:** ninguno (raíz de aislamiento)
- **joins:** [Sede](../reservas/sede.md) (indirecto vía [Reserva](../reservas/reserva.md) y [Acceso Sede](../acceso/acceso-sede.md))
- **looks-like-but-is-not:** [Sesión](../reservas/sesion.md) (la UI del Supervisor llama "Eventos" a las sesiones)

## If you change this

- **Hits:** `private.evento_de_clave`, `guardar_liberacion`, `guardar_fecha_limite`, `obtener_eventos_pastor`, `obtener_mapa_supervisor`, `obtener_reservas`, [Liberación de reservas](../../processes/liberacion-reservas.md)
- **Does not hit:** `public.sede` ni `public.sede_pastor` (son globales y sobreviven entre conferencias)

## Surfaces

| Surface | Role |
|---|---|
| `service_role` (SQL / Studio) | Crea con `crear_evento` |
| Supervisor (`/supervisor/*`) | Lee y actualiza `liberacion_min` / `fecha_limite` vía RPC |
| Pastor de sede (`/sede`) | Lee lista de eventos vía `obtener_eventos_pastor` |

## See

- Source: [20261022000100_base.sql](../../../../supabase/migrations/20261022000100_base.sql)
- Source: [20261023000100_sedes.sql](../../../../supabase/migrations/20261023000100_sedes.sql)
- Source: [20261026000100_sectores.sql](../../../../supabase/migrations/20261026000100_sectores.sql)
