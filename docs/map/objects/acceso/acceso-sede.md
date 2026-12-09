---
type: object
title: Acceso Sede (legacy)
description: Clave secreta por enlace para /sede sin cuenta (leftover; reemplazada por Cuenta de pastor 2FA)
cluster: acceso
universe: leftover
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261026000100_sectores.sql
---

# Acceso Sede (legacy)

Clave secreta por par `(evento_id, sede_id)` (`public.acceso_sede`) pensada originalmente para abrir `/sede` vía `/entrar?k=<clave>&rol=sede`. **Universo: `leftover`.**

## Why this shape

Fue reemplazada como camino principal por [Cuenta de pastor (2FA)](sede-pastor.md). Ninguna pantalla de `src/` llama hoy a `generar_acceso_sede`, pero `SedePagina.tsx` conserva el fallback `clave_legacy` (cuando existe clave en `sessionStorage` y no hay sesión 2FA) y `SedePanel.tsx` mantiene las llamadas a `obtener_mapa_sede` y `guardar_reservas_sede` para ese modo.

## Shape

- `public.acceso_sede(evento_id uuid FK cascade, sede_id uuid FK cascade, clave text unique)`, `PK (evento_id, sede_id)`.
- RLS activada sin policies; resuelta por `private.sede_de_clave(p_clave)`.
- RPCs legacy asociadas: `generar_acceso_sede`, `obtener_mapa_sede`, `guardar_reservas_sede`, `obtener_reservas_sede`.

Citations: `supabase/migrations/20261026000100_sectores.sql:30`, `supabase/migrations/20261026000200_sectores_supervisor.sql:137`, `supabase/migrations/20261026000300_pastor_sede.sql:13`, `src/components/paginas/SedePagina.tsx:57`, `src/components/sede/SedePanel.tsx:117`, `src/components/sede/SedePanel.tsx:277`

## Connected to

- **owns:** ninguno
- **owned-by:** [Evento](../salon/evento.md) y [Sede](../reservas/sede.md) (`on delete cascade`)
- **joins:** [Reserva](../reservas/reserva.md) (vía `guardar_reservas_sede`)
- **looks-like-but-is-not:** [Cuenta de pastor (2FA)](sede-pastor.md) (camino principal `live` de `/sede`)

## If you change this

- **Hits:** `SedePagina.tsx` (rama `clave_legacy`), `SedePanel.tsx` (props `clave`), `src/components/sede/SedePanel.test.tsx`, `private.sede_de_clave`, tests `pgTAP` de pastor por clave
- **Does not hit:** `/api/sede/*`, `public.sede_pastor` ni `private.pastor_sesion_2fa`

## Surfaces

| Surface | Role |
|---|---|
| `/entrar?rol=sede` → `SedePagina` | Fallback `clave_legacy` si no hay sesión autenticada |
| Supervisor (`/supervisor/sedes`) | Ya no genera claves (`generar_acceso_sede` sin llamadores en `src/`) |

## See

- Source: [20261026000100_sectores.sql](../../../../supabase/migrations/20261026000100_sectores.sql)
- Source: [SedePagina.tsx](../../../../src/components/paginas/SedePagina.tsx)
- Source: [SedePanel.tsx](../../../../src/components/sede/SedePanel.tsx)
