---
type: object
title: Sede
description: Iglesia o sede invitada; entidad global que sobrevive entre conferencias
cluster: reservas
universe: live
status: verified
verified_at: 2026-12-08
verified_commit: c630cb6
entity: supabase/migrations/20261022000100_base.sql
---

# Sede

Iglesia o sede invitada que reserva cupo en las conferencias (`public.sede`). No pertenece a un solo evento: es un catálogo global compartido.

## Why this shape

Las mismas sedes asisten a múltiples conferencias y mantienen su pastor autorizado (`sede_pastor`). Unificar nombres sin acentos ni mayúsculas (`private.sin_acentos` en SQL y `normalizar` en `src/domain/preparacion.ts`) evita duplicados tipo `"Catán"` vs `"catan"` al importar planillas o crear sedes a mano.

## Shape

- `public.sede(id uuid PK, nombre text unique, creado_en)`.
- RLS activada sin policies; todo acceso pasa por RPCs `SECURITY DEFINER`.
- `guardar_sede` y `importar_reservas` resuelven por nombre normalizado sin acentos (`private.sin_acentos`) y crean sedes nuevas automáticamente si no existen al importar.
- `src/domain/preparacion.ts` detecta nombres sospechosamente parecidos (`casiIguales`, 1 letra de diferencia sin dígitos) y sedes sin email autorizado o sin reservas.

Citations: `supabase/migrations/20261022000100_base.sql:49`, `supabase/migrations/20261026000900_sede_sin_acentos.sql:8`, `supabase/migrations/20261026000900_sede_sin_acentos.sql:174`, `src/domain/preparacion.ts:44`, `src/domain/preparacion.ts:99`

## Connected to

- **owns:** [Cuenta de pastor](../acceso/sede-pastor.md) (1:0..1, `on delete cascade`), [Acceso Sede](../acceso/acceso-sede.md), [Preferencia](preferencia.md)
- **owned-by:** ninguno (catálogo global)
- **joins:** [Reserva](reserva.md), [Pendiente](../salon/pendiente.md)
- **looks-like-but-is-not:** [Sector](../salon/sector.md) (una sede es una delegación visitante; un sector es una zona física de filas)

## If you change this

- **Hits:** `guardar_sede`, `importar_reservas_core`, `guardar_email_sede`, `importar_emails_sedes`, `obtener_mapa_supervisor`, `mandar_grupo` (valida `p_sede`), `src/domain/preparacion.ts` (`calcularSedes`)
- **Does not hit:** `public.fila`, `public.tramo` ni `public.acceso` (claves de ujieres)

## Surfaces

| Surface | Role |
|---|---|
| Supervisor (`/supervisor/sedes`, `/supervisor/reservas`) | Crea sedes, asigna emails de pastores e importa reservas |
| Puerta (`/puerta`) | Selecciona sede opcional al mandar un grupo con reserva |
| Pastor de sede (`/sede`) | Opera restringido a la `sede_id` vinculada a su email en `sede_pastor` |

## See

- Source: [20261022000100_base.sql](../../../../supabase/migrations/20261022000100_base.sql)
- Source: [20261026000900_sede_sin_acentos.sql](../../../../supabase/migrations/20261026000900_sede_sin_acentos.sql)
- Source: [preparacion.ts](../../../../src/domain/preparacion.ts)
