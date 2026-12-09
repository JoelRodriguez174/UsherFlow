# 01_impacto - mapear alcance y nivel de riesgo

Un solo trabajo: determinar qué archivos, tarjetas del mapa y riesgos toca el cambio antes de correr verificaciones o desplegar.

## Inputs
- Reference (every run): `../../_shared/criterios-release.md`
- Reference (every run): `../../../map/effects/CONTEXT.md`

Do NOT load: toda la carpeta `docs/map/objects/`, el historial de `docs/superpowers/`, ni archivos de `stages/02_verificacion/` o `stages/03_checklist-prod/`.

## Process
1. Si falta alguno de los archivos de referencia o está vacío, frenar e indicar cuál.
2. Ejecutar desde la raíz del repo `git status --short` y `git diff --stat origin/main...HEAD` (o contra el working tree si aún no hay commit).
3. Consultar `docs/map/effects/CONTEXT.md` para identificar qué tarjetas de `docs/map/` quedan afectadas (`Hits`) y si hay consumidores externos en riesgo; abrir solo las 1–3 tarjetas pertinentes.
4. Indicar si el cambio toca `supabase/` (requiere `npm run test:db`), si toca seguridad/auth, y qué tarjetas del mapa hay que actualizar.

## Outputs
- `impacto.md` -> `output/`

## Check
El dueño revisa `output/impacto.md` y confirma que el alcance, los riesgos y los consumidores externos listados son correctos. Editar en el lugar si falta algo; la etapa `02_verificacion` lee lo que quede acá.
