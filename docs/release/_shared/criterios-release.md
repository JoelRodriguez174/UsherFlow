# Criterios de release — UsherFlow (Fábrica L3)

Reglas estables que aplican a **toda** corrida del pipeline de release. Las etapas apuntan acá y no las repiten.

## Calidad mínima obligatoria

- `npm run lint` con **0 errores y 0 warnings**.
- `npm test` (Vitest) 100% en verde.
- `npm run map:check` con **0 links rotos** (si se tocó un contrato/objeto/proceso, actualizar su tarjeta en `docs/map/`).
- `npm run build` exitoso (Next.js 16 + TypeScript).
- Si hubo cambios en `supabase/migrations/` o RPCs: `npm run test:db` (`pgTAP`) 100% en verde contra base local.

## Revisión y control de salida

- Cada etapa frena en su `## Check` antes de avanzar (`output/check.md` debe arrancar con `pass`).
- Si el dueño pide una revisión en frío (o en un chat nuevo sobre `stages/03_checklist-prod/`), usar `docs/map/` solo como brújula y verificar siempre contra `git diff` y los archivos fuente reales.
- Nunca usar `--no-verify` ni hacer `git push` a `main` sin aprobación explícita del dueño.

## Seguridad de producción (no negociables)

- Nunca aplicar las migraciones destructivas (`20261022000100_base.sql` en adelante) sobre un proyecto hospedado con datos reales.
- Verificar que `PASTOR_AUTH_SECRET` esté configurado en el entorno de producción (Vercel).
- Nunca activar `log_statement = 'all'` en Postgres (las claves de ujier/supervisor viajan como parámetro de las RPC).
- Confirmar que `.env.local` y archivos temporales no estén en el diff.
