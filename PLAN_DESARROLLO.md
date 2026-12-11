# Plan de desarrollo — App "Abba en tu mesa"

La documentación técnica completa está en **[docs/tecnico/](docs/tecnico/README.md)**:

- [01 · Arquitectura](docs/tecnico/01_arquitectura.md)
- [02 · Estructura y estándares](docs/tecnico/02_estructura_y_estandares.md)
- [03 · Base de datos](docs/tecnico/03_base_de_datos.md)
- [04 · Pagos y comisión (Mercado Pago · Culqi)](docs/tecnico/04_pagos.md)
- [05 · Infraestructura y DevOps](docs/tecnico/05_infraestructura_y_devops.md)
- [06 · Seguridad, calidad y legal](docs/tecnico/06_seguridad_calidad_y_legal.md)
- [07 · Plataformas y publicación](docs/tecnico/07_plataformas_y_publicacion.md)
- Sprints: [0](docs/tecnico/sprints/sprint-0_fundaciones.md) · [1](docs/tecnico/sprints/sprint-1_backend_y_carta.md) · [2](docs/tecnico/sprints/sprint-2_pedidos_y_pagos.md) · [3](docs/tecnico/sprints/sprint-3_panel_y_publicacion.md) · [4](docs/tecnico/sprints/sprint-4_lanzamiento.md) · [Lanzamiento y soporte](docs/tecnico/sprints/lanzamiento_prd.md)

## Resumen

- **Stack:** Flutter (web, Android, iOS, escritorio) · Supabase (Postgres, RLS, Auth, Realtime, Edge Functions) · Cloudflare (R2, Pages, DNS) · Mercado Pago o Culqi · Firebase.
- **Modelo:** S/ 0.20 por producto vendido por la app, sin pago inicial ni mensualidad. Todo pedido se paga dentro de la app (Yape o tarjeta) y la comisión se separa automáticamente; si ninguna pasarela lo permite, liquidación mensual automática (Plan B).
- **Duración:** 8 semanas de desarrollo en 5 sprints + 5 semanas de soporte.
- **Primer paso crítico:** confirmar con Mercado Pago y Culqi el pago dividido con Yape en Perú y probarlo en sandbox (Sprint 0).
