-- ABBA-58 · Eliminar cuenta (requisito de Apple y Google) sin perder la contabilidad:
-- los pedidos se conservan pero se desvinculan del usuario.
alter table public.pedidos alter column cliente_id drop not null;
alter table public.pedidos drop constraint pedidos_cliente_id_fkey;
alter table public.pedidos
  add constraint pedidos_cliente_id_fkey foreign key (cliente_id) references auth.users on delete set null;
