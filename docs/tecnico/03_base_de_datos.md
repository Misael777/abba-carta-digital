# 03 · Base de datos (Supabase / Postgres)

Todos los montos en **céntimos (`integer`)**. Todas las fechas `timestamptz` (UTC).

## Diagrama

```
locales ─┬─< mesas
         ├─< categorias ─< productos ─< grupos_opcion ─< opciones
         ├─< perfiles (staff)
         └─< pedidos ─┬─< pedido_items
                      ├─< pagos
                      └── comisiones
usuarios (auth.users) ─< pedidos (cliente)
                      ─< dispositivos (tokens push)
```

## Esquema (migración `0001_esquema.sql`)

```sql
create type rol_t        as enum ('cliente','barra','admin','plataforma');
create type modalidad_t  as enum ('mesa','llevar');
create type estado_ped_t as enum ('creado','pago_pendiente','pagado','en_preparacion',
                                  'listo','entregado','cancelado','reembolsado');
create type metodo_t     as enum ('yape','tarjeta');
create type pasarela_t   as enum ('mercadopago','culqi');
create type estado_com_t as enum ('cobrada','pendiente','devuelta');

create table locales (
  id               uuid primary key default gen_random_uuid(),
  nombre           text not null,
  direccion        text,
  zona_horaria     text not null default 'America/Lima',
  horario          jsonb not null default '{}',      -- {"lun":["15:00","21:30"], ...}
  abierto          boolean not null default true,    -- interruptor manual
  minutos_base     int not null default 6,
  empaque_cent     int not null default 100,         -- S/ 1.00
  comision_cent    int not null default 20,          -- S/ 0.20 por producto
  pasarela         pasarela_t,
  pasarela_cuenta  text,                             -- id de cuenta en la pasarela
  pasarela_secreto uuid,                             -- referencia a vault.secrets
  creado_en        timestamptz not null default now()
);

create table mesas (
  id        uuid primary key default gen_random_uuid(),
  local_id  uuid not null references locales on delete cascade,
  numero    int  not null,
  activa    boolean not null default true,
  unique (local_id, numero)
);

create table perfiles (
  id        uuid primary key references auth.users on delete cascade,
  rol       rol_t not null default 'cliente',
  local_id  uuid references locales,               -- null para clientes
  nombre    text,
  telefono  text
);

create table categorias (
  id        uuid primary key default gen_random_uuid(),
  local_id  uuid not null references locales on delete cascade,
  nombre    text not null,
  icono     text,
  orden     int not null default 0,
  activa    boolean not null default true
);

create table productos (
  id           uuid primary key default gen_random_uuid(),
  local_id     uuid not null references locales on delete cascade,
  categoria_id uuid not null references categorias,
  nombre       text not null,
  descripcion  text,
  precio_cent  int  not null check (precio_cent >= 0),
  foto_url     text,
  etiquetas    text[] not null default '{}',       -- {nuevo,frio,popular}
  minutos_prep int  not null default 5,
  agotado      boolean not null default false,
  activo       boolean not null default true,
  orden        int  not null default 0,
  actualizado  timestamptz not null default now()
);

create table grupos_opcion (
  id          uuid primary key default gen_random_uuid(),
  producto_id uuid not null references productos on delete cascade,
  titulo      text not null,                        -- "Leche", "Sabor"
  tipo        text not null check (tipo in ('una','varias')),
  obligatorio boolean not null default false,
  orden       int not null default 0
);

create table opciones (
  id          uuid primary key default gen_random_uuid(),
  grupo_id    uuid not null references grupos_opcion on delete cascade,
  nombre      text not null,
  extra_cent  int  not null default 0,
  por_defecto boolean not null default false,
  agotada     boolean not null default false,
  orden       int not null default 0
);

create table pedidos (
  id             uuid primary key default gen_random_uuid(),
  local_id       uuid not null references locales,
  cliente_id     uuid not null references auth.users,
  codigo         text not null,                     -- A-123 (único por local y día)
  modalidad      modalidad_t not null,
  mesa           int,
  hora_recojo    timestamptz,
  notas          text check (char_length(notas) <= 280),
  sorbete        boolean not null default false,
  comprobante    text not null default 'boleta' check (comprobante in ('boleta','factura')),
  ruc            text,
  subtotal_cent  int not null,
  empaque_cent   int not null default 0,
  total_cent     int not null,
  productos_cant int not null,                      -- base de la comisión
  estado         estado_ped_t not null default 'creado',
  clave_idem     uuid not null unique,              -- idempotencia de creación
  creado_en      timestamptz not null default now(),
  pagado_en      timestamptz,
  listo_en       timestamptz,
  entregado_en   timestamptz,
  check (modalidad = 'llevar' or mesa is not null)
);

create table pedido_items (
  id          uuid primary key default gen_random_uuid(),
  pedido_id   uuid not null references pedidos on delete cascade,
  producto_id uuid not null references productos,
  nombre      text not null,                        -- copiado: el historial no cambia si cambia la carta
  cantidad    int  not null check (cantidad between 1 and 20),
  opciones    jsonb not null default '[]',          -- [{"grupo":"Leche","opcion":"Avena","extra_cent":200}]
  unit_cent   int  not null,                        -- precio + extras, congelado
  total_cent  int  not null
);

create table pagos (
  id              uuid primary key default gen_random_uuid(),
  pedido_id       uuid not null references pedidos,
  pasarela        pasarela_t not null,
  externo_id      text unique,                      -- id del cobro en MP / Culqi
  metodo          metodo_t not null,
  estado          text not null,                    -- aprobado, rechazado, pendiente, reembolsado
  monto_cent      int  not null,
  fee_pasarela_cent int,
  respuesta       jsonb,                            -- respuesta cruda (sin datos sensibles)
  creado_en       timestamptz not null default now()
);

create table comisiones (
  id         uuid primary key default gen_random_uuid(),
  pedido_id  uuid not null unique references pedidos,
  local_id   uuid not null references locales,
  productos  int not null,
  monto_cent int not null,                          -- productos × locales.comision_cent
  estado     estado_com_t not null,
  liquidacion_id uuid,                              -- Plan B: a qué liquidación mensual pertenece
  creado_en  timestamptz not null default now()
);

create table dispositivos (
  token      text primary key,
  usuario_id uuid not null references auth.users on delete cascade,
  plataforma text not null,                         -- android, ios, web
  actualizado timestamptz not null default now()
);

create table eventos_webhook (                      -- registro y deduplicación de webhooks
  id         text primary key,                      -- id del evento de la pasarela
  pasarela   pasarela_t not null,
  payload    jsonb not null,
  procesado  boolean not null default false,
  recibido_en timestamptz not null default now()
);

create index on pedidos (local_id, estado, creado_en desc);
create index on pedidos (cliente_id, creado_en desc);
create index on productos (local_id, categoria_id, orden);
create index on comisiones (local_id, creado_en);
```

## Reglas clave

- **Transición de estados** con una función `cambiar_estado(pedido_id, nuevo)` que valida el paso permitido:
  `creado→pago_pendiente→pagado→en_preparacion→listo→entregado`; `cancelado` solo antes de `en_preparacion`; `reembolsado` desde `pagado` o posterior.
- **`pagado` solo lo pone el webhook** (service role), nunca la app.
- **Código del pedido** (`A-123`): secuencia por local que se reinicia cada día.
- **Comisión:** `productos_cant = sum(pedido_items.cantidad)`; extras, empaque y propina no cuentan.
- **Expiración:** `pg_cron` cada 5 min cancela pedidos en `pago_pendiente` con más de 15 min.

## RLS (migración `0002_rls.sql`)

```sql
alter table productos enable row level security;  -- (y en todas las tablas)

-- función auxiliar
create function mi_rol() returns rol_t language sql stable security definer as
  $$ select coalesce((select rol from perfiles where id = auth.uid()), 'cliente') $$;
create function mi_local() returns uuid language sql stable security definer as
  $$ select local_id from perfiles where id = auth.uid() $$;

-- carta: lectura pública, escritura solo admin del local
create policy carta_leer   on productos for select using (activo);
create policy carta_admin  on productos for all
  using (mi_rol() = 'admin' and local_id = mi_local())
  with check (mi_rol() = 'admin' and local_id = mi_local());

-- pedidos: el cliente ve los suyos; staff ve los de su local
create policy ped_cliente on pedidos for select using (cliente_id = auth.uid());
create policy ped_staff   on pedidos for select
  using (mi_rol() in ('barra','admin') and local_id = mi_local());
-- INSERT de pedidos: solo vía Edge Function crear-pedido (service role) → sin policy de insert
-- UPDATE de estado: solo vía función cambiar_estado() con validación de rol

-- comisiones y pagos: solo plataforma (y admin del local en solo lectura para su reporte)
create policy com_plataforma on comisiones for select using (mi_rol() = 'plataforma');
create policy com_admin      on comisiones for select
  using (mi_rol() = 'admin' and local_id = mi_local());
```

Pruebas de RLS con **pgTAP** en `supabase/tests/`: un cliente no ve pedidos ajenos, la barra no ve otro local, nadie puede poner `pagado` desde la app, etc. Corren en CI.

## Realtime

Publicar `pedidos` y `productos` en `supabase_realtime`.
- Barra: suscripción a `pedidos` filtrada por `local_id` (RLS aplica).
- Cliente: suscripción a su pedido por `id`.
- Carta: suscripción a `productos` para agotados y cambios de precio.

## Respaldos

- Supabase Pro: respaldo diario automático (7 días).
- Además, `pg_dump` semanal a R2 por GitHub Actions (cifrado), con retención de 3 meses.
- Ensayo de restauración antes del lanzamiento.
