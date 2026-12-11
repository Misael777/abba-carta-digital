# Sprint 1 · Backend y carta
**Semanas 2–3** · Capacidad ~40 pts

## Objetivo
Base de datos completa y segura, carta real de Abba cargada con fotos, y la app cliente mostrando la carta en vivo.

## Historias

| ID | Historia | Pts | Criterios de aceptación |
|---|---|---|---|
| ABBA-10 | Esquema de base de datos | 5 | Migraciones `0001_esquema` según [03](../03_base_de_datos.md); `supabase db push` en dev sin errores |
| ABBA-11 | Políticas RLS y funciones de rol | 5 | `0002_rls`; pruebas pgTAP: cliente no ve pedidos ajenos, barra no ve otro local, nadie marca `pagado` desde la app; corren en CI |
| ABBA-12 | Carta real en `seed.sql` | 3 | 7 categorías, 35 productos, grupos de opciones y extras con precios correctos validados por Abba |
| ABBA-13 | Subida de fotos a R2 | 3 | `r2-firmar-subida` entrega URL firmada solo a admin; imagen convertida a WebP ≤ 120 KB; servida en `img.` con caché |
| ABBA-14 | Auth: anónimo para clientes, email para staff | 3 | Cliente entra sin registrarse; staff inicia sesión con email; `perfiles` creado por trigger; roles aplicados |
| ABBA-15 | Modelos y repositorios en `core` | 3 | Modelos `freezed` de producto, opciones, pedido; repositorio de carta con caché y stream de Realtime |
| ABBA-16 | Cliente: inicio y categorías | 5 | Estado abierto/cerrado, mesa (si viene del QR), destacados, pestañas de categorías, filtros (popular, hasta S/ 10, nuevo, frío); agotados se ven deshabilitados |
| ABBA-17 | Cliente: detalle de producto con opciones | 5 | Grupos obligatorios/opcionales, una/varias, extras suman al precio; botón indica qué falta; cantidad |
| ABBA-18 | Cliente: buscador | 2 | Busca por nombre y descripción sin tildes; resultados al escribir |
| ABBA-19 | Ruta de mesa `/m/:numero` | 2 | Abre la web con la mesa fijada; mesa inexistente o inactiva → modo "para llevar" con aviso |
| ABBA-20 | Carta en tiempo real | 2 | Marcar agotado en la BD se refleja en la app en < 2 s sin recargar |
| ABBA-21 | Despliegue continuo a dev | 2 | Merge a `main` publica web cliente en `dev.pide.<dominio>` y functions/migraciones en dev |

## Entregable / demo de cierre
Abrir `dev.pide.<dominio>/m/4` en un celular: carta real de Abba con fotos, filtros, buscador y detalle con opciones; marcar un producto agotado en la BD y verlo cambiar en vivo.

## Dependencias de Abba
- Carta final con precios (inicio del sprint).
- Fotos (fin del sprint; mientras tanto, fotos de referencia).
