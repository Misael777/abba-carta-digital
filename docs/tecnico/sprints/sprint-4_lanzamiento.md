# Sprint 4 · Endurecimiento y lanzamiento
**Semana 8** · Capacidad ~20 pts

## Objetivo
Corregir lo del piloto, cerrar seguridad y legal, capacitar al equipo de Abba y **salir a producción**.

## Historias

| ID | Historia | Pts | Criterios de aceptación |
|---|---|---|---|
| ABBA-70 | Ajustes del piloto | 5 | Todos los errores críticos/altos del piloto resueltos |
| ABBA-71 | Revisión de seguridad | 3 | Checklist [06](../06_seguridad_calidad_y_legal.md) completo; `gitleaks` limpio; RLS revisada; headers web |
| ABBA-72 | Rendimiento | 2 | Carta < 2.5 s en 4G; imágenes optimizadas; Lighthouse ≥ 90 en rendimiento y accesibilidad (web cliente) |
| ABBA-73 | Observabilidad | 2 | Sentry, Crashlytics y monitor de disponibilidad con alertas activas |
| ABBA-74 | Respaldo y restauración | 2 | Backup semanal a R2 funcionando; restauración probada en staging |
| ABBA-75 | Capacitación | 2 | Sesión con barra y caja; guía de 1 página (cómo atender pedidos, reembolsar, marcar agotados) |
| ABBA-76 | Publicación | 3 | Web prod en `pide.<dominio>`; Android en producción; iOS aprobado y publicado (o en cola de revisión con fecha) |
| ABBA-77 | Runbook y accesos | 1 | Runbook de [05](../05_infraestructura_y_devops.md) validado; accesos de Abba entregados |

Ver la checklist completa en [lanzamiento_prd.md](lanzamiento_prd.md).

## Entregable
**v1.0.0 en producción.** QR en todas las mesas.

---

## Estado (actualizado 10-12-2026)

| ID | Estado | Notas |
|---|---|---|
| ABBA-70 Ajustes del piloto | ⏳ | Después del piloto |
| ABBA-71 Seguridad | 🟡 | RLS con pruebas, gitleaks en CI, cabeceras web (CSP en modo reporte hasta el piloto) |
| ABBA-72 Rendimiento | 🟡 | Fuentes empaquetadas y recortadas (850 → 448 KB); pantalla de carga con la marca mientras baja la app; `lang="es"`; `pagar.js` diferido. Falta medir con Lighthouse sobre la URL de dev (Chrome → DevTools → Lighthouse → Móvil) |
| ABBA-73 Observabilidad | 🟡 | Sentry integrado en app y panel (se activa con `SENTRY_DSN`). Falta crear la cuenta y un monitor de disponibilidad (p. ej. UptimeRobot) |
| ABBA-74 Respaldo | ✅ flujo | `backup.yml` semanal cifrado a R2; probar restauración |
| ABBA-75 Capacitación | ✅ | [docs/operacion/GUIA_BARRA.md](../../operacion/GUIA_BARRA.md) |
| ABBA-76 Publicación | 🟡 | `deploy.yml` (dev en cada push, prod con tag) listo; faltan secretos |
| ABBA-77 Runbook y accesos | ✅ | Runbook en [05](../05_infraestructura_y_devops.md); configuración en [CONFIGURAR_LLAVES](../CONFIGURAR_LLAVES.md) |
