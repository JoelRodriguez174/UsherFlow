---
type: object
title: Fila
description: Fila física en una sección; controla fragmentación y verificación visual del ujier
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000200_salon.sql
---

# Fila

Fila física de sillas móviles dentro de una sección (`public.fila` / `Fila` en `src/domain/types.ts`).

## Why this shape

La fila no guarda un contador global de sillas: delega los cupos a sus [Tramos](tramo.md) ordenados, porque una fila puede alternar tramos públicos y reservados. Sí posee `fragmentada` (booleano) y `verificada_en` (timestamp) porque el ujier evalúa si la fila está "junta" o revisada a nivel de fila completa.

## Shape

- `public.fila(id bigint PK, evento_id uuid, seccion in ('izquierda','centro','derecha'), numero > 0, fragmentada bool default false, verificada_en timestamptz)`, `unique(evento_id, seccion, numero)`.
- Regla de fragmentación: `se_levanto` marca `fragmentada = true` cuando `ocupadosFila >= 4` (`UMBRAL_FRAGMENTACION = 4`); `corregir_conteo` nunca fragmenta; `juntar_fila` limpia `fragmentada = false`.
- Una fila fragmentada solo admite grupos de `1` en `sugerirUbicacion` y `grupoMaxJuntoFila`.
- RLS: `SELECT` abierto a `anon`/`authenticated` (requerido por Realtime con `replica identity full`); toda escritura pasa por RPC `SECURITY DEFINER`.

Citations: `supabase/migrations/20261022000200_salon.sql:7`, `supabase/migrations/20261022000400_correcciones.sql:50`, `supabase/migrations/20261022000400_correcciones.sql:107`, `src/domain/types.ts:17`, `src/domain/fragmentacion.ts:5`, `src/domain/disponibilidad.ts:25`, `src/domain/sugerencia.ts:14`

## Connected to

- **owns:** [Tramo](tramo.md)
- **owned-by:** [Evento](evento.md)
- **joins:** [Sector](sector.md) (por rango lógico `numero between fila_desde and fila_hasta`, sin FK directa)
- **looks-like-but-is-not:** [Sector](sector.md) (agrupación lógica de filas, no contenedor físico)

## If you change this

- **Hits:** [Tramo](tramo.md), [Estado del salón](estado-salon.md), `src/domain/disponibilidad.ts`, `src/domain/sugerencia.ts`, `src/domain/fragmentacion.ts`, `src/state/salonReducer.ts:134` (`seLevanto`), `src/lib/rpc.ts` (`filaDesdeServidor`), `obtener_estado_salon`, `se_levanto`, `juntar_fila`, `verificar_fila`, `agregar_fila_al_fondo`
- **Does not hit:** `public.reserva` ni `public.sede` (salvo si el cambio altera el rango de `numero` cubierto por `public.sector`)

## Surfaces

| Surface | Role |
|---|---|
| Sección (`/seccion/[seccion]`) | Lee por Realtime; muta `fragmentada` / `verificada_en` vía RPC |
| Puerta (`/puerta`) | Lee resumen derivado de disponibilidad |
| Supervisor (`/supervisor/salon`) | Crea/reinicia filas con `aplicar_plantilla` / `reiniciar_salon` |

## See

- Source: [20261022000200_salon.sql](../../../../supabase/migrations/20261022000200_salon.sql)
- Source: [fragmentacion.ts](../../../../src/domain/fragmentacion.ts)
- Source: [sugerencia.ts](../../../../src/domain/sugerencia.ts)
