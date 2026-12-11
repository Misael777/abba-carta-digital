-- ABBA-38 · Tareas programadas con pg_cron (si la extensión está disponible).
-- En Supabase: Database → Extensions → pg_cron (se activa sola con esta migración).
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;

    -- Cada 5 min: cancelar pedidos sin pagar con más de 15 min.
    perform cron.schedule('abba-expirar-pedidos', '*/5 * * * *', 'select public.expirar_pedidos()');

    -- Día 1 de cada mes, 06:00 Lima (11:00 UTC): liquidación del mes anterior (Plan B).
    perform cron.schedule('abba-liquidacion-mensual', '0 11 1 * *',
      $q$select public.liquidar_mes(id, (now() - interval '1 month')::date) from public.locales$q$);
  else
    raise notice 'pg_cron no disponible: tareas programadas omitidas';
  end if;
end $$;
