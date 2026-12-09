---
type: object
title: Sector
description: Rango lógico de filas (fila_desde..fila_hasta) dentro de una sección para asignar reservas
cluster: salon
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261026000100_sectores.sql
---

# Sector

Agrupación lógica de [Filas](fila.md) consecutivas dentro de una sección (`public.sector` / `Sector` en `src/domain/sedes.ts`). **No confundir** con *sección* (`izquierda`, `centro`, `derecha`).

## Why this shape

Los pastores de sede y el supervisor asignan reservas por zonas del salón (ej. "Adelante", "Medio") sin atar una reserva a sillas numeradas ni imponer una fila exacta al ujier de sección. El rango `fila_desde..fila_hasta` permite calcular capacidad dinámicamente sobre los tramos públicos reales y avisar sin bloquear si un ujier sienta a una sede fuera de su sector.

## Shape

- `public.sector(id bigint PK, evento_id uuid, seccion, nombre, fila_desde > 0, fila_hasta >= fila_desde, orden default 0)`, `unique(evento_id, seccion, nombre)`.
- Capacidad calculada: `private.capacidad_sector(p_sector)` suma `tramo.capacidad` donde `tipo = 'publico'` en el rango `fila_desde..fila_hasta`.
- Protección referencial: `reserva.sector_id` tiene `on delete restrict` — `guardar_sectores` bloquea cambios destructivos si ya hay reservas asignadas (`SECTORES_CON_ASIGNACIONES`).
- Conserva [Preferencias](../reservas/preferencia.md) (`leftover`) solo en sectores cuyo rango no cambia (`20261026000600`).
- Realtime: `replica identity full` + `SELECT` abierto.

Citations: `supabase/migrations/20261026000100_sectores.sql:10`, `supabase/migrations/20261026000100_sectores.sql:70`, `supabase/migrations/20261026000600_sectores_conservar_preferencias.sql:5`, `src/domain/sedes.ts:27`, `src/domain/preparacion.ts:60`

## Connected to

- **owns:** ninguno (referenciado por [Reserva](../reservas/reserva.md), [Pendiente](pendiente.md) y [Preferencia](../reservas/preferencia.md))
- **owned-by:** [Evento](evento.md)
- **joins:** [Fila](fila.md) (por rango `numero between fila_desde and fila_hasta`)
- **looks-like-but-is-not:** `Seccion` (`'izquierda' | 'centro' | 'derecha'`, un tercio fijo del salón)

## If you change this

- **Hits:** `guardar_sectores`, `private.capacidad_sector`, `sentar_pendiente` (cálculo de `fuera_de_sector`), `obtener_mapa_supervisor`, `obtener_mapa_sede_auth`, `src/domain/preparacion.ts` (`calcularSalon`, `calcularReservas`), `src/domain/sedes.ts` (`sectorDeFila`)
- **Does not hit:** `sugerirUbicacion` (que ordena por `fila.numero` y fragmentación, no por sector)

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/salon`) | Crea/edita sectores vía `guardar_sectores` |
| Pastor de sede (`/sede`) | Lee mapa de sectores y reserva cupo por sector |
| Sección (`/seccion/[seccion]`) | Lee sectores para etiquetar avisos `fueraDeSector` |

## See

- Source: [20261026000100_sectores.sql](../../../../supabase/migrations/20261026000100_sectores.sql)
- Source: [20261026000600_sectores_conservar_preferencias.sql](../../../../supabase/migrations/20261026000600_sectores_conservar_preferencias.sql)
- Source: [sedes.ts](../../../../src/domain/sedes.ts)
