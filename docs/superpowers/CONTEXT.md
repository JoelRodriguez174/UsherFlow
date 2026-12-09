# Historial de diseño y planes (`docs/superpowers/`)

Registro cronológico de los specs aprobados (`specs/`) y planes de implementación ejecutados (`plans/`). **Para el estado vivo del código, citas y análisis de impacto, usá primero el [Mapa del sistema](../map/AGENTS.md)**: ante cualquier diferencia entre un spec viejo y el código actual, manda el código.

## Specs (`specs/`)

| Fecha | Documento | Estado | Notas de vigencia |
|---|---|---|---|
| 2026-10-22 | [2026-10-22-usherflow-rediseno-y-reservas-design.md](specs/2026-10-22-usherflow-rediseno-y-reservas-design.md) | `parcialmente-superado` | Diseño base de Etapa 1 (Puerta/Sección, roles, anti-objetivos) vigente; su §5 de reservas fue reemplazada por Etapa 2. |
| 2026-10-22 | [2026-10-22-usherflow-etapa-2-design.md](specs/2026-10-22-usherflow-etapa-2-design.md) | `parcialmente-superado` | Cuentas de apartado y liberación (§4) vigentes; las reservas por sección fueron extendidas a sectores en Etapa 3. |
| 2026-10-25 | [2026-10-25-usherflow-mapa-preferencias-design.md](specs/2026-10-25-usherflow-mapa-preferencias-design.md) | `parcialmente-superado` | Sectores y mapa vigentes; `preferencia` y `acceso_sede` fueron retiradas en la migración `20261209` tras el mapa de reservas y cuentas 2FA. |
| 2026-10-26 | [2026-10-26-usherflow-supervisor-rutas-design.md](specs/2026-10-26-usherflow-supervisor-rutas-design.md) | `vigente` | Arquitectura del Supervisor en 6 pasos (`/supervisor/*`). |
| 2026-11-21 | [2026-11-21-sede-mapa-reservas-design.md](specs/2026-11-21-sede-mapa-reservas-design.md) | `vigente` | Carga directa de reservas por el pastor desde el mapa (`/sede`). |
| 2026-11-25 | [2026-11-25-cuentas-pastores-sede-design.md](specs/2026-11-25-cuentas-pastores-sede-design.md) | `vigente` | Cuentas de pastores con lista blanca (`sede_pastor`) y 2FA (`private.pastor_sesion_2fa`), endurecido en migración `20261129`. |

## Planes ejecutados (`plans/`)

| Fecha | Plan | Estado |
|---|---|---|
| 2026-10-22 | [2026-10-22-usherflow-etapa-1.md](plans/2026-10-22-usherflow-etapa-1.md) | `implementado` |
| 2026-10-22 | [2026-10-22-usherflow-etapa-2.md](plans/2026-10-22-usherflow-etapa-2.md) | `implementado` |
| 2026-10-26 | [2026-10-26-usherflow-etapa-3.md](plans/2026-10-26-usherflow-etapa-3.md) | `implementado` |
| 2026-10-26 | [2026-10-26-usherflow-supervisor-rutas.md](plans/2026-10-26-usherflow-supervisor-rutas.md) | `implementado` |
| 2026-11-25 | [2026-11-25-cuentas-pastores-sede-plan.md](plans/2026-11-25-cuentas-pastores-sede-plan.md) | `implementado` |

## Archivo (`_archive/`)

- `docs/_archive/PLAN.md`: plan original superado desde la Etapa 1 (conservado solo como referencia histórica).
