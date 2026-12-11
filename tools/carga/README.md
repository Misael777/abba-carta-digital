# Prueba de carga (k6)

Simula una hora punta: hasta **150 personas mirando la carta** a la vez y
**40 clientes creando pedidos** (320 pedidos en ~5 minutos, sin pagar).

> ⚠️ Córrela **solo contra el ambiente de pruebas**, nunca contra producción:
> crea usuarios invitados y pedidos de verdad en la base.

## Pasos

1. Instala k6: <https://grafana.com/docs/k6/latest/set-up/install-k6/>
   (en Windows: `winget install k6`).
2. En Supabase (proyecto de pruebas) → Authentication → Rate limits, sube
   temporalmente *anonymous sign-ins* a 100 o más por hora.
3. Corre:

   ```sh
   k6 run -e SUPABASE_URL=https://TU-PROYECTO.supabase.co \
          -e SUPABASE_KEY=sb_publishable_... \
          -e LOCAL_ID=00000000-0000-0000-0000-00000000abba \
          tools/carga/k6_pedidos.js
   ```

4. Vuelve a dejar el límite de invitados como estaba.

## Qué mirar

| Métrica | Meta |
|---|---|
| Carta: p95 de respuesta | < 800 ms |
| Crear pedido: p95 | < 1.5 s |
| Errores HTTP | < 1 % |

Si k6 termina con `✓` en todos los umbrales, la base aguanta la hora punta.
Los pedidos de la prueba no aparecen en la Barra (no se pagan) y se expiran
solos a los 15 minutos. Para probar la Barra bajo carga, haz a la vez algunos
pedidos reales con pago de prueba (sandbox) desde el celular.
