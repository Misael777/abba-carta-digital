# Checklist de salida a producción (PRD) y soporte

## Antes del día de lanzamiento

### Producto
- [ ] Carta final revisada por Abba (precios, fotos, opciones, agotados).
- [ ] Horario y mesas configurados; QR impresos y probados mesa por mesa.
- [ ] Textos legales publicados: términos, privacidad, Libro de Reclamaciones.

### Pagos
- [ ] Pasarela en modo real con la cuenta de Abba.
- [ ] Pago real de S/ 1–5 con **Yape** y con **tarjeta** → aprobado, depositado a Abba.
- [ ] Comisión correcta (split recibido en nuestra cuenta o registrada como pendiente en Plan B).
- [ ] Reembolso real probado.
- [ ] Webhooks de producción apuntando a `abba-prod`.

### Técnico
- [ ] Migraciones aplicadas en prod desde CI (sin cambios manuales).
- [ ] Secretos de prod cargados; llaves de prueba **no** presentes en prod.
- [ ] RLS: pruebas pgTAP verdes contra prod (solo lectura).
- [ ] Sentry, Crashlytics y monitor de disponibilidad con alertas a nuestro correo/celular.
- [ ] Backup verificado y restauración probada.
- [ ] Dominio con HTTPS, headers de seguridad, reglas de rate limit.
- [ ] Versión mínima de app configurada.

### Tiendas
- [ ] Android en producción (o prueba cerrada cumplida).
- [ ] iOS aprobado por Apple.
- [ ] Fichas con capturas reales, URL de privacidad y soporte.

### Personas
- [ ] Barra y caja capacitados; guía impresa en la barra.
- [ ] Panel abierto en el equipo de barra con sonido activo.
- [ ] Contacto de soporte (WhatsApp/teléfono) definido según el SLA.

## Día de lanzamiento
1. Desplegar tag `v1.0.0` (web + functions + migraciones).
2. Verificar `pide.<dominio>` y `panel.<dominio>`.
3. Primer pedido real de prueba de punta a punta.
4. Activar QR en todas las mesas.
5. Estar presente o en línea durante la primera tarde completa.

## Soporte (semanas 9–13, hypercare)

| Semana | Foco |
|---|---|
| 9 | Monitoreo diario, correcciones rápidas, revisar métricas |
| 10 | Ajustes de usabilidad según uso real |
| 11 | Primer cierre de mes: conciliación de comisiones (y liquidación si es Plan B) |
| 12 | Mejoras pequeñas acordadas con Abba |
| 13 | Informe final: pedidos, ventas por app, tiempos, comisiones; plan de siguientes versiones |

## Métricas a seguir
- Pedidos por la app por día y % del total de ventas de Abba.
- Ticket promedio por la app.
- Tiempo desde abrir la carta hasta pagar.
- Tasa de pagos rechazados por método.
- Tiempo de preparación (pagado → listo).
- Comisión mensual.
- Sesiones sin caídas (móvil) y errores en Sentry.

## Siguientes versiones (backlog post-lanzamiento)
- Programa de fidelidad (sellos / puntos).
- Integración con el facturador electrónico de Abba (boleta/factura automática).
- Impresión automática de comandas en la barra.
- Propinas.
- Multi-local (otras cafeterías) usando la misma plataforma.
- Puente con sistema de caja / POS si Abba lo usa.
