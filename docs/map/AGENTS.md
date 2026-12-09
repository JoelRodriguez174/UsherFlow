# UsherFlow — Mapa del sistema (ICM)

Grafo navegable de UsherFlow para editar el código sin cargar todo el repo: sustantivos (`objects/`), verbos (`processes/`) e índice de impacto (`effects/`). El código en `src/` y `supabase/` sigue siendo la fuente de verdad; este mapa lo cita.

## Dónde vive cada cosa

| Carpeta / archivo | Qué guarda |
|---|---|
| [CONTEXT.md](CONTEXT.md) | Cómo caminar el mapa, universos (`live` / `leftover` / `ghost`) y comandos `_tools/` |
| [objects/CONTEXT.md](objects/CONTEXT.md) | Tarjetas de objetos agrupadas por cluster (`salon`, `reservas`, `acceso`) |
| [processes/_index.md](processes/_index.md) | Flujos reales que corren hoy (puerta→sección, auth 2FA, supervisor, liberación) |
| [effects/CONTEXT.md](effects/CONTEXT.md) | Índice de impacto: *"si cambiás X, abrí estas tarjetas"* (Hits / Does not hit) |
| [_meta/schema.md](_meta/schema.md) | Tipos cerrados, frontmatter y convención de citas (`archivo:linea`) |
| [_templates/](_templates/) | Plantillas `object.md` y `process.md` para copiar al crear nuevas tarjetas |
| `_tools/` | Scripts estándar Python: `index.py`, `links.py`, `viz.py` |

## Enrutar según la tarea

| Si necesitás… | Andá a |
|---|---|
| Saber qué se rompe al cambiar algo | [effects/CONTEXT.md](effects/CONTEXT.md) |
| Entender una entidad de salón, reservas o acceso | [objects/CONTEXT.md](objects/CONTEXT.md) |
| Seguir un flujo punta a punta (UI → API/RPC → SQL) | [processes/_index.md](processes/_index.md) |
| Ver el grafo interactivo de dependencias | Generá `docs/map/viz.html` bajo demanda con `_tools/links.py --graph` + `_tools/viz.py` (ignorado en git) |
| Validar links o regenerar índices | `python -I docs/map/_tools/links.py` (ver [CONTEXT.md](CONTEXT.md)) |

## Colisiones de nombres (producto vs. código)

| En la UI / charla | En el código / SQL | Ojo |
|---|---|---|
| **Eventos** (paso 2 del Supervisor) | `public.sesion` (`/supervisor/sesiones`) | Cada culto/turno (ej. Jueves 19:00). NO es `public.evento`. |
| **Evento / Conferencia** | `public.evento` | El congreso entero; agrupa sesiones, filas, sectores y claves. |
| **Sección** vs. **Sector** | `seccion` (`izquierda`/`centro`/`derecha`) vs. `public.sector` | Una *sección* es un tercio físico; un *sector* es un rango de filas (`fila_desde..fila_hasta`) dentro de una sección. |
| **Clave de sede** vs. **Cuenta de pastor** | `public.acceso_sede` (`leftover`) vs. `public.sede_pastor` + `private.pastor_sesion_2fa` (`live`) | El acceso principal de `/sede` hoy es Supabase Auth + OTP 2FA vía `/api/sede/*`; la clave por enlace queda solo como fallback `clave_legacy`. |
| **Preferencias de sede** vs. **Ajustes locales** | `public.preferencia` (`leftover`, SQL) vs. `src/lib/ajustes.ts` (`live`, `localStorage`) | `ajustes.ts` guarda sonido y modo pico del celular; no toca la base. |
| **Lugar reservado** (en fila) vs. **Reserva** (de sede) | `tramo.tipo = 'reservado'` vs. `public.reserva` | Un tramo reservado es físico/fijo (ej. Pastores); `public.reserva` aparta cupo de tramos *públicos* para una sede hasta `libera_at`. |
