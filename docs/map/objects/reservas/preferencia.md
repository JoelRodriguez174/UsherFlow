---
type: object
title: Preferencia
description: Preferencia histórica de sector por sede (leftover; ya no se escribe desde la UI del pastor)
cluster: reservas
universe: leftover
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261026000100_sectores.sql
---

# Preferencia

Relación `public.preferencia(sede_id, sector_id)` creada en la Etapa 3 para que cada sede marcara sectores preferidos antes de que el pastor pasara a cargar reservas directas en el mapa. **Universo: `leftover`.**

## Why this shape

Hoy ningún componente de `src/` invoca `guardar_preferencias`: el portal `/sede` permite cargar reservas directamente por sector y sesión (`guardar_reservas_sede_auth`). Sin embargo, el supervisor todavía **lee** el arreglo `preferencias` que devuelve `obtener_mapa_supervisor` para mostrar avisos al editar sectores y resaltar sectores pedidos en `MapaSupervisor`.

## Shape

- `public.preferencia(sede_id uuid FK cascade, sector_id bigint FK cascade)`, `PK (sede_id, sector_id)`.
- RLS activada sin policies; solo accesible por RPC (`guardar_preferencias`, `obtener_mapa_supervisor`, `obtener_mapa_sede`).
- `guardar_sectores` (`20261026000600`) conserva filas de `preferencia` cuando un sector mantiene exactamente su rango `(seccion, fila_desde, fila_hasta)`.
- **No confundir** con `src/lib/ajustes.ts` ("Preferencias locales del dispositivo" en `localStorage` para sonido y modo pico).

Citations: `supabase/migrations/20261026000100_sectores.sql:22`, `supabase/migrations/20261026000300_pastor_sede.sql:94`, `supabase/migrations/20261026000600_sectores_conservar_preferencias.sql:5`, `src/components/supervisor/MapaSupervisor.tsx:63`, `src/components/supervisor/pasos/SalonPaso.tsx:116`

## Connected to

- **owns:** ninguno
- **owned-by:** [Sede](sede.md) y [Sector](../salon/sector.md) (`on delete cascade`)
- **joins:** [Sede](sede.md), [Sector](../salon/sector.md)
- **looks-like-but-is-not:** `src/lib/ajustes.ts` (ajustes locales de sonido/modo pico del navegador)

## If you change this

- **Hits:** `obtener_mapa_supervisor`, `guardar_sectores`, `MapaSupervisor.tsx`, `SalonPaso.tsx`, `SedePanel.tsx` (tipo `preferencias: number[]`), tests `pgTAP` de sectores/preferencias
- **Does not hit:** flujo de reservas activas del pastor (`/api/sede/reservas`) ni operación Puerta/Sección

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`MapaSupervisor`, `SalonPaso`) | Solo lectura (aviso al editar sectores y leyenda "Pedido por alguna sede") |
| Pastor de sede (`SedePanel`) | Lee campo en respuesta pero no escribe (`guardar_preferencias` sin llamadores en `src/`) |

## See

- Source: [20261026000100_sectores.sql](../../../../supabase/migrations/20261026000100_sectores.sql)
- Source: [MapaSupervisor.tsx](../../../../src/components/supervisor/MapaSupervisor.tsx)
- Source: [SalonPaso.tsx](../../../../src/components/supervisor/pasos/SalonPaso.tsx)
