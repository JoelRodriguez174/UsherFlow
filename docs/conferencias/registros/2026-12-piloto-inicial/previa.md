# Previa y checklist

## Configuración del evento

- **Plantilla del salón:** pendiente de reemplazar el ejemplo de `src/config/plantilla.ts` por la disposición real.
- **Sesiones cargadas:** pendiente confirmar con el equipo si incluye sesión del jueves.
- **Liberación automática (`liberacion_min`):** default `20 min` (pendiente confirmar con el equipo).
- **Fecha límite para pastores (`fecha_limite`):** pendiente definir.

## Checklist antes de abrir puertas

- [ ] Cargar la plantilla real del salón en `src/config/plantilla.ts` y verificar sectores sin solape (`/supervisor/salon`).
- [ ] Confirmar con el equipo: sesión del jueves, `liberacion_min` y topes por sector.
- [ ] Reemplazar el logo por uno de alta resolución (`public/icon-512.png`).
- [ ] Cargar sedes y emails autorizados de pastores (`/supervisor/sedes`).
- [ ] Probar flujo completo en celular real (Etapa 1 + Etapa 2 + 2FA de pastores).
- [ ] Imprimir / compartir QRs de Puerta y Secciones (`/supervisor/qr`).
