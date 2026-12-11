# 05 · Infraestructura, CI/CD y operación

## Ambientes

| | **dev** | **staging** (desde Sprint 3) | **prod** |
|---|---|---|---|
| Supabase | `abba-dev` (gratis) | `abba-staging` (gratis) | `abba-prod` (Pro) |
| Pasarela | llaves de prueba | llaves de prueba | llaves reales |
| Web cliente | `dev.pide.<dominio>` | `staging.pide.<dominio>` | `pide.<dominio>` |
| Web panel | `dev.panel.<dominio>` | `staging.panel.<dominio>` | `panel.<dominio>` |
| R2 | `abba-img-dev` | `abba-img-dev` | `abba-img` |
| Firebase | proyecto `abba-dev` | `abba-dev` | `abba-prod` |
| Móvil | build local / Firebase App Distribution | TestFlight + Play prueba interna | App Store + Play Store |

Configuración por ambiente con `--dart-define-from-file=env/<ambiente>.json` (solo valores públicos: URL de Supabase, llave anon, llave pública de pasarela, DSN de Sentry).

## Cloudflare

| Servicio | Uso | Detalle |
|---|---|---|
| **DNS** | Dominio del producto | `pide.`, `panel.`, `img.`, `api.` (opcional, proxy a Functions) |
| **Pages** | Webs Flutter | Proyectos `abba-cliente` y `abba-panel`; despliegue desde GitHub Actions |
| **R2** | Fotos | Subida con URL firmada (S3 presigned, 5 min) desde `r2-firmar-subida`; servidas en `img.` con `Cache-Control: public, max-age=31536000, immutable` (nombre de archivo con hash) |
| **WAF / reglas** | Protección | Límite de peticiones en `pide.` y `panel.`; bloqueo de bots básicos |
| **Headers** | Seguridad web | `_headers` en Pages: CSP, HSTS, `X-Frame-Options` (excepto `/pagar/*` que abre la webview) |

PWA: `manifest.json` con nombre "Abba en tu mesa", íconos y color oliva; service worker para cachear la carta.

## Supabase

- CLI de Supabase en el repo: `supabase db diff`, `supabase migration new`, `supabase db push`.
- **Nunca** cambios manuales en el panel de prod: todo es migración.
- Functions: `supabase functions deploy <nombre> --project-ref <ref>`.
- Secretos: `supabase secrets set MP_CLIENT_SECRET=... R2_ACCESS_KEY=...`.
- Auth: confirmación de email activada para staff; anónimos habilitados para clientes; Google y Apple Sign-In (Apple es obligatorio en iOS si se ofrece Google).
- Límites: rate limit de Auth, y en Functions validar tamaño de cuerpo y usuario.

## CI/CD (GitHub Actions)

| Workflow | Disparador | Hace |
|---|---|---|
| `ci.yml` | cada PR | `flutter analyze`, pruebas de `core`, `ui` y `cliente`, build web, `deno lint` + `deno test` de functions, `supabase db lint`, pruebas pgTAP de RLS |
| `deploy-dev.yml` | merge a `main` | migraciones + functions a dev; `flutter build web` → Pages dev |
| `deploy-prod.yml` | tag `v*.*.*` | migraciones + functions a prod; web a Pages prod; subir sourcemaps a Sentry |
| `mobile.yml` | tag `v*.*.*` | Android AAB → Play (prueba interna); iOS IPA → TestFlight (runner **macOS**) |
| `backup.yml` | semanal | `pg_dump` de prod cifrado → R2 |

**iOS y macOS se compilan en macOS.** Como desarrollamos en Windows, usamos runners `macos-latest` de GitHub Actions (o Codemagic). Firma con certificados guardados como secretos (fastlane `match` o Codemagic).

## Observabilidad

| Qué | Herramienta | Alerta |
|---|---|---|
| Errores Flutter web y panel | Sentry | Correo/Slack si aparece un error nuevo |
| Caídas Android/iOS | Crashlytics (+ Sentry) | Tasa de sesiones sin caídas < 99.5 % |
| Errores en Edge Functions | Sentry (SDK Deno) + logs de Supabase | Cualquier error en `crear-pago` o webhooks |
| Disponibilidad | Monitor externo (UptimeRobot / Better Stack) cada 1 min a `pide.` y a una function `/salud` | Caída > 2 min |
| Negocio | Consulta diaria | Pedidos `pagado` sin pasar a `entregado` en 60 min; pagos aprobados sin pedido pagado |

## Rendimiento (objetivos)

- Carta visible en **< 2.5 s** en 4G (web, primera carga) y < 1 s en visitas siguientes (caché PWA).
- Pedido nuevo en el panel de barra en **< 2 s** después del pago.
- Imágenes de carta en WebP ≤ 120 KB.
- Funciones de pago responden en < 3 s (sin contar la pasarela).

## Costos de infraestructura (aprox.)

| Servicio | Costo |
|---|---|
| Supabase Pro (prod) | US$ 25/mes |
| Supabase dev/staging | gratis |
| Cloudflare Pages + R2 + DNS | ~US$ 0–5/mes con este volumen |
| Firebase (FCM, Crashlytics) | gratis |
| Sentry | plan gratuito al inicio |
| Monitor de disponibilidad | plan gratuito |
| Dominio | ~US$ 15/año |
| Apple Developer | US$ 99/año |
| Google Play | US$ 25 (una vez) |
| GitHub Actions macOS | minutos incluidos / Codemagic plan gratuito para empezar |

## Runbook (incidentes comunes)

| Síntoma | Revisar | Acción |
|---|---|---|
| "No me deja pagar" | Sentry de `crear-pago`, estado de la pasarela | Si la pasarela está caída: activar aviso en la app ("pagos temporalmente no disponibles") desde el panel |
| Pedido pagado no aparece en barra | `eventos_webhook`, tabla `pagos` | Reprocesar el evento; revisar conexión Realtime del panel |
| Carta no carga | Cloudflare Pages, estado de Supabase | Revertir al despliegue anterior en Pages (1 clic) |
| Cobro duplicado | `pagos` por `pedido_id` | Reembolso desde el panel; revisar idempotencia |
| Fotos no cargan | R2 / dominio `img.` | Revisar DNS y reglas de caché |
