-- ABBA-10 · Esquema base. Montos en CÉNTIMOS (integer), fechas timestamptz (UTC).
-- Ver docs/tecnico/03_base_de_datos.md

create type public.rol_t        as enum ('cliente', 'barra', 'admin', 'plataforma');
create type public.modalidad_t  as enum ('mesa', 'llevar');
create type public.estado_ped_t as enum ('creado', 'pago_pendiente', 'pagado', 'en_preparacion',
                                         'listo', 'entregado', 'cancelado', 'reembolsado');
create type public.metodo_t     as enum ('yape', 'tarjeta');
create type public.pasarela_t   as enum ('mercadopago', 'culqi');
create type public.estado_com_t as enum ('cobrada', 'pendiente', 'devuelta');
create type public.tipo_grupo_t as enum ('una', 'varias');

-- ---------------------------------------------------------------- locales
create table public.locales (
  id               uuid primary key default gen_random_uuid(),
  nombre           text not null,
  direccion        text,
  zona_horaria     text not null default 'America/Lima',
  -- {"lun":["15:00","21:30"], ..., "dom":null}
  horario          jsonb not null default '{}',
  abierto          boolean not null default true,       -- interruptor manual
  minutos_base     int  not null default 6 check (minutos_base > 0),
  empaque_cent     int  not null default 100 check (empaque_cent >= 0),
  comision_cent    int  not null default 20 check (comision_cent >= 0),
  pasarela         public.pasarela_t,
  pasarela_cuenta  text,                                -- id de cuenta en la pasarela
  pasarela_secreto uuid,                                -- referencia a vault.secrets (nunca el valor)
  creado_en        timestamptz not null default now()
);

create table public.mesas (
  id        uuid primary key default gen_random_uuid(),
  local_id  uuid not null references public.locales on delete cascade,
  numero    int  not null check (numero > 0),
  activa    boolean not null default true,
  unique (local_id, numero)
);

-- ---------------------------------------------------------------- perfiles
create table public.perfiles (
  id        uuid primary key references auth.users on delete cascade,
  rol       public.rol_t not null default 'cliente',
  local_id  uuid references public.locales,
  nombre    text,
  telefono  text,
  check (rol in ('cliente', 'plataforma') or local_id is not null)
);

-- ---------------------------------------------------------------- carta
create table public.categorias (
  id        uuid primary key default gen_random_uuid(),
  local_id  uuid not null references public.locales on delete cascade,
  codigo    text not null,                              -- 'cafe', 'frio', ...
  nombre    text not null,
  resumen   text,
  foto      text,                                       -- clave en R2: carta/cappuccino.jpg
  orden     int  not null default 0,
  activa    boolean not null default true,
  unique (local_id, codigo)
);

create table public.productos (
  id           uuid primary key default gen_random_uuid(),
  local_id     uuid not null references public.locales on delete cascade,
  categoria_id uuid not null references public.categorias on delete restrict,
  codigo       text not null,                           -- 'c1', 'f2', ...
  nombre       text not null,
  descripcion  text not null default '',
  precio_cent  int  not null check (precio_cent >= 0),
  foto         text,                                    -- clave en R2
  etiquetas    text[] not null default '{}',            -- {popular,nuevo,frio,veg}
  minutos_prep int  not null default 5 check (minutos_prep > 0),
  agotado      boolean not null default false,
  activo       boolean not null default true,
  orden        int  not null default 0,
  actualizado  timestamptz not null default now(),
  unique (local_id, codigo)
);

create table public.grupos_opcion (
  id          uuid primary key default gen_random_uuid(),
  producto_id uuid not null references public.productos on delete cascade,
  codigo      text not null,                            -- 'leche', 'sabor', ...
  titulo      text not null,
  subtitulo   text,
  tipo        public.tipo_grupo_t not null,
  obligatorio boolean not null default false,
  orden       int  not null default 0,
  unique (producto_id, codigo)
);

create table public.opciones (
  id          uuid primary key default gen_random_uuid(),
  grupo_id    uuid not null references public.grupos_opcion on delete cascade,
  codigo      text not null,
  nombre      text not null,
  subtitulo   text,
  extra_cent  int  not null default 0 check (extra_cent >= 0),
  por_defecto boolean not null default false,
  agotada     boolean not null default false,
  orden       int  not null default 0,
  unique (grupo_id, codigo)
);

-- ---------------------------------------------------------------- pedidos
create table public.pedidos (
  id             uuid primary key default gen_random_uuid(),
  local_id       uuid not null references public.locales,
  cliente_id     uuid not null references auth.users,
  codigo         text not null,                         -- A-123 (único por local y día)
  dia            date not null default (now() at time zone 'America/Lima')::date,
  modalidad      public.modalidad_t not null,
  mesa           int,
  hora_recojo    timestamptz,
  notas          text check (char_length(notas) <= 280),
  sorbete        boolean not null default false,
  comprobante    text not null default 'boleta' check (comprobante in ('boleta', 'factura')),
  ruc            text check (ruc is null or ruc ~ '^[0-9]{11}$'),
  subtotal_cent  int  not null check (subtotal_cent >= 0),
  empaque_cent   int  not null default 0 check (empaque_cent >= 0),
  total_cent     int  not null check (total_cent = subtotal_cent + empaque_cent),
  productos_cant int  not null check (productos_cant > 0),
  estado         public.estado_ped_t not null default 'creado',
  clave_idem     uuid not null unique,
  creado_en      timestamptz not null default now(),
  pagado_en      timestamptz,
  listo_en       timestamptz,
  entregado_en   timestamptz,
  unique (local_id, dia, codigo),
  check (modalidad = 'llevar' or mesa is not null),
  check (comprobante = 'boleta' or ruc is not null)
);

create table public.pedido_items (
  id          uuid primary key default gen_random_uuid(),
  pedido_id   uuid not null references public.pedidos on delete cascade,
  producto_id uuid not null references public.productos,
  nombre      text not null,                            -- copia: el historial no cambia con la carta
  cantidad    int  not null check (cantidad between 1 and 20),
  opciones    jsonb not null default '[]',              -- [{"grupo":"Leche","opcion":"Avena","extra_cent":200}]
  unit_cent   int  not null check (unit_cent >= 0),
  total_cent  int  not null check (total_cent = unit_cent * cantidad)
);

create table public.pagos (
  id                uuid primary key default gen_random_uuid(),
  pedido_id         uuid not null references public.pedidos,
  pasarela          public.pasarela_t not null,
  externo_id        text unique,
  metodo            public.metodo_t not null,
  estado            text not null check (estado in ('aprobado', 'rechazado', 'pendiente', 'reembolsado')),
  monto_cent        int  not null,
  fee_pasarela_cent int,
  respuesta         jsonb,
  creado_en         timestamptz not null default now()
);

create table public.liquidaciones (                     -- Plan B: cobro mensual de comisiones
  id         uuid primary key default gen_random_uuid(),
  local_id   uuid not null references public.locales,
  periodo    date not null,                             -- primer día del mes
  productos  int  not null,
  monto_cent int  not null,
  pagada     boolean not null default false,
  creado_en  timestamptz not null default now(),
  unique (local_id, periodo)
);

create table public.comisiones (
  id             uuid primary key default gen_random_uuid(),
  pedido_id      uuid not null unique references public.pedidos,
  local_id       uuid not null references public.locales,
  productos      int  not null check (productos > 0),
  monto_cent     int  not null check (monto_cent >= 0),
  estado         public.estado_com_t not null,
  liquidacion_id uuid references public.liquidaciones,
  creado_en      timestamptz not null default now()
);

create table public.dispositivos (
  token       text primary key,
  usuario_id  uuid not null references auth.users on delete cascade,
  plataforma  text not null check (plataforma in ('android', 'ios', 'web', 'windows', 'macos')),
  actualizado timestamptz not null default now()
);

create table public.eventos_webhook (
  id          text primary key,
  pasarela    public.pasarela_t not null,
  payload     jsonb not null,
  procesado   boolean not null default false,
  recibido_en timestamptz not null default now()
);

-- ---------------------------------------------------------------- índices
create index on public.mesas (local_id);
create index on public.categorias (local_id, orden);
create index on public.productos (local_id, categoria_id, orden);
create index on public.grupos_opcion (producto_id, orden);
create index on public.opciones (grupo_id, orden);
create index on public.pedidos (local_id, estado, creado_en desc);
create index on public.pedidos (cliente_id, creado_en desc);
create index on public.pedido_items (pedido_id);
create index on public.pagos (pedido_id);
create index on public.comisiones (local_id, creado_en);
create index on public.dispositivos (usuario_id);

-- ---------------------------------------------------------------- triggers
create function public.tocar_actualizado() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.actualizado := now();
  return new;
end $$;

create trigger productos_actualizado before update on public.productos
  for each row execute function public.tocar_actualizado();

-- Perfil automático al crear un usuario (cliente por defecto).
create function public.crear_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.perfiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;

create trigger usuarios_crear_perfil after insert on auth.users
  for each row execute function public.crear_perfil();
