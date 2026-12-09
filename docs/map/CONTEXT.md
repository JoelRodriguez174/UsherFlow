# Cómo caminar el mapa de UsherFlow

Este mapa sigue la forma **System Map** de ICM: mantené cada carga bajo ~8.000 tokens abriendo solo `AGENTS.md` → un índice (`objects/CONTEXT.md`, `processes/_index.md` o `effects/CONTEXT.md`) → las 1–3 tarjetas que necesitás. Nunca leas toda la carpeta `objects/` de golpe.

## Universos

| Universo | Qué significa | Qué hacer al editar |
|---|---|---|
| **live** | En uso real hoy en producción/desarrollo. | Implementá y citá contra esto. |
| **leftover** | Sigue presente en el repo por compatibilidad o historia, pero dejó de ser el camino principal. | Tocalo solo si está explícitamente en alcance. |
| **ghost** | Nombrado en algún doc/spec o stub sin cablear. | No implementes contra esto. |

### Restos conocidos fuera del mapa (`leftover`)

- `docs/_archive/PLAN.md`: plan inicial superado, archivado desde la raíz.
- [docs/superpowers/CONTEXT.md](../superpowers/CONTEXT.md): catálogo del historial de diseño (`specs/`) y planes ejecutados (`plans/`); ante cualquier diferencia con el código o migraciones posteriores, **gana el código**.

## Reglas del mapa

1. **Fuente de verdad:** el código y las migraciones SQL mandan. Las tarjetas citan `ruta:linea` (relativa a la raíz del repo) y llevan `verified_at` + `verified_commit`.
2. **Brújula, nunca reemplazo del código:** consultalo antes de cambios no triviales y actualizá tarjetas solo si cambió un contrato, tabla o flujo. En revisiones, el mapa sirve como guía rápida: verificar siempre contra `git diff` y los archivos fuente reales.
3. **Primer orden en impacto:** `Hits` lista lo que se rompe directo; `Does not hit` nombra el vecino obvio que **no** se toca para evitar cambios innecesarios.
4. **Índices generados:** nunca edites `_index.md` a mano; regeneralos con `_tools/index.py`.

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
