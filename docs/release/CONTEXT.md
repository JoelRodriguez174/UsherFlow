# Pipeline de release — el flujo en una pantalla

Flujo en una línea: **medir impacto con el mapa → verificar automáticamente con comandos → auditar en frío y aprobar despliegue**.

| Etapa | Trabajo |
|---|---|
| `01_impacto` | Mapear radio de impacto y nivel de riesgo |
| `02_verificacion` | Ejecutar lint, tests, mapa y build |
| `03_checklist-prod` | Revisión en frío y aprobación de salida |

Cada etapa define en su propio `CONTEXT.md` sus entradas exactas (`Inputs` / `Do NOT load`), pasos, salida y check.

- **Fábrica (L3, estable entre corridas):** [_shared/criterios-release.md](_shared/criterios-release.md) y el mapa vivo [docs/map/effects/CONTEXT.md](../map/effects/CONTEXT.md).
- **Producto (L4, nuevo en cada corrida):** `stages/*/output/` (`impacto.md`, `verificacion.md`, `check.md`, `release-notes.md`).

El estado vive en disco: una etapa está completa solo cuando su `output/` contiene el artefacto esperado y, si corresponde, `check.md` arranca con `pass`. Un `.gitkeep` vacío no cuenta.
