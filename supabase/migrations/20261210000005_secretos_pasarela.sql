-- Credenciales de la pasarela de cada local, cifradas en Supabase Vault.
-- Solo las Edge Functions (service_role) pueden guardarlas o leerlas.

create function public.guardar_secreto_pasarela(
  p_local uuid, p_pasarela public.pasarela_t, p_cuenta text, p_secreto text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_actual uuid;
begin
  select pasarela_secreto into v_actual from public.locales where id = p_local;
  if v_actual is null then
    v_actual := vault.create_secret(p_secreto, 'pasarela-' || p_local::text);
  else
    perform vault.update_secret(v_actual, p_secreto);
  end if;
  update public.locales
  set pasarela = p_pasarela, pasarela_cuenta = p_cuenta, pasarela_secreto = v_actual
  where id = p_local;
end $$;

create function public.secreto_pasarela(p_local uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  v text;
begin
  select s.decrypted_secret into v
  from public.locales l join vault.decrypted_secrets s on s.id = l.pasarela_secreto
  where l.id = p_local;
  return v;
end $$;

-- Estado de la conexión para el panel admin (sin revelar el secreto).
create function public.estado_pasarela(p_local uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('pasarela', pasarela, 'cuenta', pasarela_cuenta,
                            'conectada', pasarela_secreto is not null)
  from public.locales where id = p_local and (public.es_admin_de(p_local) or public.es_plataforma())
$$;

revoke execute on function public.guardar_secreto_pasarela, public.secreto_pasarela, public.estado_pasarela
  from public, anon, authenticated;
grant execute on function public.guardar_secreto_pasarela, public.secreto_pasarela to service_role;
grant execute on function public.estado_pasarela to authenticated;
