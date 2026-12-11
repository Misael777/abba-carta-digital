# Carta Digital Abba · Café con propósito

Carta digital y app de pedidos para Abba Cafetería (Av. Simón Bolívar 1284, Pueblo Libre, Lima).
El cliente pide desde la mesa escaneando un QR, o para llevar, paga desde el celular y el pedido llega a la barra.

## Contenido

| Archivo | Qué es |
| --- | --- |
| `demo/index.html` | Demo navegable (mobile-first 390×844): Inicio, Categoría, Detalle, Carrito, Pago y Confirmación. Modo claro y oscuro. |
| `demo/img/` | Fotos de Abba (de su web) y fotos de referencia de Unsplash. |
| `Cronograma_Gantt_ABBA.xlsx` | Cronograma Gantt en semanas relativas (sin fechas): 8 semanas hasta el lanzamiento + 5 de soporte. |

## Cómo ver el demo

Abre `demo/index.html` en el navegador. Enlaces directos: `#s=home`, `#s=category`, `#s=detail&p=z1`, `#s=cart`, `#s=checkout`, `#s=success`; agrega `&theme=dark` para el modo oscuro.

## App real (en desarrollo)

Plan técnico y sprints: [docs/tecnico/](docs/tecnico/README.md).

| Carpeta | Qué es |
| --- | --- |
| `apps/cliente` | App de clientes en Flutter (web, Android, iOS) |
| `apps/panel` | Panel de barra, admin y plataforma en Flutter (web, Windows, macOS) |
| `packages/core` | Reglas de negocio compartidas: precios, opciones, totales, comisión |
| `packages/ui` | Tema visual de Abba y componentes |
| `supabase/` | Configuración, migraciones y Edge Functions (pagos con Mercado Pago / Culqi) |

### Comandos

```bash
flutter pub get                                   # instala todo el workspace
flutter analyze                                   # análisis estático
(cd packages/core && dart test)                   # pruebas de reglas de negocio
(cd apps/cliente && flutter run -d chrome)        # app cliente en el navegador
(cd supabase/functions && deno task test)         # pruebas de pagos
```

Requisitos: Flutter 3.41+, Deno 2, Supabase CLI y Docker (para Supabase local).
