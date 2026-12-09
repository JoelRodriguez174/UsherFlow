# Pipeline de release — UsherFlow

Prepara y valida un cambio crítico o versión antes de pushear a `main` o desplegar a producción, frenando en cada check antes de avanzar. **Cuándo usarlo:** en cambios críticos (SQL/RLS, auth/2FA, refactors grandes) o pre-producción — no hace falta para retoques chicos.

## Dónde vive cada cosa

| Carpeta | Qué guarda |
|---|---|
| [CONTEXT.md](CONTEXT.md) | El pipeline en una pantalla (etapas, fábrica vs. producto y cómo leer estado) |
| `stages/` | Las 3 etapas numeradas en orden (`01_impacto`, `02_verificacion`, `03_checklist-prod`) |
| [_shared/criterios-release.md](_shared/criterios-release.md) | Fábrica (L3): reglas fijas que aplican en toda corrida |

## Enrutar según lo que acaba de pasar

| Si… | Andá a | Y frená en |
|---|---|---|
| Arrancás un release / cambio grande | [01_impacto](stages/01_impacto/CONTEXT.md) | Check humano sobre `output/impacto.md` |
| `01_impacto` pasó su check | [02_verificacion](stages/02_verificacion/CONTEXT.md) | `output/check.md` (`pass` / `fail: <motivo>`) |
| `02_verificacion` tiene `check.md` en `pass` | [03_checklist-prod](stages/03_checklist-prod/CONTEXT.md) | Checklist de seguridad + aprobación del dueño |
| Te piden estado del release | Escaneá `stages/*/output/` y cada `check.md` | Reportá lo que existe en disco |

## La única regla

Ninguna etapa avanza si la etapa anterior no tiene su salida aprobada (o si su `check.md` empieza con `fail:`).
