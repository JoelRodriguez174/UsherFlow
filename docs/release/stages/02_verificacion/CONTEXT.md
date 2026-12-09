# 02_verificacion - correr checks automáticos del repo

Un solo trabajo: ejecutar las verificaciones automáticas que correspondan al impacto de la etapa 1 y emitir un veredicto `pass` o `fail:` en disco.

## Inputs
- Working (this run): `../01_impacto/output/impacto.md`
- Reference (every run): `../../_shared/criterios-release.md`

Do NOT load: `docs/superpowers/`, `docs/conferencias/`, ni el resto del código fuente salvo que un comando falle y haga falta reportar la línea exacta del error.

## Process
1. Si `../01_impacto/output/impacto.md` no existe o está vacío, frenar y pedir que se complete `01_impacto`.
2. Ejecutar desde la raíz del repo: `npm run lint`, `npm test`, `npm run map:check` y `npm run build`.
3. Si `impacto.md` marca cambios en `supabase/` (migraciones, RPCs o RLS), ejecutar además `npm run test:db`.
4. Escribir los comandos ejecutados, códigos de salida y métricas (errores, tests pasados, links rotos) en `output/verificacion.md`.
5. Escribir `output/check.md` con primera línea exacta `pass` (si todo dio exit code 0 y 0 warnings) o `fail: <motivo concreto>` (si falló cualquier comando).

## Outputs
- `verificacion.md` -> `output/`
- `check.md` -> `output/`

## Check
Script / veredicto objetivo en `output/check.md`: primera línea `pass` o `fail: <motivo>`. Si empieza con `fail:`, el pipeline **frena acá** y no se pasa a `03_checklist-prod` hasta corregir y re-correr esta etapa.
