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
