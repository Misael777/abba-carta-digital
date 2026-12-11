# Sprint 2 · Pedidos y pagos
**Semanas 4–5** · Capacidad ~40 pts

## Objetivo
Un cliente puede armar su pedido, **pagar con Yape o tarjeta dentro de la app** y seguirlo en vivo; la comisión queda registrada (y separada, si la pasarela lo permite).

## Historias

| ID | Historia | Pts | Criterios de aceptación |
|---|---|---|---|
| ABBA-30 | Carrito | 3 | Agregar, editar opciones, cambiar cantidad, eliminar con "deshacer"; persiste al recargar; total correcto en céntimos |
| ABBA-31 | Mesa / para llevar | 3 | Selector; en llevar: horarios de recojo disponibles según horario del local y carga actual; empaque S/ 1; notas (≤ 280); sorbete sí/no |
| ABBA-32 | Function `crear-pedido` | 5 | Valida productos activos y no agotados, opciones válidas y obligatorias; recalcula precios; calcula `productos_cant`; código `A-xxx`; idempotente con `clave_idem`; pruebas unitarias |
| ABBA-33 | Function `crear-pago` | 5 | Usa la pasarela del local; comisión = `productos_cant × comision_cent`; idempotencia por pedido; guarda en `pagos`; maneja rechazado/pendiente |
| ABBA-34 | Webhook de la pasarela elegida | 5 | Firma validada; deduplicación en `eventos_webhook`; consulta a la API; pasa pedido a `pagado`; registra comisión (`cobrada` o `pendiente`) |
| ABBA-35 | Pantalla de pago | 5 | Yape (celular + código) y tarjeta vía SDK; boleta/factura (RUC validado 11 dígitos); botón con monto; estados "validando…", error claro y reintento |
| ABBA-36 | Pago en móvil (webview) | 3 | Android e iOS abren `/pagar/<pedido>` y vuelven a la app con el resultado |
| ABBA-37 | Seguimiento del pedido | 3 | Pantalla en vivo: recibido → en preparación → listo/en camino a la mesa; código grande; tiempo estimado |
| ABBA-38 | Crons de pagos | 2 | Cancelar `pago_pendiente` > 15 min; consultar cobros `pendiente` cada 5 min |
| ABBA-39 | Prueba de integración de punta a punta | 3 | Test automático: pedido mesa con Yape sandbox y pedido llevar con tarjeta sandbox → `pagado` + comisión correcta |
| ABBA-40 | Doble cobro imposible | 2 | Prueba: doble toque, reintento de red y webhook repetido → un solo cobro y una sola comisión |

## Entregable / demo de cierre
En dev: escanear el QR de prueba, pedir 2 lattes + 1 cheesecake, pagar con Yape sandbox, ver el seguimiento en vivo y en la base: pedido `pagado`, comisión **S/ 0.60** registrada.

## Riesgos
- Webview + SDK de pago en iOS → probar temprano (inicio del sprint).
- Afiliación real de Abba aún en trámite → no bloquea: todo en sandbox.

---

## Estado (actualizado 10-12-2026)

| ID | Estado | Notas |
|---|---|---|
| ABBA-30 Carrito | ✅ | Sumar, quitar con deshacer, máx. 20, notas 280 |
| ABBA-31 Mesa / llevar | ✅ | Hora de recojo en bloques de 15 min dentro del horario |
| ABBA-32 crear-pedido | ✅ | Hecho como función de base `crear_pedido()` (más seguro y probado): valida, valoriza, idempotente, anti-abuso |
| ABBA-33 crear-pago | ✅ | Edge Function; total y comisión desde la base |
| ABBA-34 Webhooks | ✅ | `webhook-mp`, `webhook-culqi`: firma/clave, deduplicación, consulta a la API |
| ABBA-35 Pantalla de pago | ✅ | Yape (celular + código) y tarjeta; boleta/factura con RUC |
| ABBA-36 Pago en móvil | ✅ código | `pagar.html` en webview. **Probar con credenciales sandbox** |
| ABBA-37 Seguimiento | ✅ | Tiempo real |
| ABBA-38 Crons | ✅ | `pg_cron`: expirar pedidos y liquidación mensual |
| ABBA-39 Integración punta a punta | 🟡 | Probado en base de datos (63 pruebas) y modo demo; falta con sandbox real |
| ABBA-40 Doble cobro | ✅ | Idempotencia en pedido, pago (MP) y webhook; pruebas |
