# 06 · Seguridad, calidad y requisitos legales

## Seguridad

| Área | Medida |
|---|---|
| Acceso a datos | RLS en todas las tablas; app solo con llave `anon`; `service_role` solo en Functions |
| Pagos | Tokenización en el dispositivo (SDK de pasarela); nunca guardamos tarjeta/CVV/código Yape |
| Secretos | Supabase Vault y secretos de Functions/GitHub; nada en el repo (revisión con `gitleaks` en CI) |
| Webhooks | Firma validada + consulta a la API de la pasarela + deduplicación |
| Precios | Siempre recalculados en el servidor |
| Staff | Contraseña robusta; sesiones del panel con expiración; cuentas personales (no una compartida) |
| Abuso | Rate limit en Cloudflare y en `crear-pedido` (p. ej. 10 pedidos/hora por usuario anónimo) |
| Web | HTTPS forzado, CSP, HSTS |
| Dependencias | Dependabot + revisión mensual |
| Revisión | Checklist OWASP MASVS (móvil) y ASVS nivel 1 (web) antes de lanzar |

## Estrategia de pruebas

| Nivel | Qué | Herramienta | Meta |
|---|---|---|---|
| Unitarias | Cálculo de precios, extras, comisión, transiciones de estado | `flutter_test`, `deno test` | Cobertura ≥ 80 % en `core` y `_shared` |
| Base de datos | RLS y funciones SQL | pgTAP | Todas las políticas con prueba |
| Widget | Pantallas clave (detalle con opciones, carrito, checkout) | `flutter_test` + golden tests | — |
| Integración | Pedido completo contra Supabase dev y pasarela sandbox | `integration_test` | Flujo mesa y llevar, Yape y tarjeta |
| Manual / QA | Matriz de dispositivos | — | Ver abajo |
| Carga | 50 pedidos en 10 min (hora punta) | k6 contra staging | Sin errores, p95 < 3 s |

### Matriz de dispositivos (QA)
- Android: gama media (Android 10+), gama baja con 3 GB RAM.
- iPhone: iOS 16+ (un modelo pequeño y uno grande).
- Web móvil: Chrome Android, Safari iOS.
- Panel: Chrome en PC Windows, tablet Android en la barra, Mac (Safari/Chrome).

## Accesibilidad
- Contraste AA en ambos temas.
- Tamaño de toque ≥ 44 px.
- Etiquetas semánticas (`Semantics`) en botones e imágenes.
- Texto escalable (no romper con letra grande del sistema).

## Requisitos legales (Perú)

| Tema | Qué hacer | Responsable |
|---|---|---|
| **Protección de datos personales** (Ley N.° 29733 y su reglamento) | Política de privacidad, consentimiento al crear cuenta, finalidad clara de los datos, canal para derechos ARCO; evaluar inscripción del banco de datos ante la Autoridad de Protección de Datos | Abba (titular) con nuestro apoyo |
| **Libro de Reclamaciones** (Código de Protección y Defensa del Consumidor) | Enlace visible al Libro de Reclamaciones virtual de Abba en la app y en la web | Abba |
| **Términos y condiciones** | Condiciones de pedido, cancelación y reembolso | Abba con nuestro apoyo |
| **Comprobantes electrónicos (SUNAT)** | La app registra boleta/factura y RUC; Abba emite el comprobante con su sistema. Integración automática con su facturador: fuera del alcance inicial (fase posterior) | Abba |
| **Nuestra facturación** | Comprobante a Abba por las comisiones | Nosotros |
| **Contrato** | Comisión S/ 0.20 y reglas de conteo, pagos solo en app, comisión de pasarela a cargo de Abba, plazo mínimo, propiedad del software, SLA de soporte | Ambos |
| **Tiendas** | Política de privacidad pública (URL), formulario de seguridad de datos (Play) y etiquetas de privacidad (App Store); opción de eliminar cuenta desde la app (requisito de Apple y Google) | Nosotros |

> Revisar los textos legales con un abogado antes del lanzamiento.

## SLA de soporte propuesto (contrato)

| Severidad | Ejemplo | Respuesta | Solución objetivo |
|---|---|---|---|
| Crítica | No se puede pedir ni pagar | 1 h (horario de atención) | 4 h |
| Alta | Barra no recibe pedidos en vivo | 4 h | 1 día |
| Media | Error en un reporte | 1 día | 3 días |
| Baja | Ajuste visual / cambio de texto | 3 días | Siguiente versión |
