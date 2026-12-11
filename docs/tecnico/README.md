# Documentación técnica — App "Abba en tu mesa"

App de carta digital y pedidos para Abba Cafetería.
**Stack:** Flutter · Supabase · Cloudflare (R2, Pages) · Mercado Pago / Culqi · Firebase.
**Plataformas:** web, Android, iOS (cliente) · web, Windows, macOS (panel).
**Modelo:** S/ 0.20 por producto vendido por la app, separado automáticamente en cada pago.

## Documentos

| # | Documento | Contenido |
|---|---|---|
| 01 | [Arquitectura](01_arquitectura.md) | Componentes, flujos, principios, decisiones |
| 02 | [Estructura y estándares](02_estructura_y_estandares.md) | Monorepo, paquetes, convenciones, Git, Definition of Done |
| 03 | [Base de datos](03_base_de_datos.md) | Esquema SQL, estados, RLS, Realtime, respaldos |
| 04 | [Pagos y comisión](04_pagos.md) | Mercado Pago vs. Culqi, flujo, webhooks, errores, Plan B |
| 05 | [Infraestructura y DevOps](05_infraestructura_y_devops.md) | Ambientes, Cloudflare, Supabase, CI/CD, monitoreo, costos, runbook |
| 06 | [Seguridad, calidad y legal](06_seguridad_calidad_y_legal.md) | Seguridad, pruebas, accesibilidad, requisitos legales en Perú, SLA |
| 07 | [Plataformas y publicación](07_plataformas_y_publicacion.md) | Android, iOS, web, escritorio, tiendas, versiones |
| — | [Configurar llaves](CONFIGURAR_LLAVES.md) | Dónde poner las llaves de Supabase y pasarelas, subir la base de datos sin Docker |

## Sprints (8 semanas + 5 de soporte)

| Sprint | Semanas | Objetivo | Pts |
|---|---|---|---|
| [Sprint 0](sprints/sprint-0_fundaciones.md) | 1 | Monorepo, ambientes, **prueba de pago con comisión** | 20 |
| [Sprint 1](sprints/sprint-1_backend_y_carta.md) | 2–3 | Base de datos, RLS, carta real, app cliente navegable | 40 |
| [Sprint 2](sprints/sprint-2_pedidos_y_pagos.md) | 4–5 | Carrito, pedido, pago Yape/tarjeta, seguimiento en vivo | 39 |
| [Sprint 3](sprints/sprint-3_panel_y_publicacion.md) | 6–7 | Panel barra/admin, comisiones, QR, tiendas, **piloto** | 36 |
| [Sprint 4](sprints/sprint-4_lanzamiento.md) | 8 | Ajustes, seguridad, capacitación, **lanzamiento** | 20 |
| [Lanzamiento y soporte](sprints/lanzamiento_prd.md) | 8–13 | Checklist PRD, hypercare, métricas, backlog | — |

## Hitos
- **Fin semana 1–2:** pasarela elegida (split o Plan B).
- **Fin semana 3:** carta real navegable en el celular.
- **Fin semana 5:** pedido pagado de punta a punta (sandbox).
- **Fin semana 7:** piloto con clientes reales.
- **Semana 8:** v1.0.0 en producción.
- **Semana 13:** fin del soporte inicial e informe.
