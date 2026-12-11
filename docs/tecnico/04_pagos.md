# 04 · Pagos y comisión (Mercado Pago · Culqi)

## Modelo de cobro
- **S/ 0.20 por cada unidad de producto** vendida por la app (2 lattes = S/ 0.40).
- No cuentan: extras/opciones, empaque, propina.
- Pedido cancelado o reembolsado → la comisión se devuelve.
- La comisión de la pasarela la asume Abba.
- Sin pago inicial ni mensualidad.
- **Todo pedido de la app se paga dentro de la app** (Yape o tarjeta). No hay "efectivo en caja".

## Comparación de pasarelas

| | **Mercado Pago** | **Culqi** |
|---|---|---|
| Yape dentro de la app | ✅ Checkout API (celular + OTP) | ✅ En su checkout (celular + código) |
| Tarjetas | ✅ | ✅ |
| Separar nuestra comisión | `application_fee` (modelo marketplace) — **confirmar en Perú y con Yape** | Sin documentación pública de split — **consultar "Culqi Marketplace"** |
| Cómo se conecta Abba | OAuth desde nuestro panel | Afiliación de Abba; llaves cargadas en el panel |
| Dónde recibe Abba | Saldo MP → banco | Cuenta bancaria |
| Comisión de la pasarela | por confirmar | por confirmar |

> ⚠️ Los datos de Culqi y el split de MP en Perú **deben confirmarse** con cada pasarela antes del Sprint 1 (historia ABBA-03).

**Decisión (fin del Sprint 0 / semana 2):**
1. La que permita split con Yape en Perú.
2. Si ambas: menor comisión y mejor depósito para Abba.
3. Si ninguna: la mejor de las dos **+ Plan B**.

## Interfaz común

```ts
// supabase/functions/_shared/pasarelas/pasarela.ts
export interface Pasarela {
  crearCobro(p: {
    pedidoId: string; totalCent: number; comisionCent: number;
    token: string; metodo: 'yape' | 'tarjeta'; email: string; descripcion: string;
  }): Promise<Cobro>;
  consultar(externoId: string): Promise<Cobro>;
  reembolsar(externoId: string, montoCent?: number): Promise<void>;
  validarWebhook(req: Request): Promise<EventoPago | null>;   // null = firma inválida
  soportaSplit: boolean;
}
export type Cobro = { externoId: string; estado: 'aprobado'|'rechazado'|'pendiente'|'reembolsado';
                      montoCent: number; feeCent?: number; crudo: unknown };
```

Adaptadores: `mercadopago.ts`, `culqi.ts`. La función `obtenerPasarela(local)` elige según `locales.pasarela`.

## Flujo completo

```
APP                                SERVIDOR (Edge Functions)               PASARELA
───                                ─────────────────────────               ────────
1. crear-pedido(carrito, clave_idem) ─►
                                   · valida productos activos/no agotados
                                   · recalcula precios y extras desde la BD
                                   · total, productos_cant
                                   · inserta pedido 'pago_pendiente'
                                   ◄─ { pedido_id, total, código }
2. SDK de la pasarela tokeniza
   Yape (celular+código) o tarjeta
3. crear-pago(pedido_id, token) ───►
                                   · carga pedido (debe ser del usuario y estar pendiente)
                                   · comisión = productos_cant × comision_cent
                                   · pasarela.crearCobro(... ) con
                                     idempotencia = pedido_id                 ──► cobra
                                   · guarda en pagos                          ◄── resultado
                                   ◄─ { estado }
4. App muestra "validando…" y escucha el pedido por Realtime
5.                                 webhook-(mp|culqi)                         ◄── evento
                                   · valida firma
                                   · deduplica por id (eventos_webhook)
                                   · consulta el cobro a la pasarela (no confía en el body)
                                   · aprobado → pedido 'pagado', comisión:
                                       split  → 'cobrada'
                                       sin split → 'pendiente' (Plan B)
                                   · notificar → push a barra
6. Realtime: "¡Pedido recibido!"
```

### Casos de error
| Caso | Comportamiento |
|---|---|
| Doble toque en "Pagar" | Misma clave de idempotencia → un solo cobro |
| Pago rechazado | Pedido sigue `pago_pendiente`; el cliente puede reintentar con otro método |
| Webhook no llega | Al responder `crear-pago` ya guardamos el estado; un cron cada 5 min consulta cobros `pendiente` |
| Webhook repetido | `eventos_webhook` lo descarta |
| Pedido no pagado en 15 min | Cron lo cancela |
| Producto se agota mientras paga | Se valida en `crear-pedido`; si ya pagó, barra puede reembolsar o sustituir |
| Reembolso | Admin lo pide en el panel → `pasarela.reembolsar` → pedido `reembolsado`, comisión `devuelta` |

## Mercado Pago — implementación

1. Crear aplicación en Mercado Pago Developers (nuestra cuenta, nuestro RUC), modelo *marketplace*.
2. **Conexión de Abba:** botón "Conectar Mercado Pago" en el panel → OAuth → `mp-conectar` intercambia el código por `access_token` + `refresh_token` de Abba → Vault.
3. **Cliente web:** `MercadoPago.js` para tokenizar tarjeta y Yape (celular + OTP).
4. **Cobro:** `POST /v1/payments` con el token de Abba, `application_fee` = comisión, header `X-Idempotency-Key`.
5. **Webhook:** `webhook-mp` valida la firma `x-signature` y consulta `GET /v1/payments/{id}`.
6. Renovar el token de Abba antes de que venza (cron).

## Culqi — implementación

1. Abba se afilia a Culqi con su RUC y habilita Yape y tarjetas.
2. Si Culqi ofrece marketplace/split: nuestra cuenta como comercio principal y Abba como sub-comercio (según lo que indique Culqi).
3. Llaves de Abba: pública en la app, secreta en Vault (el admin las pega en el panel o las configuramos nosotros).
4. **Cliente web:** Culqi Checkout (JS) para tokenizar tarjeta y Yape.
5. **Cobro:** API de cargos de Culqi con la llave secreta y el token.
6. **Webhook:** `webhook-culqi` registra el evento y consulta el cargo antes de marcar pagado.

## Móvil (Android / iOS)

Los SDK de pago son web. En la app nativa el paso de pago abre una **webview** con una página de pago propia (`pide.<dominio>/pagar/<pedido>`) que usa el mismo SDK JS y devuelve el resultado a la app. Así el flujo es igual en web y móvil.

App Store: los pedidos son bienes físicos consumidos fuera de la app, así que **no** se usa el pago dentro de la app de Apple (guideline 3.1.3(e)).

## Plan B — liquidación mensual

- `crear-pago` cobra el total para Abba; la comisión queda `pendiente`.
- `pg_cron` el día 1 a las 06:00 ejecuta `liquidacion-mensual`:
  suma comisiones pendientes del mes → crea registro de liquidación → reporte PDF/CSV para Abba en el panel → envía correo.
- Cobro a Abba: cargo automático a tarjeta guardada (si la pasarela lo permite) o transferencia. Emitimos nuestro comprobante.

## Conciliación (panel plataforma)

Diario: comparar `pagos` aprobados con el reporte de la pasarela; marcar diferencias. Mensual: total de comisiones `cobrada` vs. lo recibido en nuestra cuenta.

## Seguridad de pagos
- Nunca guardamos números de tarjeta, CVV ni códigos de Yape.
- Llaves secretas solo en Vault / secretos de Functions.
- Webhooks: firma validada + consulta a la API (doble verificación).
- Logs sin datos sensibles.
