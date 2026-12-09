# Conferencias de UsherFlow (Record Library)

Biblioteca de registros operativos de cada conferencia o ensayo donde se usa UsherFlow. Cada carpeta en [registros/_index.md](registros/_index.md) acumula configuración previa, incidentes en vivo y lecciones aprendidas para la conferencia siguiente.

## Ciclo de vida (`status:`)

`preparando` → `en-curso` → `cerrada` (o `cancelada`)

El estado vive en una sola línea (`status:`) en el frontmatter del `CONTEXT.md` de cada registro. Nunca edites `registros/_index.md` a mano.

## Forma de cada registro (`_templates/conferencia/`)

| Archivo | Qué guarda | Cuándo se escribe |
|---|---|---|
| `CONTEXT.md` | Metadatos (`fecha`, `sedes_esperadas`, `liberacion_min`, `status`) y resumen ejecutivo | Al crear y al cambiar de estado |
| `previa.md` | Checklist previo, plantilla usada, sesiones configuradas y pruebas en celular | Durante `preparando` |
| `incidentes.md` | Sucesos reales en hora pico (Wi-Fi, cupos, dudas de ujieres, bugs) | Durante `en-curso` |
| `cierre.md` | Qué funcionó, qué falló y cambios concretos a aplicar antes de la próxima | Al pasar a `cerrada` |

## Cómo crear una conferencia nueva (estampar desde plantilla)

1. Copiá `_templates/conferencia/` a `registros/AAAA-MM-<slug>/` (nunca arranques desde una hoja en blanco).
2. Completá `CONTEXT.md` y `previa.md`; antes de empezar, leé `cierre.md` de la conferencia `cerrada` más reciente en [registros/_index.md](registros/_index.md).
3. Regenerá el índice y validá los links desde la raíz del repo:

```powershell
python -I docs/map/_tools/index.py docs/conferencias/registros
python -I docs/map/_tools/links.py docs/conferencias
```
