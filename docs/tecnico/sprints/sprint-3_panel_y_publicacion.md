# Sprint 3 · Panel Abba, comisiones, QR y tiendas
**Semanas 6–7** · Capacidad ~40 pts · Piloto al final de la semana 7

## Objetivo
Abba opera todo desde su panel (barra y admin), nosotros vemos las comisiones, las mesas tienen su QR y las apps están en revisión en las tiendas. Piloto con clientes reales.

## Historias

| ID | Historia | Pts | Criterios de aceptación |
|---|---|---|---|
| ABBA-50 | Barra: cola de pedidos en vivo | 5 | Pedidos pagados aparecen en < 2 s con sonido; columnas Nuevos / En preparación / Listos; ordenados por hora (llevar por hora de recojo); detalle con opciones y notas bien visibles |
| ABBA-51 | Barra: cambiar estado y avisar | 3 | Botones en preparación / listo / entregado; "listo" envía push al cliente; reconexión automática si se cae el internet |
| ABBA-52 | Push notifications | 3 | Tokens FCM guardados; push a cliente (listo) y a staff (nuevo pedido) en Android, iOS y web |
| ABBA-53 | Admin: carta | 5 | Crear/editar productos, opciones y precios; subir foto; ordenar; activar/desactivar; marcar agotado del día (se reinicia al día siguiente) |
| ABBA-54 | Admin: local, horario y mesas | 3 | Horario por día, abrir/cerrar manual, mesas activas, **generar PDF de QR por mesa** para imprimir |
| ABBA-55 | Admin: reportes y reembolsos | 3 | Ventas por día, productos más vendidos, reembolsar un pedido (devuelve comisión) |
| ABBA-56 | Admin: conectar pasarela | 2 | "Conectar Mercado Pago" (OAuth) o carga de llaves Culqi; estado de conexión visible |
| ABBA-57 | Plataforma: comisiones | 3 | Comisiones por día/mes, cobradas vs. pendientes, conciliación con pagos; Plan B: liquidación mensual con PDF/CSV |
| ABBA-58 | Cuenta del cliente | 3 | Registro opcional (email, Google, Apple), historial, "Pide de nuevo", eliminar cuenta |
| ABBA-59 | Legal en la app | 1 | Términos, privacidad, enlace al Libro de Reclamaciones de Abba |
| ABBA-60 | Builds de tiendas | 3 | AAB en Play (prueba cerrada/interna) y IPA en TestFlight desde CI; ícono, splash, capturas, fichas |
| ABBA-61 | Staging + pruebas de carga | 2 | Ambiente staging; k6: 50 pedidos en 10 min sin errores |

## Piloto (fin de semana 7)
- Pasarela en **modo real** con la cuenta de Abba.
- Una tarde con clientes frecuentes y QR en 3–4 mesas.
- Medir: pedidos, tiempo de pedido, errores, comentarios de barra.
- Lista de ajustes para el Sprint 4.

## Dependencias de Abba
- Cuenta de pasarela aprobada (antes del piloto).
- Una persona de barra para probar el panel.
- QR impresos colocados.

---

## Estado (actualizado 10-12-2026)

| ID | Estado | Notas |
|---|---|---|
| ABBA-50/51 Barra | ✅ | 3 columnas en vivo, sonido, deshacer, alerta de demora |
| ABBA-52 Push | 🟡 código listo | App Android/iOS registra el celular tras el primer pago (`registrar_dispositivo`) y abre el pedido al tocar el aviso. Falta crear Firebase (ver CONFIGURAR_LLAVES 4b). Web y panel: sin push (estado en vivo + sonido en la barra) |
| ABBA-53 Carta | ✅ | Agotados (barra) y edición con fotos a R2 (admin) |
| ABBA-54 Local, horario, mesas | ✅ | PDF de QR por mesa |
| ABBA-55 Reportes y reembolsos | ✅ | |
| ABBA-56 Conectar pasarela | ✅ | OAuth de MP y llaves de Culqi en Vault |
| ABBA-57 Comisiones | ✅ | Por mes y liquidaciones |
| ABBA-58 Cuenta del cliente | ✅ | Guardar correo, historial, "Pide de nuevo", eliminar cuenta. Google/Apple en código (vincula al invitado sin perder pedidos); falta activar los proveedores en Supabase |
| ABBA-59 Legal | ✅ texto base | Revisar con abogado; falta URL del Libro de Reclamaciones de Abba |
| ABBA-60 Tiendas | 🟡 | Flujo `mobile.yml` listo; faltan cuentas de Google Play y Apple |
| ABBA-61 Staging y carga | 🟡 | Script k6 listo (`tools/carga/`): 150 mirando + 320 pedidos. Falta correrlo contra el Supabase de pruebas |
