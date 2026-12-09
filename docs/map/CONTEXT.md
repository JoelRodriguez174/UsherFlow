# Cómo caminar el mapa de UsherFlow

Este mapa sigue la forma **System Map** de ICM: mantené cada carga bajo ~8.000 tokens abriendo solo `AGENTS.md` → un índice (`objects/CONTEXT.md`, `processes/_index.md` o `effects/CONTEXT.md`) → las 1–3 tarjetas que necesitás. Nunca leas toda la carpeta `objects/` de golpe.

## Universos

| Universo | Qué significa | Qué hacer al editar |
|---|---|---|
| **live** | En uso real hoy en producción/desarrollo. | Implementá y citá contra esto. |
| **leftover** | Sigue presente en el repo por compatibilidad o historia, pero dejó de ser el camino principal. | Tocalo solo si está explícitamente en alcance. |
| **ghost** | Nombrado en algún doc/spec o stub sin cablear. | No implementes contra esto. |

### Restos conocidos fuera del mapa (`leftover`)

- `PLAN.md` (raíz): plan inicial superado por los specs de `docs/superpowers/specs/`.
- `docs/superpowers/specs/` y `docs/superpowers/plans/`: historial de diseño por etapas; ante cualquier diferencia con el código o migraciones posteriores, **gana el código**.

## Reglas del mapa

1. **Fuente de verdad:** el código y las migraciones SQL mandan. Las tarjetas citan `ruta:linea` (relativa a la raíz del repo) y llevan `verified_at` + `verified_commit`.
2. **Primer orden en impacto:** `Hits` lista lo que se rompe directo; `Does not hit` nombra el vecino obvio que **no** se toca para evitar cambios innecesarios.
3. **Índices generados:** nunca edites `_index.md` a mano; regeneralos con `_tools/index.py`.

## Comandos (`_tools/`)

Ejecutalos desde la raíz del repo (`UsherFlow/`):

```powershell
# Regenerar todos los _index.md
python -I docs/map/_tools/index.py objects/salon objects/reservas objects/acceso processes

# Verificar que todos los links relativos resuelven y generar grafo JSONL
python -I docs/map/_tools/links.py --graph docs/map/graph.jsonl

# Generar visualizador interactivo HTML del grafo
python -I docs/map/_tools/viz.py docs/map/graph.jsonl -o docs/map/viz.html
```
