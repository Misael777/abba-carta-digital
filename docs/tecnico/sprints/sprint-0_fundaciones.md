# Sprint 0 · Fundaciones y prueba de pago
**Semana 1** · Capacidad ~20 pts

## Objetivo
Dejar listo todo lo necesario para construir y **comprobar en sandbox que podemos cobrar con Yape y tarjeta separando nuestra comisión** (con MP y/o Culqi).

## Historias

| ID | Historia | Pts | Criterios de aceptación |
|---|---|---|---|
| ABBA-01 | Como equipo, quiero el monorepo con CI para trabajar con calidad desde el día 1 | 3 | Monorepo con pub workspaces; apps `cliente` y `panel` creadas; `core` y `ui`; CI corre análisis y pruebas en cada PR; `main` protegida |
| ABBA-02 | Como equipo, quiero los ambientes creados | 3 | Supabase `abba-dev` y `abba-prod`; Cloudflare (dominio, Pages, R2); Firebase dev y prod; Sentry; secretos cargados; documento de accesos (fuera del repo) |
| ABBA-03 | Como negocio, quiero saber qué pasarela permite separar la comisión | 2 | Respuesta escrita de MP y de Culqi: split en Perú, con Yape, tarifas, tiempos de afiliación |
| ABBA-04 | Como equipo, quiero la interfaz `Pasarela` y los adaptadores base | 3 | `pasarela.ts` + `mercadopago.ts` + `culqi.ts` con `crearCobro`, `consultar`, `validarWebhook`; pruebas unitarias con respuestas simuladas |
| ABBA-05 | **Spike:** cobrar en sandbox con Yape y tarjeta con comisión | 5 | Desde una página web mínima: token Yape y token tarjeta → Function → cobro aprobado en sandbox; comisión visible separada (o confirmado que no es posible); webhook recibido y validado; resultado documentado |
| ABBA-06 | **Spike:** pago dentro de Flutter (web y webview Android/iOS) | 3 | Página `/pagar` abre en Flutter web y en webview Android; devuelve resultado a la app |
| ABBA-07 | Como equipo, quiero el tema visual de Abba en `ui` | 1 | Colores oliva/terracota/crema, Playfair + DM Sans, modo claro/oscuro, componentes base (botón, chip, tarjeta) |

## Tareas no técnicas (en paralelo)
- Firmar contrato con Abba.
- Abba: verificar cuenta Mercado Pago **e** iniciar afiliación a Culqi.
- Abba: enviar carta final con precios y plano de mesas (para el Sprint 1).
- Comprar dominio.
- Crear cuentas de Google Play y Apple Developer (Apple puede tardar días en aprobar).

## Entregable / demo de cierre
- Video o demo en vivo de un pago sandbox con Yape y con tarjeta.
- **Decisión documentada:** pasarela elegida y split o Plan B (`docs/tecnico/04_pagos.md` actualizado).

## Riesgos del sprint
- Si la pasarela demora la respuesta comercial → seguir con el spike técnico; la decisión puede pasar a la semana 2 sin bloquear el Sprint 1.

---

## Estado (actualizado 10-12-2026)

| ID | Estado | Notas |
|---|---|---|
| ABBA-01 | ✅ Hecho (falta proteger `main` en GitHub) | Workspace en la raíz: `apps/cliente`, `apps/panel`, `packages/core`, `packages/ui`. CI en `.github/workflows/ci.yml` |
| ABBA-02 | ⏳ Bloqueado: necesita las cuentas | Crear Supabase (dev/prod), Cloudflare, Firebase, Sentry y el dominio |
| ABBA-03 | ⏳ Pendiente (comercial) | Consultar a Mercado Pago y Culqi |
| ABBA-04 | ✅ Hecho | `supabase/functions/_shared/pasarelas/`, 11 pruebas. Formato de las API **por confirmar** en ABBA-05 |
| ABBA-05 | ⏳ Bloqueado: necesita credenciales de prueba de MP y Culqi | |
| ABBA-06 | ⏳ Bloqueado por ABBA-05 | |
| ABBA-07 | ✅ Hecho | `packages/ui`: tema claro/oscuro, `AbbaWordmark`, `AbbaPrecio`, `AbbaEstado`; prueba de contraste AA |

Además: `abba_core` con precios, validación de opciones, totales y comisión (11 pruebas); app cliente con ruta del QR `/m/:mesa`; `supabase init` con sesiones anónimas activadas.
