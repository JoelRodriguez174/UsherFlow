# 03_checklist-prod - checklist de seguridad y aprobación

Un solo trabajo: consolidar el resultado de las verificaciones, el checklist de seguridad de producción y (si el dueño la pidió) la auditoría en frío para pedir la aprobación explícita antes de pushear o desplegar.

## Inputs
- Working (this run): `../01_impacto/output/impacto.md`
- Working (this run): `../02_verificacion/output/verificacion.md`
- Working (this run): `../02_verificacion/output/check.md`
- Reference (every run): `../../_shared/criterios-release.md`

Do NOT load: archivos de etapas anteriores que no estén listados arriba ni todo `docs/map/`.

## Process
1. Verificar que `../02_verificacion/output/check.md` existe y su primera línea es exactamente `pass`. Si falta o dice `fail:`, frenar de inmediato y reportar el motivo.
2. Completar el checklist de seguridad de `criterios-release.md` (migraciones, `PASTOR_AUTH_SECRET`, `log_statement`, ausencia de `.env.local`) contrastando contra `git diff` y los archivos fuente reales.
3. Si el dueño pide una revisión adicional con subagente(s) en frío, ejecutarla y registrar los hallazgos (`Crítico / Importante / Menor`).
4. Redactar `output/release-notes.md` con resumen del cambio, evidencia de verificación, estado del checklist y próximos pasos de despliegue.

## Outputs
- `release-notes.md` -> `output/`

## Check
El dueño lee `output/release-notes.md`, decide si falta algún ajuste o revisión extra y da su aprobación explícita antes de ejecutar `git push` a `main` o desplegar.
