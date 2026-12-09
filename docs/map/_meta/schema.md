# Esquema del System Map

Define los tipos de tarjeta cerrados y el formato que consumen `_tools/index.py`, `_tools/links.py` y `_tools/viz.py`.

## Convenciones

- **Nombres de archivo:** `kebab-case.md` (ej. `puerta-a-seccion.md`, `sede-pastor.md`).
- **Idioma:** español rioplatense (voseo), alineado con el resto del repositorio.
- **Links entre tarjetas:** siempre rutas relativas Markdown (`../reservas/sede.md`), verificadas por `_tools/links.py`.
- **Citas al código:** rutas desde la raíz del repo con número de línea en backticks (`supabase/migrations/20261022000200_salon.sql:17`), más link relativo en `## See`.

## Tipos de nodo cerrados

### 1. `type: object` (`objects/<cluster>/*.md`)

Frontmatter requerido:

```yaml
---
type: object
title: Nombre del objeto
description: Resumen de una línea para _index.md
cluster: salon | reservas | acceso
universe: live | leftover | ghost
status: stub | verified | stale
verified_at: AAAA-MM-DD
verified_commit: <hash-corto>
entity: ruta/al/archivo/dueño
---
```

Secciones obligatorias: `## Why this shape`, `## Shape` (con citas `ruta:linea`), `## Connected to` (`owns`, `owned-by`, `joins`, `looks-like-but-is-not`), `## If you change this` (`Hits`, `Does not hit`), `## Surfaces`, `## See`.

### 2. `type: process` (`processes/*.md`)

Frontmatter requerido:

```yaml
---
type: process
title: Nombre del proceso
description: Movimiento en una línea para _index.md
universe: live | leftover
status: stub | verified | stale
verified_at: AAAA-MM-DD
verified_commit: <hash-corto>
consumes: [../objects/<cluster>/<objeto>.md]
produces: [../objects/<cluster>/<objeto>.md]
---
```

Secciones obligatorias: `## Input → Movement → Output`, `## Why this shape`, `## Steps` (numerados con citas `ruta:linea`), `## If you change this` (`Hits`, `Does not hit`), `## Surfaces`, `## See`.
