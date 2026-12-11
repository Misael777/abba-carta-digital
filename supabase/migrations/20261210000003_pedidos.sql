-- ABBA-32/34/38 · Lógica de pedidos en la base (fuente de verdad de precios y estados).
-- La app llama crear_pedido() y cambiar_estado(); las Edge Functions de pago (service_role)
-- llaman confirmar_pago(), registrar_rechazo() y reembolsar_pedido().

-- ---------------------------------------------------------------- utilidades
create table public.codigos_dia (
  local_id uuid not null references public.locales on delete cascade,
  dia      date not null,
  ultimo   int  not null default 100,
  primary key (local_id, dia)
);
alter table public.codigos_dia enable row level security;
revoke all on public.codigos_dia from anon, authenticated;

create function public.hora_lima() returns timestamp
language sql stable set search_path = '' as $$
  select (now() at time zone 'America/Lima')
$$;

-- ¿El local está atendiendo ahora? (interruptor manual + horario del día)
create function public.local_atendiendo(p_local uuid) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  l public.locales;
  ahora timestamp := public.hora_lima();
  dia text := (array['lun','mar','mie','jue','vie','sab','dom'])[extract(isodow from ahora)::int];
  rango jsonb;
begin
  select * into l from public.locales where id = p_local;
  if not found or not l.abierto then return false; end if;
  rango := l.horario -> dia;
  if rango is null or jsonb_typeof(rango) <> 'array' then return false; end if;
  return ahora::time >= (rango ->> 0)::time and ahora::time < (rango ->> 1)::time;
end $$;

-- ---------------------------------------------------------------- crear pedido
-- p_items: [{"producto":"c4","cantidad":2,"opciones":{"leche":["deslac"],"size":["big"]}}]
create function public.crear_pedido(
  p_local       uuid,
  p_modalidad   public.modalidad_t,
  p_items       jsonb,
  p_clave       uuid,
  p_mesa        int default null,
  p_hora_recojo timestamptz default null,
  p_notas       text default null,
  p_sorbete     boolean default false,
  p_comprobante text default 'boleta',
  p_ruc         text default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_cliente  uuid := auth.uid();
  v_existente public.pedidos;
  v_local    public.locales;
  v_item     jsonb;
  v_prod     public.productos;
  v_grupo    public.grupos_opcion;
  v_sel      jsonb;
  v_opc      public.opciones;
  v_cod      text;
  v_cant     int;
  v_unit     int;
  v_snap     jsonb;
  v_subtotal int := 0;
  v_productos int := 0;
  v_empaque  int := 0;
  v_pedido   uuid;
  v_codigo   text;
  v_dia      date := public.hora_lima()::date;
  v_n        int;
  v_lineas   jsonb := '[]';
begin
  if v_cliente is null then
    raise exception 'Inicia sesión para pedir' using errcode = '28000';
  end if;

  -- Idempotencia: el mismo pedido enviado dos veces devuelve el primero.
  select * into v_existente from public.pedidos where clave_idem = p_clave;
  if found then
    if v_existente.cliente_id <> v_cliente then
      raise exception 'Clave de pedido inválida' using errcode = '22023';
    end if;
    return jsonb_build_object('id', v_existente.id, 'codigo', v_existente.codigo,
      'total_cent', v_existente.total_cent, 'estado', v_existente.estado);
  end if;

  -- Límite anti-abuso: 10 pedidos por hora por cliente.
  if (select count(*) from public.pedidos
      where cliente_id = v_cliente and creado_en > now() - interval '1 hour') >= 10 then
    raise exception 'Demasiados pedidos seguidos. Intenta en unos minutos.' using errcode = '54000';
  end if;

  select * into v_local from public.locales where id = p_local;
  if not found then raise exception 'Local no encontrado' using errcode = '22023'; end if;
  if not public.local_atendiendo(p_local) then
    raise exception 'Abba está cerrado en este momento' using errcode = '22023';
  end if;

  if p_modalidad = 'mesa' then
    if p_mesa is null or not exists (
      select 1 from public.mesas where local_id = p_local and numero = p_mesa and activa) then
      raise exception 'Mesa no válida' using errcode = '22023';
    end if;
  else
    p_mesa := null;
    v_empaque := v_local.empaque_cent;
    if p_hora_recojo is not null and (p_hora_recojo < now() or p_hora_recojo > now() + interval '12 hours') then
      raise exception 'Hora de recojo no válida' using errcode = '22023';
    end if;
  end if;

  if p_comprobante = 'factura' and (p_ruc is null or p_ruc !~ '^(10|15|17|20)[0-9]{9}$') then
    raise exception 'RUC no válido' using errcode = '22023';
  end if;

  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'El pedido está vacío' using errcode = '22023';
  end if;
  if jsonb_array_length(p_items) > 30 then
    raise exception 'Demasiados productos en un pedido' using errcode = '22023';
  end if;

  -- Validar y valorizar cada línea con los precios de la base.
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_cant := coalesce((v_item ->> 'cantidad')::int, 0);
    if v_cant < 1 or v_cant > 20 then
      raise exception 'Cantidad no válida' using errcode = '22023';
    end if;

    select * into v_prod from public.productos
    where local_id = p_local and codigo = v_item ->> 'producto';
    if not found or not v_prod.activo then
      raise exception 'Producto no disponible: %', v_item ->> 'producto' using errcode = '22023';
    end if;
    if v_prod.agotado then
      raise exception '% está agotado', v_prod.nombre using errcode = '22023';
    end if;

    v_sel := coalesce(v_item -> 'opciones', '{}');
    -- grupos enviados que no existen
    for v_cod in select jsonb_object_keys(v_sel) loop
      if not exists (select 1 from public.grupos_opcion where producto_id = v_prod.id and codigo = v_cod) then
        raise exception 'Opción no válida para %', v_prod.nombre using errcode = '22023';
      end if;
    end loop;

    v_unit := v_prod.precio_cent;
    v_snap := '[]';
    for v_grupo in select * from public.grupos_opcion where producto_id = v_prod.id order by orden loop
      v_n := coalesce(jsonb_array_length(v_sel -> v_grupo.codigo), 0);
      if v_grupo.obligatorio and v_n = 0 then
        raise exception 'Elige %', lower(v_grupo.titulo) using errcode = '22023';
      end if;
      if v_grupo.tipo = 'una' and v_n > 1 then
        raise exception 'Solo una opción en %', lower(v_grupo.titulo) using errcode = '22023';
      end if;
      for v_cod in select jsonb_array_elements_text(coalesce(v_sel -> v_grupo.codigo, '[]')) loop
        select * into v_opc from public.opciones where grupo_id = v_grupo.id and codigo = v_cod;
        if not found then
          raise exception 'Opción no válida para %', v_prod.nombre using errcode = '22023';
        end if;
        if v_opc.agotada then
          raise exception '% está agotado', v_opc.nombre using errcode = '22023';
        end if;
        v_unit := v_unit + v_opc.extra_cent;
        v_snap := v_snap || jsonb_build_object('grupo', v_grupo.titulo, 'opcion', v_opc.nombre,
                                               'extra_cent', v_opc.extra_cent,
                                               'grupo_codigo', v_grupo.codigo, 'opcion_codigo', v_opc.codigo);
      end loop;
    end loop;

    v_subtotal := v_subtotal + v_unit * v_cant;
    v_productos := v_productos + v_cant;
    v_lineas := v_lineas || jsonb_build_object('producto_id', v_prod.id, 'nombre', v_prod.nombre,
      'cantidad', v_cant, 'opciones', v_snap, 'unit_cent', v_unit);
  end loop;

  -- Código correlativo del día: A-101, A-102, ...
  insert into public.codigos_dia (local_id, dia) values (p_local, v_dia)
  on conflict (local_id, dia) do update set ultimo = public.codigos_dia.ultimo + 1
  returning ultimo into v_n;
  v_codigo := 'A-' || v_n;

  insert into public.pedidos (local_id, cliente_id, codigo, dia, modalidad, mesa, hora_recojo, notas, sorbete,
    comprobante, ruc, subtotal_cent, empaque_cent, total_cent, productos_cant, estado, clave_idem)
  values (p_local, v_cliente, v_codigo, v_dia, p_modalidad, p_mesa, p_hora_recojo,
    nullif(left(trim(coalesce(p_notas, '')), 280), ''), coalesce(p_sorbete, false),
    coalesce(p_comprobante, 'boleta'), case when p_comprobante = 'factura' then p_ruc end,
    v_subtotal, v_empaque, v_subtotal + v_empaque, v_productos, 'pago_pendiente', p_clave)
  returning id into v_pedido;

  insert into public.pedido_items (pedido_id, producto_id, nombre, cantidad, opciones, unit_cent, total_cent)
  select v_pedido, (l ->> 'producto_id')::uuid, l ->> 'nombre', (l ->> 'cantidad')::int, l -> 'opciones',
         (l ->> 'unit_cent')::int, (l ->> 'unit_cent')::int * (l ->> 'cantidad')::int
  from jsonb_array_elements(v_lineas) l;

  return jsonb_build_object('id', v_pedido, 'codigo', v_codigo,
    'total_cent', v_subtotal + v_empaque, 'estado', 'pago_pendiente');
end $$;

-- ---------------------------------------------------------------- pagos (solo servidor)
-- Llamada por el webhook / crear-pago cuando la pasarela confirma el cobro.
create function public.confirmar_pago(
  p_pedido      uuid,
  p_pasarela    public.pasarela_t,
  p_externo     text,
  p_metodo      public.metodo_t,
  p_monto       int,
  p_fee         int default null,
  p_split       boolean default false,
  p_respuesta   jsonb default null
) returns public.estado_ped_t
language plpgsql security definer set search_path = '' as $$
declare
  v_ped public.pedidos;
  v_com int;
begin
  select * into v_ped from public.pedidos where id = p_pedido for update;
  if not found then raise exception 'Pedido no encontrado' using errcode = '22023'; end if;

  insert into public.pagos (pedido_id, pasarela, externo_id, metodo, estado, monto_cent, fee_pasarela_cent, respuesta)
  values (p_pedido, p_pasarela, p_externo, p_metodo, 'aprobado', p_monto, p_fee, p_respuesta)
  on conflict (externo_id) do update
    set estado = 'aprobado', fee_pasarela_cent = coalesce(excluded.fee_pasarela_cent, public.pagos.fee_pasarela_cent);

  if p_monto <> v_ped.total_cent then
    raise exception 'El monto pagado (%) no coincide con el pedido (%)', p_monto, v_ped.total_cent
      using errcode = '22023';
  end if;

  -- Ya estaba pagado (webhook repetido): no hacer nada más.
  if v_ped.estado <> 'pago_pendiente' and v_ped.estado <> 'cancelado' then
    return v_ped.estado;
  end if;

  update public.pedidos set estado = 'pagado', pagado_en = now() where id = p_pedido;

  select v_ped.productos_cant * comision_cent into v_com from public.locales where id = v_ped.local_id;
  insert into public.comisiones (pedido_id, local_id, productos, monto_cent, estado)
  values (p_pedido, v_ped.local_id, v_ped.productos_cant, v_com,
          case when p_split then 'cobrada' else 'pendiente' end::public.estado_com_t)
  on conflict (pedido_id) do nothing;

  return 'pagado';
end $$;

create function public.registrar_rechazo(
  p_pedido uuid, p_pasarela public.pasarela_t, p_externo text, p_metodo public.metodo_t,
  p_monto int, p_respuesta jsonb default null
) returns void
language sql security definer set search_path = '' as $$
  insert into public.pagos (pedido_id, pasarela, externo_id, metodo, estado, monto_cent, respuesta)
  values (p_pedido, p_pasarela, p_externo, p_metodo, 'rechazado', p_monto, p_respuesta)
  on conflict (externo_id) do update set estado = 'rechazado';
$$;

create function public.reembolsar_pedido(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.pedidos set estado = 'reembolsado'
  where id = p_pedido and estado in ('pagado', 'en_preparacion', 'listo', 'entregado');
  if not found then
    raise exception 'Este pedido no se puede reembolsar' using errcode = '22023';
  end if;
  update public.pagos set estado = 'reembolsado' where pedido_id = p_pedido and estado = 'aprobado';
  update public.comisiones set estado = 'devuelta' where pedido_id = p_pedido;
end $$;

-- ---------------------------------------------------------------- estados (barra y cliente)
create function public.cambiar_estado(p_pedido uuid, p_estado public.estado_ped_t) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_ped public.pedidos;
  v_ok boolean;
begin
  select * into v_ped from public.pedidos where id = p_pedido for update;
  if not found then raise exception 'Pedido no encontrado' using errcode = '22023'; end if;

  if public.es_staff_de(v_ped.local_id) then
    v_ok := (v_ped.estado, p_estado) in (
      ('pagado'::public.estado_ped_t, 'en_preparacion'::public.estado_ped_t),
      ('pagado', 'listo'),
      ('en_preparacion', 'listo'),
      ('listo', 'entregado'),
      ('en_preparacion', 'pagado'),   -- deshacer
      ('listo', 'en_preparacion'));   -- deshacer
  elsif v_ped.cliente_id = auth.uid() then
    -- El cliente solo puede cancelar mientras no haya pagado.
    v_ok := p_estado = 'cancelado' and v_ped.estado in ('creado', 'pago_pendiente');
  else
    raise exception 'No autorizado' using errcode = '42501';
  end if;

  if not v_ok then
    raise exception 'No se puede pasar de % a %', v_ped.estado, p_estado using errcode = '22023';
  end if;

  update public.pedidos set
    estado = p_estado,
    listo_en = case when p_estado = 'listo' then now() else listo_en end,
    entregado_en = case when p_estado = 'entregado' then now() else entregado_en end
  where id = p_pedido;
end $$;

-- ---------------------------------------------------------------- tareas programadas
create function public.expirar_pedidos() returns int
language sql security definer set search_path = '' as $$
  with x as (
    update public.pedidos set estado = 'cancelado'
    where estado = 'pago_pendiente' and creado_en < now() - interval '15 minutes'
    returning 1
  ) select count(*)::int from x;
$$;

-- Plan B: agrupa las comisiones pendientes del mes en una liquidación.
create function public.liquidar_mes(p_local uuid, p_periodo date) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_ini date := date_trunc('month', p_periodo)::date;
  v_id uuid;
begin
  insert into public.liquidaciones (local_id, periodo, productos, monto_cent)
  select p_local, v_ini, coalesce(sum(productos), 0), coalesce(sum(monto_cent), 0)
  from public.comisiones
  where local_id = p_local and estado = 'pendiente' and liquidacion_id is null
    and (creado_en at time zone 'America/Lima')::date >= v_ini
    and (creado_en at time zone 'America/Lima')::date < (v_ini + interval '1 month')::date
  on conflict (local_id, periodo) do update set productos = excluded.productos, monto_cent = excluded.monto_cent
  returning id into v_id;

  update public.comisiones set liquidacion_id = v_id
  where local_id = p_local and estado = 'pendiente' and liquidacion_id is null
    and (creado_en at time zone 'America/Lima')::date >= v_ini
    and (creado_en at time zone 'America/Lima')::date < (v_ini + interval '1 month')::date;
  return v_id;
end $$;

-- ---------------------------------------------------------------- permisos
revoke execute on function public.crear_pedido, public.cambiar_estado, public.confirmar_pago,
  public.registrar_rechazo, public.reembolsar_pedido, public.expirar_pedidos, public.liquidar_mes,
  public.local_atendiendo, public.hora_lima
  from public, anon, authenticated;

grant execute on function public.crear_pedido, public.cambiar_estado, public.local_atendiendo
  to authenticated;
grant execute on function public.confirmar_pago, public.registrar_rechazo, public.reembolsar_pedido,
  public.expirar_pedidos, public.liquidar_mes to service_role;
