-- ABBA-11 · Seguridad por filas (RLS) y permisos por columna.
-- La app usa solo la llave publishable (roles anon / authenticated).
-- Las Edge Functions usan service_role, que salta RLS: ahí se crean pedidos, pagos y comisiones.

-- ---------------------------------------------------------------- funciones de rol
create function public.mi_rol() returns public.rol_t
language sql stable security definer set search_path = '' as $$
  select coalesce((select rol from public.perfiles where id = auth.uid()), 'cliente'::public.rol_t)
$$;

create function public.mi_local() returns uuid
language sql stable security definer set search_path = '' as $$
  select local_id from public.perfiles where id = auth.uid()
$$;

create function public.es_staff_de(p_local uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.perfiles
    where id = auth.uid() and local_id = p_local and rol in ('barra', 'admin')
  )
$$;

create function public.es_admin_de(p_local uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.perfiles
    where id = auth.uid() and local_id = p_local and rol = 'admin'
  )
$$;

create function public.es_plataforma() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfiles where id = auth.uid() and rol = 'plataforma')
$$;

-- ---------------------------------------------------------------- activar RLS en todo
alter table public.locales         enable row level security;
alter table public.mesas           enable row level security;
alter table public.perfiles        enable row level security;
alter table public.categorias      enable row level security;
alter table public.productos       enable row level security;
alter table public.grupos_opcion   enable row level security;
alter table public.opciones        enable row level security;
alter table public.pedidos         enable row level security;
alter table public.pedido_items    enable row level security;
alter table public.pagos           enable row level security;
alter table public.liquidaciones   enable row level security;
alter table public.comisiones      enable row level security;
alter table public.dispositivos    enable row level security;
alter table public.eventos_webhook enable row level security;

-- ---------------------------------------------------------------- locales
-- Lectura pública sin las columnas de la pasarela; el admin solo edita datos operativos.
revoke all on public.locales from anon, authenticated;
grant select (id, nombre, direccion, zona_horaria, horario, abierto, minutos_base, empaque_cent, pasarela)
  on public.locales to anon, authenticated;
grant update (nombre, direccion, horario, abierto, minutos_base, empaque_cent)
  on public.locales to authenticated;

create policy locales_leer on public.locales for select using (true);
create policy locales_admin on public.locales for update
  using (public.es_admin_de(id)) with check (public.es_admin_de(id));

-- ---------------------------------------------------------------- mesas
create policy mesas_leer on public.mesas for select using (activa or public.es_staff_de(local_id));
create policy mesas_admin on public.mesas for all
  using (public.es_admin_de(local_id)) with check (public.es_admin_de(local_id));

-- ---------------------------------------------------------------- perfiles
-- Cada uno ve y edita su nombre/teléfono; el rol solo lo cambia el servidor.
revoke all on public.perfiles from anon, authenticated;
grant select on public.perfiles to authenticated;
grant update (nombre, telefono) on public.perfiles to authenticated;

create policy perfiles_propio on public.perfiles for select using (id = auth.uid());
create policy perfiles_admin on public.perfiles for select
  using (local_id is not null and public.es_admin_de(local_id));
create policy perfiles_plataforma on public.perfiles for select using (public.es_plataforma());
create policy perfiles_editar on public.perfiles for update
  using (id = auth.uid()) with check (id = auth.uid());

-- ---------------------------------------------------------------- carta
create policy categorias_leer on public.categorias for select
  using (activa or public.es_staff_de(local_id));
create policy categorias_admin on public.categorias for all
  using (public.es_admin_de(local_id)) with check (public.es_admin_de(local_id));

create policy productos_leer on public.productos for select
  using (activo or public.es_staff_de(local_id));
create policy productos_admin on public.productos for all
  using (public.es_admin_de(local_id)) with check (public.es_admin_de(local_id));
-- La barra solo puede marcar agotado / disponible, a través de esta función.
create function public.marcar_agotado(p_producto uuid, p_agotado boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.productos set agotado = p_agotado
  where id = p_producto and public.es_staff_de(local_id);
  if not found then
    raise exception 'No autorizado o producto inexistente' using errcode = '42501';
  end if;
end $$;
revoke execute on function public.marcar_agotado(uuid, boolean) from public, anon;
grant execute on function public.marcar_agotado(uuid, boolean) to authenticated;

create policy grupos_leer on public.grupos_opcion for select
  using (exists (select 1 from public.productos p where p.id = producto_id));
create policy grupos_admin on public.grupos_opcion for all
  using (exists (select 1 from public.productos p where p.id = producto_id and public.es_admin_de(p.local_id)))
  with check (exists (select 1 from public.productos p where p.id = producto_id and public.es_admin_de(p.local_id)));

create policy opciones_leer on public.opciones for select
  using (exists (select 1 from public.grupos_opcion g where g.id = grupo_id));
create policy opciones_admin on public.opciones for all
  using (exists (
    select 1 from public.grupos_opcion g join public.productos p on p.id = g.producto_id
    where g.id = grupo_id and public.es_admin_de(p.local_id)))
  with check (exists (
    select 1 from public.grupos_opcion g join public.productos p on p.id = g.producto_id
    where g.id = grupo_id and public.es_admin_de(p.local_id)));

-- ---------------------------------------------------------------- pedidos (solo lectura desde la app)
revoke insert, update, delete on public.pedidos, public.pedido_items from anon, authenticated;

create policy pedidos_cliente on public.pedidos for select using (cliente_id = auth.uid());
create policy pedidos_staff on public.pedidos for select using (public.es_staff_de(local_id));
create policy pedidos_plataforma on public.pedidos for select using (public.es_plataforma());

create policy items_leer on public.pedido_items for select
  using (exists (select 1 from public.pedidos p where p.id = pedido_id));

-- ---------------------------------------------------------------- dinero: solo admin del local y plataforma
revoke insert, update, delete on public.pagos, public.comisiones, public.liquidaciones
  from anon, authenticated;
revoke all on public.pagos, public.comisiones, public.liquidaciones from anon;

create policy pagos_leer on public.pagos for select using (
  public.es_plataforma()
  or exists (select 1 from public.pedidos p where p.id = pedido_id and public.es_admin_de(p.local_id))
);
create policy comisiones_leer on public.comisiones for select
  using (public.es_plataforma() or public.es_admin_de(local_id));
create policy liquidaciones_leer on public.liquidaciones for select
  using (public.es_plataforma() or public.es_admin_de(local_id));

-- ---------------------------------------------------------------- dispositivos (push)
create policy dispositivos_propios on public.dispositivos for all
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());

-- ---------------------------------------------------------------- webhooks: nadie desde la app
revoke all on public.eventos_webhook from anon, authenticated;

-- ---------------------------------------------------------------- tiempo real
alter publication supabase_realtime add table public.pedidos, public.productos, public.opciones;
