---
type: object
title: Cuenta de pastor (2FA)
description: Lista blanca de emails por sede (sede_pastor) y sesiones OTP verificadas (pastor_sesion_2fa)
cluster: acceso
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261125000100_sede_pastor.sql
---

# Cuenta de pastor (2FA)

Sistema de autenticación con cuenta y doble factor para pastores de sede: lista blanca `public.sede_pastor` + tabla privada de sesiones verificadas `private.pastor_sesion_2fa` + pase HMAC efímero (`src/lib/pastorAuth.ts`) sobre Supabase Auth.

## Why this shape

Los pastores cargan reservas antes de la conferencia desde fuera del salón, por lo que una clave estática compartible era frágil. La defensa en profundidad bloquea altas no autorizadas en `auth.users` con trigger, exige `clave_definida_en` + sesión 2FA activa en cada RPC, y revoca el acceso de inmediato si el supervisor cambia o quita el email de la sede.

## Shape

- `public.sede_pastor(sede_id uuid PK FK cascade, email text unique normalizado, clave_definida_en timestamptz, updated_at)` — RLS sin policies, solo RPCs de supervisor (`guardar_email_sede`, `importar_emails_sedes`) y RPCs autenticadas.
- `private.pastor_sesion_2fa(user_id uuid FK auth.users cascade, session_id text, verificado_en, expira_en)`, PK `(user_id, session_id)`.
- Trigger `trg_bloquear_registro_no_autorizado` (`before insert on auth.users`) rechaza cualquier email que no esté en `public.sede_pastor`.
- Separación de guardas (`20261129000100`): `private.pastor_con_2fa()` (permite definir contraseña vía `sesion_2fa_valida` / `marcar_clave_pastor_definida`) vs. `private.sede_de_pastor_autenticado()` (exige además `clave_definida_en is not null` para mapa/reservas).
- Cookie `icc_pwd_ok` firmada con HMAC (`PASTOR_AUTH_SECRET || SUPABASE_SERVICE_ROLE_KEY`, TTL 10 min) garantiza en `/api/sede/auth/verificar-codigo` que en modo `login` se superó la contraseña antes del OTP.

Citations: `supabase/migrations/20261125000100_sede_pastor.sql:12`, `supabase/migrations/20261125000200_auth_pastor_2fa.sql:14`, `supabase/migrations/20261125000200_auth_pastor_2fa.sql:40`, `supabase/migrations/20261125000300_sede_pastor_clave_definida.sql:4`, `supabase/migrations/20261129000100_hardening_auth_y_reservas.sql:157`, `src/lib/pastorAuth.ts:88`

## Connected to

- **owns:** ninguno (vinculado 1:1 con [Sede](../reservas/sede.md) y `auth.users`)
- **owned-by:** [Sede](../reservas/sede.md) (`on delete cascade`)
- **joins:** `auth.users` (Supabase Auth), [Reserva](../reservas/reserva.md) (vía RPCs `*_auth`)
- **looks-like-but-is-not:** [Acceso Sede](acceso-sede.md) (clave legacy por enlace sin cuenta) ni [Acceso](acceso.md) (claves de ujieres/supervisor)

## If you change this

- **Hits:** `src/app/api/sede/auth/*` (6 endpoints), `src/app/api/sede/{sesion,mapa,reservas}/route.ts`, `src/lib/pastorAuth.ts`, `src/lib/supabaseServer.ts`, `SedesPaso.tsx`, `SedePagina.tsx`, [Autenticación de pastor 2FA](../../processes/auth-pastor-sede.md)
- **Does not hit:** `/puerta`, `/seccion/[seccion]` ni `private.evento_de_clave`

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/sedes`) | Carga/importa/quita emails autorizados (`guardar_email_sede`, `importar_emails_sedes`) |
| Pastor (`/sede/ingresar`, `/sede`) | Activa cuenta, inicia sesión 2FA y opera reservas vía `/api/sede/*` |

## See

- Source: [20261125000200_auth_pastor_2fa.sql](../../../../supabase/migrations/20261125000200_auth_pastor_2fa.sql)
- Source: [20261129000100_hardening_auth_y_reservas.sql](../../../../supabase/migrations/20261129000100_hardening_auth_y_reservas.sql)
- Source: [pastorAuth.ts](../../../../src/lib/pastorAuth.ts)
