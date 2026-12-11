# Configurar llaves y Supabase (sin Docker)

Trabajamos directo con el proyecto de Supabase en la nube. No hace falta Docker.

## 1. Llaves públicas de la app → `env/dev.json`

```bash
cp env/dev.example.json env/dev.json     # env/dev.json NO se sube a GitHub
```

| Variable | Dónde se saca |
|---|---|
| `SUPABASE_URL` | Supabase → Project Settings → API → Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | Supabase → Project Settings → API Keys → **Publishable key** (`sb_publishable_...`). La llave `anon` antigua también funciona |
| `LOCAL_ID` | Déjalo como está (`...abba`): es el id de Abba que crea `seed.sql` |
| `MP_PUBLIC_KEY` | Mercado Pago Developers → tu aplicación → Credenciales de prueba → Public Key |
| `CULQI_PUBLIC_KEY` | Panel de Culqi → Desarrollo → Llaves → llave pública (`pk_test_...`) |
| `SENTRY_DSN` *(opcional)* | sentry.io → crea un proyecto Flutter → Client Keys (DSN). Vacío = sin reporte de errores |
| `FIREBASE_*` *(opcional, push)* | Ver sección 4b. Vacío = sin notificaciones push (el pedido igual se ve en vivo en la app) |

Estas llaves **son públicas por diseño**: viajan dentro de la app. La seguridad la pone la base de datos (RLS).

> ⚠️ **Nunca** pongas aquí la `service_role` / secret key de Supabase ni llaves secretas de pasarelas.

Ejecutar la app con esas llaves:

```bash
cd apps/cliente
flutter run -d chrome --dart-define-from-file=../../env/dev.json
```

## 2. Llaves secretas del servidor → `supabase/functions/.env`

```bash
cp supabase/functions/.env.example supabase/functions/.env   # tampoco se sube a GitHub
# completa los valores y súbelos a Supabase:
supabase secrets set --env-file supabase/functions/.env
```

## 3. Subir la base de datos a tu proyecto (una vez, y cada vez que haya migraciones nuevas)

```bash
supabase login                                   # abre el navegador
supabase link --project-ref <REF_DEL_PROYECTO>   # el ref está en la URL: https://<ref>.supabase.co
supabase db push                                 # aplica supabase/migrations/
supabase db push --include-seed                  # además carga la carta de Abba (solo la primera vez)
```

`supabase link` pide la contraseña de la base de datos (la que pusiste al crear el proyecto).

## 4. Activar en el panel de Supabase

- **Authentication → Sign In / Providers → Allow anonymous sign-ins**: activado (el cliente pide sin registrarse).
- **Authentication → Rate limits**: dejar los valores por defecto.
- **Authentication → Sign In / Providers → Allow manual linking**: activado (convierte al invitado en cuenta con Google/Apple sin perder sus pedidos).
- **Authentication → URL Configuration**:
  - *Site URL*: la web del cliente (p. ej. `https://pide.abba.pe`).
  - *Redirect URLs*: `https://pide.abba.pe/cuenta`, `http://localhost:8080/cuenta` y `pe.abba.abbacliente://login-callback/` (app móvil).

### 4a. Login con Google y Apple (opcional)

- **Google**: Google Cloud Console → APIs y servicios → Credenciales → *ID de cliente OAuth* tipo **Aplicación web**.
  En *URI de redireccionamiento autorizados* pon `https://<ref>.supabase.co/auth/v1/callback`.
  Copia el Client ID y el Secret en Supabase → Authentication → Providers → **Google**.
- **Apple** (obligatorio si la app de iOS ofrece Google): Apple Developer → Identifiers → un **Services ID**
  con *Sign in with Apple*, return URL `https://<ref>.supabase.co/auth/v1/callback`, y una **Key** de Sign in with Apple.
  Completa Supabase → Authentication → Providers → **Apple** (Services ID, Team ID, Key ID y la llave `.p8`).

### 4b. Notificaciones push con Firebase (opcional)

1. console.firebase.google.com → **Crear proyecto** (sin Analytics).
2. *Agregar app* **Android** con el paquete `pe.abba.abba_cliente` y *agregar app* **iOS** con el bundle `pe.abba.abbaCliente`.
   No hace falta descargar `google-services.json` ni `GoogleService-Info.plist`: copia sus valores a `env/dev.json`:

   | Variable | En `google-services.json` / `GoogleService-Info.plist` |
   |---|---|
   | `FIREBASE_PROJECT_ID` | `project_id` / `PROJECT_ID` |
   | `FIREBASE_SENDER_ID` | `project_number` / `GCM_SENDER_ID` |
   | `FIREBASE_API_KEY_ANDROID` | `current_key` (Android) |
   | `FIREBASE_APP_ID_ANDROID` | `mobilesdk_app_id` (Android) |
   | `FIREBASE_API_KEY_IOS` | `API_KEY` (iOS) |
   | `FIREBASE_APP_ID_IOS` | `GOOGLE_APP_ID` (iOS) |

3. **Servidor**: Configuración del proyecto → Cuentas de servicio → *Generar nueva clave privada*.
   Pega ese JSON (en una sola línea) en `FCM_SERVICE_ACCOUNT_JSON` de `supabase/functions/.env`.
4. **iOS**: Apple Developer → Keys → una llave **APNs**; súbela en Firebase → Configuración → Cloud Messaging.
   En Xcode activa *Push Notifications* y *Background Modes → Remote notifications* en el target Runner.
5. Activa el webhook de la sección 6 ("Push al cambiar pedido").

La app pide permiso de avisos **después del primer pago** (no al abrirla) y registra el celular con
`registrar_dispositivo`. En la web no hay push: el seguimiento se actualiza en vivo.

## 5. Crear el primer usuario admin de Abba

1. Authentication → Users → **Add user** (email y contraseña de Abba).
2. SQL Editor:
   ```sql
   update public.perfiles
   set rol = 'admin', local_id = '00000000-0000-0000-0000-00000000abba'
   where id = (select id from auth.users where email = 'correo-de-abba@ejemplo.pe');
   ```

## Pruebas de la base de datos sin Docker

```bash
cd supabase/tests && npm install && npm test
```

Usan PGlite (Postgres en memoria) con las mismas migraciones y la misma carta.

## 6. Webhooks y notificaciones

| Qué | Dónde | Valor |
|---|---|---|
| Webhook Mercado Pago | MP Developers → tu app → Webhooks (evento **Pagos**) | `https://<ref>.supabase.co/functions/v1/webhook-mp?local=00000000-0000-0000-0000-00000000abba` · copia la "clave secreta" en `MP_WEBHOOK_SECRET` |
| Webhook Culqi | Panel Culqi → Eventos → `charge.creation.succeeded` y `charge.refund...` | `https://<ref>.supabase.co/functions/v1/webhook-culqi?local=...abba&clave=<CULQI_WEBHOOK_CLAVE>` |
| Redirect OAuth de MP | MP Developers → tu app → URL de redireccionamiento | `https://<ref>.supabase.co/functions/v1/mp-conectar` |
| Push al cambiar pedido | Supabase → Database → Webhooks → tabla `pedidos`, evento **Update**, tipo *Supabase Edge Functions* → `notificar` | Header `x-webhook-secreto: <NOTIFICAR_SECRETO>` |
| Tareas programadas | Supabase → Database → Extensions → **pg_cron** | La migración `..._cron.sql` crea las tareas sola si la extensión está activa |

## 7. Cloudflare

1. **R2** → crea el bucket `abba-img` → *Settings → Public access* → conecta el dominio `img.<dominio>`.
2. **CORS del bucket** (para que el panel suba fotos desde el navegador):
   ```json
   [{ "AllowedOrigins": ["https://panel.<dominio>"], "AllowedMethods": ["PUT"], "AllowedHeaders": ["Content-Type"], "MaxAgeSeconds": 3600 }]
   ```
3. **R2 → Manage API tokens** → token con permiso *Object Read & Write* sobre `abba-img` → `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY`.
4. **Pages**: crea los proyectos `abba-cliente`, `abba-panel` (prod) y `abba-cliente-dev`, `abba-panel-dev`, y conéctales `pide.`, `panel.`, `dev.pide.`, `dev.panel.`.

## 8. Secretos de GitHub (despliegue automático)

GitHub → Settings → **Environments** → crea `dev` y `prod`, y en cada uno:

| Secreto | Valor |
|---|---|
| `SUPABASE_ACCESS_TOKEN` | supabase.com → Account → Access Tokens |
| `SUPABASE_PROJECT_REF` | ref del proyecto de ese ambiente |
| `SUPABASE_DB_PASSWORD` | contraseña de la base de ese ambiente |
| `CLOUDFLARE_API_TOKEN` | Cloudflare → My Profile → API Tokens (plantilla *Cloudflare Pages: Edit*) |
| `CLOUDFLARE_ACCOUNT_ID` | Cloudflare → panel derecho de tu cuenta |
| `ENV_JSON` | el contenido completo de `env/<ambiente>.json` |

Solo en `prod`: `SUPABASE_DB_URL` y `BACKUP_PASSPHRASE` (respaldo), `R2_BACKUP_BUCKET`, `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, y para Android `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

Con eso:
- **push a `main`** → se despliega solo a **dev**.
- **tag `v1.0.0`** (`git tag v1.0.0 && git push --tags`) → se despliega a **producción** y se compilan las apps de Android e iOS.
