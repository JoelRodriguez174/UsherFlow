---
type: process
title: Autenticación de pastor de sede (2FA)
description: Activa cuenta, valida contraseña + OTP por email y habilita carga de reservas del pastor en /sede
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
consumes: [../objects/acceso/sede-pastor.md, ../objects/reservas/sede.md, ../objects/salon/evento.md]
produces: [../objects/acceso/sede-pastor.md, ../objects/reservas/reserva.md]
---

# Autenticación de pastor de sede (2FA)

Flujo de ingreso y operación autenticada del pastor de sede (`/sede/ingresar` → `/sede`) mediante lista blanca, contraseña, OTP de 6 dígitos por email y verificación 2FA en Postgres.

## Input → Movement → Output

Entra el email del pastor (cargado previamente por el supervisor en `public.sede_pastor`). Los route handlers `/api/sede/auth/*` aplican rate limit por IP/email, validan contraseña en cliente stateless (emitiendo cookie HMAC `icc_pwd_ok` de 10 min), verifican el código OTP de 6 dígitos y registran la sesión en `private.pastor_sesion_2fa`. Sale una sesión Supabase con cookies HttpOnly habilitada para leer eventos/mapa y guardar [Reservas](../objects/reservas/reserva.md) solo de su [Sede](../objects/reservas/sede.md).

## Why this shape

Sin el pase HMAC `icc_pwd_ok` un atacante podría pedir OTP y saltear la contraseña (degradando 2FA a 1FA); sin el trigger `trg_bloquear_registro_no_autorizado` cualquiera podría registrarse en Supabase Auth; sin `private.sede_de_pastor_autenticado()` comprobando `sede_pastor` en cada RPC, cambiar el email de una sede no revocaría sesiones ya abiertas.

## Steps

1. `POST /api/sede/auth/iniciar`: consulta `estado_email_pastor`; si no está en `sede_pastor` responde 403; si `cuenta_activa` es `true` pide contraseña, si es `false` dispara OTP de activación (`src/app/api/sede/auth/iniciar/route.ts:26`, `supabase/migrations/20261125000300_sede_pastor_clave_definida.sql:8`).
2. `POST /api/sede/auth/login`: valida contraseña con `crearSupabaseSinCookies()` (no persiste sesión aún), envía OTP (`shouldCreateUser: false`) y setea cookie HttpOnly `icc_pwd_ok` firmada con HMAC (`src/app/api/sede/auth/login/route.ts:44`, `src/lib/pastorAuth.ts:88`).
3. `POST /api/sede/auth/verificar-codigo`: en modo `login` exige `verificarPaseLogin(icc_pwd_ok, email)`; verifica el código con `verifyOtp` y llama `confirmar_2fa_pastor` (valida JWT + `amr:otp` reciente y escribe `private.pastor_sesion_2fa`) (`src/app/api/sede/auth/verificar-codigo/route.ts:45`, `supabase/migrations/20261125000200_auth_pastor_2fa.sql:156`).
4. En activación/recuperación, `POST /api/sede/auth/definir-clave` comprueba `sesion_2fa_valida()` (`private.pastor_con_2fa()`), actualiza la contraseña en Auth y ejecuta `marcar_clave_pastor_definida()` (`src/app/api/sede/auth/definir-clave/route.ts:22`, `supabase/migrations/20261129000100_hardening_auth_y_reservas.sql:221`).
5. Ya en `/sede`, `GET /api/sede/sesion`, `GET /api/sede/mapa` y `POST /api/sede/reservas` llaman a `obtener_eventos_pastor`, `obtener_mapa_sede_auth` y `guardar_reservas_sede_auth`, que exigen `private.sede_de_pastor_autenticado()` (`src/app/api/sede/reservas/route.ts:23`, `supabase/migrations/20261129000100_hardening_auth_y_reservas.sql:200`).

## If you change this

- **Hits:** `src/app/api/sede/auth/*`, `src/app/api/sede/{sesion,mapa,reservas}/route.ts`, `src/lib/pastorAuth.ts`, `src/lib/supabaseServer.ts`, `SedePagina.tsx`, `20261125000200_auth_pastor_2fa.sql`, `20261129000100_hardening_auth_y_reservas.sql`
- **Does not hit:** `src/lib/acceso.ts` (claves de ujier/supervisor), `/puerta` ni `/seccion/[seccion]`

## Surfaces

| Surface | Role |
|---|---|
| Pastor (`/sede/ingresar`, `/sede`) | Ejecuta todo el flujo de login/activación y guarda reservas |
| Route handlers (`/api/sede/*`) | Puente SSR con cookies HttpOnly y rate limiter en memoria |
| Postgres (`auth.users` + `private.pastor_sesion_2fa`) | Enforce final de lista blanca, 2FA y `clave_definida_en` |

## See

- Objects: [Cuenta de pastor (2FA)](../objects/acceso/sede-pastor.md), [Sede](../objects/reservas/sede.md), [Reserva](../objects/reservas/reserva.md)
- Source: [iniciar/route.ts](../../../src/app/api/sede/auth/iniciar/route.ts)
- Source: [verificar-codigo/route.ts](../../../src/app/api/sede/auth/verificar-codigo/route.ts)
- Source: [20261129000100_hardening_auth_y_reservas.sql](../../../supabase/migrations/20261129000100_hardening_auth_y_reservas.sql)
