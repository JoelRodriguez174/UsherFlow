---
type: object
title: Acceso (claves de evento)
description: Claves secretas de ujier y supervisor por evento; entran por enlace/QR y viajan en cada RPC
cluster: acceso
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000100_base.sql
---

# Acceso (claves de evento)

Par de claves secretas por conferencia (`public.acceso`: `clave_ujier` y `clave_supervisor`) más su almacenamiento en pestaña (`src/lib/acceso.ts`, `sessionStorage`). Es el mecanismo de autenticación para Puerta, Sección y Supervisor (sin cuentas).

## Why this shape

En conferencia los ujieres rotan teléfonos y necesitan entrar en 2 segundos escaneando un QR sin crear cuentas. La validación vive 100% en Postgres (`private.evento_de_clave`): el parámetro `rol` en `/entrar?k=<clave>&rol=...` solo decide a qué pantalla redirigir, nunca otorga permisos; la clave de supervisor incluye permisos de ujier (`p_supervisor = false`).

## Shape

- `public.acceso(evento_id uuid PK FK cascade, clave_ujier text unique, clave_supervisor text unique, rotada_en timestamptz)`.
- RLS activada, cero policies, privilegios revocados. Nunca activar `log_statement='all'` porque las claves viajan como parámetro de las RPC.
- `private.evento_de_clave(p_clave, p_supervisor)`: lanza `CLAVE_INVALIDA`, traducida a `ClaveInvalidaError` en `src/lib/rpc.ts:46` (la UI deja de reintentar y pide un QR nuevo).
- `src/lib/acceso.ts` guarda `{ clave, rol }` en `sessionStorage` bajo `usherflow.acceso`; `/entrar` usa `router.replace` para no dejar la clave en el historial.

Citations: `supabase/migrations/20261022000100_base.sql:55`, `supabase/migrations/20261022000100_base.sql:77`, `supabase/migrations/20261022000500_supervisor.sql:48`, `supabase/migrations/20261022000500_supervisor.sql:84`, `src/lib/acceso.ts:12`, `src/app/entrar/EntrarContenido.tsx:30`, `src/lib/rpc.ts:6`

## Connected to

- **owns:** ninguno
- **owned-by:** [Evento](../salon/evento.md) (`on delete cascade`)
- **joins:** ninguno
- **looks-like-but-is-not:** [Cuenta de pastor](sede-pastor.md) (usa Supabase Auth + cookies HttpOnly + 2FA, no `public.acceso`)

## If you change this

- **Hits:** `private.evento_de_clave`, `obtener_claves`, `regenerar_claves`, `src/lib/acceso.ts`, `src/lib/rpc.ts` (`ClaveInvalidaError`), `src/app/entrar/EntrarContenido.tsx`, `src/app/supervisor/layout.tsx`, `AccesoSupervisor.tsx`
- **Does not hit:** `/api/sede/auth/*`, `public.sede_pastor` ni `private.pastor_sesion_2fa`

## Surfaces

| Surface | Role |
|---|---|
| Puerta / Sección (`/entrar`, `/puerta`, `/seccion/[seccion]`) | Guardan `clave_ujier` en `sessionStorage` y la envían en cada RPC |
| Supervisor (`/acceso-supervisor`, `/supervisor/qr`) | Lee claves (`obtener_claves`) y rota (`regenerar_claves`) |

## See

- Source: [20261022000100_base.sql](../../../../supabase/migrations/20261022000100_base.sql)
- Source: [acceso.ts](../../../../src/lib/acceso.ts)
- Source: [EntrarContenido.tsx](../../../../src/app/entrar/EntrarContenido.tsx)
