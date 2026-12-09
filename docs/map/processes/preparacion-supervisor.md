---
type: process
title: Preparación del Supervisor (6 pasos)
description: Configura salón, sesiones, sedes, reservas, QR y revisión antes del servicio con reglas puras de progreso
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
consumes: [../objects/acceso/acceso.md, ../objects/salon/evento.md, ../objects/salon/estado-salon.md]
produces: [../objects/salon/fila.md, ../objects/salon/tramo.md, ../objects/salon/sector.md, ../objects/reservas/sesion.md, ../objects/reservas/sede.md, ../objects/acceso/sede-pastor.md, ../objects/reservas/reserva.md]
---

# Preparación del Supervisor (6 pasos)

Flujo guiado del Supervisor en `/supervisor/*` para dejar listo el evento antes de abrir puertas: **Salón → Eventos (`sesiones`) → Sedes → Reservas → QR de ujieres → Revisión**.

## Input → Movement → Output

Entra la clave de supervisor (vía `/entrar?rol=supervisor` o `/acceso-supervisor`) y la configuración del evento (plantilla, sectores, horarios, emails de pastores y planilla `.xlsx`/CSV). `usePreparacion` y `src/domain/preparacion.ts` (`calcularPasos`) evalúan requisitos, bloqueos y avisos sobre el estado real del servidor; cada paso ejecuta su RPC de supervisor (`p_supervisor = true`). Sale un evento verificado con filas/sectores sin solape, sesiones, sedes con emails autorizados, reservas y QRs listos.

## Why this shape

Centralizar el cálculo de requisitos/bloqueos en una función pura (`calcularPasos`) garantiza que la barra de pasos, la portada `/supervisor` y la pantalla `/supervisor/revision` nunca discrepen, y evita bloqueos rígidos innecesarios (por ejemplo, `reservas` no depende de `sedes` porque `importar_reservas` crea sedes automáticamente, y un paso ya completado no se vuelve a bloquear si uno anterior pierde un requisito).

## Steps

1. `src/app/supervisor/layout.tsx` delega en `src/components/supervisor/SupervisorShell.tsx`, que valida la clave de supervisor, monta `<SalonProvider>` (lectura de `filas`/`derivado`) y comparte el estado de preparación entre las 6 subrutas (`src/components/supervisor/SupervisorShell.tsx:146`, `src/domain/preparacion.ts:34`).
2. **Paso 1 · Salón (`/supervisor/salon`):** aplica plantilla (`aplicar_plantilla`), ajusta capacidades (`modificar_capacidad_tramo`) y define sectores sin solape (`guardar_sectores`) (`src/domain/preparacion.ts:60`).
3. **Paso 2 · Eventos (`/supervisor/sesiones`):** crea/edita sesiones con `inicio_at`/`fin_at` (`guardar_sesion`) y fija `liberacion_min` (`guardar_liberacion`) (`src/domain/preparacion.ts:88`).
4. **Paso 3 · Sedes (`/supervisor/sedes`):** da de alta sedes (`guardar_sede`), fija `fecha_limite` (`guardar_fecha_limite`) y carga emails autorizados de pastores (`guardar_email_sede`, `importar_emails_sedes`) (`src/domain/preparacion.ts:99`).
5. **Paso 4 · Reservas (`/supervisor/reservas`):** importa/edita reservas por sede y sector (`importar_reservas`) validando topes de capacidad (`src/domain/preparacion.ts:123`).
6. **Paso 5 y 6 · QR (`/supervisor/qr`) y Revisión (`/supervisor/revision`):** expone/rota claves (`obtener_claves`, `regenerar_claves`) y consolida requisitos y avisos de todos los pasos (`src/domain/preparacion.ts:184`).

## If you change this

- **Hits:** `src/domain/preparacion.ts`, `src/components/supervisor/SupervisorShell.tsx`, `src/components/supervisor/usePreparacion.ts`, `src/components/supervisor/pasos/*`, `src/state/SalonProvider.tsx` (consumido en lectura por `usePreparacion`, `PasosInicio` y `SalonPaso`)
- **Does not hit:** mutaciones en vivo de Puerta/Sección (`mandar`, `sentar`, `seLevanto` en `src/state/salonReducer.ts`) ni `/api/sede/auth/*`

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/*`) | Ejecuta y monitorea los 6 pasos |
| `src/domain/preparacion.ts` | Fuente pura de requisitos, bloqueos y avisos |

## See

- Objects: [Evento](../objects/salon/evento.md), [Sector](../objects/salon/sector.md), [Sesión](../objects/reservas/sesion.md), [Sede](../objects/reservas/sede.md), [Reserva](../objects/reservas/reserva.md), [Acceso](../objects/acceso/acceso.md)
- Source: [preparacion.ts](../../../src/domain/preparacion.ts)
- Source: [usePreparacion.ts](../../../src/components/supervisor/usePreparacion.ts)
