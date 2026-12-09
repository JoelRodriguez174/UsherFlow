# Índice de impacto (`effects/`)

Catálogo de entrada antes de editar: *"si vas a cambiar X, abrí estas tarjetas"*. Este índice solo enruta; los detalles y citas exactas viven en cada tarjeta.

## Si vas a cambiar…

| Cambio previsto | Abrí estas tarjetas | No toques de entrada |
|---|---|---|
| Regla de cupo, fragmentación o sugerencia de fila | [Fila](../objects/salon/fila.md), [Tramo](../objects/salon/tramo.md), [Puerta a Sección](../processes/puerta-a-seccion.md) | `public.reserva`, `/api/sede/*` |
| Flujo de mandar/sentar/cancelar un grupo o Realtime | [Pendiente](../objects/salon/pendiente.md), [Estado del salón](../objects/salon/estado-salon.md), [Puerta a Sección](../processes/puerta-a-seccion.md) | Escrituras del Supervisor (`useRpcSupervisor`) y `/api/sede/*` *(ojo: Supervisor sí lee `SalonProvider`)* |
| Plantilla del salón o rangos de sectores | [Sector](../objects/salon/sector.md), [Fila](../objects/salon/fila.md), [Preferencia](../objects/reservas/preferencia.md), [Preparación del Supervisor](../processes/preparacion-supervisor.md) | `sugerirUbicacion` (`src/domain/sugerencia.ts`) |
| Sesiones ("Eventos" en UI), `fin_at` o `liberacion_min` | [Sesión](../objects/reservas/sesion.md), [Evento](../objects/salon/evento.md), [Apartado y liberación](../processes/liberacion-reservas.md) | `public.fila`, `public.tramo` |
| Reservas por sede o importación Excel/CSV | [Reserva](../objects/reservas/reserva.md), [Sede](../objects/reservas/sede.md), [Apartado y liberación](../processes/liberacion-reservas.md) | Tramos `tipo = 'reservado'` (son fijos) |
| Login de pastores, OTP 2FA o emails autorizados | [Cuenta de pastor (2FA)](../objects/acceso/sede-pastor.md), [Autenticación de pastor](../processes/auth-pastor-sede.md) | [Acceso (claves de evento)](../objects/acceso/acceso.md), `/puerta`, `/seccion/*` |
| Claves de ujieres/supervisor o pantalla QR | [Acceso (claves de evento)](../objects/acceso/acceso.md), [Preparación del Supervisor](../processes/preparacion-supervisor.md) | [Cuenta de pastor (2FA)](../objects/acceso/sede-pastor.md) |
| Limpiar código legacy de `/sede` (`clave_legacy` / `preferencia`) | [Acceso Sede (legacy)](../objects/acceso/acceso-sede.md), [Preferencia](../objects/reservas/preferencia.md) | Flujo 2FA (`sede_pastor`) ni operación Puerta/Sección |
| Pasos, bloqueos o avisos del Supervisor | [Preparación del Supervisor](../processes/preparacion-supervisor.md), [Evento](../objects/salon/evento.md), [Estado del salón](../objects/salon/estado-salon.md) | Mutaciones en vivo (`mandar`/`sentar`/`pendiente`) y `/api/sede/*` |

## Consumidores externos al árbol (caminata inversa)

Elementos fuera de `src/` que apuntan hacia adentro y pueden romperse en silencio:

- **Variables de entorno (`.env.local` / Vercel):** `PASTOR_AUTH_SECRET` (o fallback `SUPABASE_SERVICE_ROLE_KEY`) firma la cookie `icc_pwd_ok` en `src/lib/pastorAuth.ts:78`; rotarla invalida pases de login en curso (TTL 10 min).
- **Plantillas de correo de Supabase Auth (`supabase/templates/`):** envían los códigos OTP de 6 dígitos que consume `/api/sede/auth/verificar-codigo`.
- **Enlaces / QRs ya compartidos o impresos:** apuntan a `/entrar?k=<clave>&rol=<rol>` y dependen de `public.acceso` (`clave_ujier` / `clave_supervisor`); rotar claves en `/supervisor/qr` invalida QRs previos.
- **Migraciones SQL (`supabase/migrations/`):** son destructivas desde la `001` y asumen `pg_safeupdate` en API (nunca escribir `UPDATE`/`DELETE` sin `WHERE` en triggers ni funciones).
- **Proyecto Vercel (`.vercel/`):** vinculado al repo; respetar `npm run lint`, `npm test` y `npm run build` antes de desplegar.
