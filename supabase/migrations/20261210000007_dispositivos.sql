-- ABBA-52 · Registrar el celular para notificaciones push.
-- El token de FCM es único por instalación. Si el mismo celular cambia de
-- usuario (nueva sesión anónima, otra cuenta), el token pasa al usuario actual.
-- Un upsert directo no puede hacerlo por RLS (la fila es de otro usuario),
-- por eso se hace con una función que solo toca la fila de ese token.
create or replace function public.registrar_dispositivo(p_token text, p_plataforma text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Inicia sesión para recibir avisos' using errcode = '42501';
  end if;
  if p_token is null or length(p_token) not between 20 and 4096 then
    raise exception 'Token inválido' using errcode = '22023';
  end if;
  if p_plataforma not in ('android', 'ios', 'web', 'windows', 'macos') then
    raise exception 'Plataforma inválida' using errcode = '22023';
  end if;

  insert into public.dispositivos (token, usuario_id, plataforma, actualizado)
  values (p_token, auth.uid(), p_plataforma, now())
  on conflict (token) do update
    set usuario_id = excluded.usuario_id,
        plataforma = excluded.plataforma,
        actualizado = now();
end;
$$;

revoke all on function public.registrar_dispositivo(text, text) from public, anon;
grant execute on function public.registrar_dispositivo(text, text) to authenticated;
