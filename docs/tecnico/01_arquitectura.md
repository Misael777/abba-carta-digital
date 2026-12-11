# 01 · Arquitectura

## Visión general

```
          CLIENTES                         ABBA                        NOSOTROS
 ┌──────────────────────────┐   ┌─────────────────────────┐   ┌─────────────────────┐
 │ App cliente (Flutter)    │   │ Panel Abba (Flutter)     │   │ Panel plataforma    │
 │ · Web/PWA ← QR de mesa   │   │ · Barra: pedidos en vivo │   │ · Comisiones        │
 │ · Android · iOS          │   │ · Admin: carta, mesas    │   │ · Conciliación      │
 └────────────┬─────────────┘   │ · Web · Windows · macOS  │   └──────────┬──────────┘
              │                 └────────────┬────────────┘              │
              └──────────────────┬───────────┴───────────────────────────┘
                                 ▼
        ┌──────────────────────────────────────────────────────────┐
        │ SUPABASE                                                  │
        │ Postgres + RLS · Auth · Realtime · Edge Functions · Cron  │
        │ Vault (secretos)                                          │
        └──────┬──────────────────────┬────────────────────┬────────┘
               ▼                      ▼                    ▼
        Pasarela de pago        Cloudflare             Firebase
        · Mercado Pago          · R2 (fotos)           · Cloud Messaging (push)
        · Culqi                 · Pages (webs)         · Crashlytics (móvil)
                                · DNS / WAF
                                                       Sentry (errores web + functions)
```

## Componentes

| Componente | Tecnología | Responsabilidad |
|---|---|---|
| **App cliente** | Flutter 3 · web, Android, iOS | Carta, carrito, pedido en mesa o para llevar, pago, seguimiento |
| **Panel Abba** | Flutter · web, Windows, macOS | Rol `barra`: cola de pedidos en vivo. Rol `admin`: carta, precios, fotos, agotados, mesas, horarios, reportes, conexión con pasarela |
| **Panel plataforma** | Mismo proyecto que el panel, rol `plataforma` | Comisiones, pagos, conciliación, locales |
| **Base de datos** | Supabase Postgres 15+ | Fuente única de verdad |
| **Auth** | Supabase Auth | Clientes: sesión anónima → email/Google/Apple opcional. Staff: email + contraseña |
| **Tiempo real** | Supabase Realtime (Postgres Changes) | Pedidos nuevos en barra; estado del pedido en el cliente |
| **Lógica de servidor** | Edge Functions (Deno + TypeScript) | Pedidos, pagos, webhooks, firma de subidas, notificaciones |
| **Tareas programadas** | `pg_cron` | Expirar pedidos sin pagar, liquidación mensual, limpieza |
| **Secretos** | Supabase Vault + secretos de Functions | Llaves de pasarela, R2, Firebase |
| **Imágenes** | Cloudflare R2 + dominio `img.` | Fotos de productos, cacheadas en el borde |
| **Hosting web** | Cloudflare Pages | `pide.` (cliente) y `panel.` (Abba/plataforma) |
| **Pagos** | Mercado Pago o Culqi (adaptadores) | Yape y tarjeta con comisión separada → ver [04_pagos.md](04_pagos.md) |
| **Push** | Firebase Cloud Messaging | "Tu pedido está listo", aviso de pedido nuevo |
| **Observabilidad** | Sentry + Crashlytics + logs de Supabase | Errores y caídas en producción |

## Principios de diseño

1. **El servidor manda.** Precios, totales y comisión se calculan siempre en el servidor desde la base de datos. La app solo muestra.
2. **Los datos de pago nunca pasan por nosotros.** Se tokenizan en el dispositivo con el SDK de la pasarela (PCI-DSS SAQ A).
3. **Idempotencia.** Crear pedido y cobrar usan claves idempotentes: un doble toque o un reintento nunca cobra dos veces.
4. **Seguridad en la base.** Toda tabla tiene RLS; la app usa solo la llave `anon`. La llave `service_role` vive solo en Edge Functions.
5. **Pasarela intercambiable.** Interfaz `Pasarela` con adaptadores; cambiar de MP a Culqi es configuración.
6. **Multi-local desde el día 1.** Todo cuelga de `local_id`, para vender el producto a otras cafeterías sin reescribir.
7. **Web primero para el cliente.** El QR abre la web sin instalar nada; las apps de tienda son para clientes frecuentes.

## Flujos principales

### Pedido en mesa
```
QR mesa 4 → pide.<dominio>/m/4 → sesión anónima → carta → carrito
→ crear-pedido (servidor valida y calcula) → pago (Yape/tarjeta)
→ webhook confirma → pedido "pagado" → barra lo ve en vivo
→ barra: en preparación → listo → push al cliente → entregado en mesa
```

### Para llevar
Igual, pero el cliente elige hora de recojo y paga empaque (S/ 1). La barra ve la hora prometida y ordena la cola por ella.

### Cambio en la carta
```
Admin edita producto / marca agotado → Postgres → Realtime → la carta de todos los clientes se actualiza al instante
```

## Decisiones (ADR resumidas)

| # | Decisión | Alternativas | Motivo |
|---|---|---|---|
| ADR-1 | Flutter para todo el frontend | React Native, web + nativas | Un código para web, móvil y escritorio; rendimiento; ya propuesto al cliente |
| ADR-2 | Supabase como backend | Firebase, backend propio | Postgres relacional (pedidos, reportes), RLS, Realtime, Functions; costo bajo |
| ADR-3 | Cloudflare R2 para imágenes | Supabase Storage | Sin costo de salida de datos, CDN global |
| ADR-4 | Cliente web primero | Solo app de tiendas | Nadie instala una app para pedir un café en la mesa |
| ADR-5 | Pasarela detrás de interfaz | Atarse a una | Split con Yape en Perú sin confirmar; poder cambiar sin reescribir |
| ADR-6 | Riverpod + go_router | Bloc, Provider | Menos código repetido, buen soporte de pruebas y links profundos |
