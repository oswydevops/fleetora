-- Códigos que viajan por correo: confirmar el correo y recuperar la contraseña.
-- Los pide la función "cuentas" (service_role), que es quien envía el correo.

alter table privado.codigos_acceso drop constraint codigos_acceso_tipo_check;
alter table privado.codigos_acceso add constraint codigos_acceso_tipo_check check (tipo in ('activacion', 'restablecimiento', 'correo'));
-- Dirección a la que se envió: si la cuenta cambia de correo, el código deja de valer. Null = lo dio la empresa.
alter table privado.codigos_acceso add column correo text;

-- 6 caracteres sin los que se confunden (0, O, 1, I, L).
create function privado.nuevo_codigo(p_perfil uuid, p_tipo text, p_vence timestamptz, p_correo text) returns text
language plpgsql security definer set search_path = '' as $$
declare c text; b integer; alfabeto constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
begin
  loop
    c := '';
    while length(c) < 6 loop
      b := get_byte(extensions.gen_random_bytes(1), 0);
      if b < 248 then c := c || substr(alfabeto, b % 31 + 1, 1); end if;
    end loop;
    begin
      insert into privado.codigos_acceso (perfil_id, codigo, tipo, vence_en, correo) values (p_perfil, c, p_tipo, p_vence, p_correo);
      return c;
    exception when unique_violation then null; -- repetido: se prueba con otro
    end;
  end loop;
end $$;

create or replace function privado.generar_codigo(p_perfil uuid, p_tipo text) returns table (codigo text, vence_en timestamptz)
language plpgsql security definer set search_path = '' as $$
declare e uuid := privado.exigir_propietario(); p public.perfiles; vence timestamptz;
begin
  select * into p from public.perfiles x where x.id = p_perfil and x.empresa_id = e and x.rol = 'chofer' for update;
  if p.id is null then raise exception 'chofer_no_encontrado'; end if;
  if p_tipo not in ('activacion', 'restablecimiento')
    or p.estado <> (case p_tipo when 'activacion' then 'pendiente' else 'activa' end)::public.estado_cuenta
  then raise exception 'estado_no_valido'; end if;
  -- Anula los que dio antes la empresa.
  update privado.codigos_acceso x set usado = true where x.perfil_id = p.id and x.tipo = p_tipo and not x.usado and x.correo is null;
  vence := now() + case p_tipo when 'activacion' then interval '7 days' else interval '24 hours' end;
  return query select privado.nuevo_codigo(p.id, p_tipo, vence, null), vence;
end $$;

create or replace function privado.comprobar_codigo(p_codigo text, p_tipo text, p_consumir boolean) returns public.perfiles
language plpgsql security definer set search_path = '' as $$
declare c privado.codigos_acceso; p public.perfiles;
begin
  select * into c from privado.codigos_acceso where codigo = p_codigo and tipo = p_tipo for update;
  if c.id is null then raise exception 'codigo_no_existe'; end if;
  if c.usado then raise exception 'codigo_usado'; end if;
  if c.vence_en <= now() then raise exception 'codigo_vencido'; end if;
  select * into p from public.perfiles where id = c.perfil_id for update;
  if p.estado = 'inactiva' then raise exception 'cuenta_desactivada'; end if;
  if c.correo is not null and c.correo is distinct from p.correo then raise exception 'codigo_vencido'; end if;
  -- Al gastar uno se anulan todos los de su tipo.
  if p_consumir then update privado.codigos_acceso set usado = true where perfil_id = p.id and tipo = p_tipo; end if;
  return p;
end $$;

-- Recuperar la contraseña: solo con un correo confirmado, para que una dirección mal escrita no dé acceso a otro.
-- No anula el código que haya dado la empresa: pedir correos no puede estorbar a nadie.
create function public.srv_pedir_restablecimiento(p_correo text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles;
begin
  select * into p from public.perfiles where correo = p_correo and correo_confirmado and estado = 'activa' and auth_id is not null;
  if p.id is null then return null; end if;
  return jsonb_build_object('nombre', p.nombre, 'idioma', p.idioma, 'correo', p.correo,
    'codigo', privado.nuevo_codigo(p.id, 'restablecimiento', now() + interval '1 hour', p.correo));
end $$;

create function public.srv_pedir_confirmacion(p_auth uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles;
begin
  select * into p from public.perfiles where auth_id = p_auth and estado = 'activa';
  if p.id is null then raise exception 'no_autorizado'; end if;
  if p.correo is null then raise exception 'sin_correo'; end if;
  if p.correo_confirmado then raise exception 'correo_ya_confirmado'; end if;
  return jsonb_build_object('nombre', p.nombre, 'idioma', p.idioma, 'correo', p.correo,
    'codigo', privado.nuevo_codigo(p.id, 'correo', now() + interval '1 hour', p.correo));
end $$;

create function public.srv_confirmar_correo(p_auth uuid, p_codigo text) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles;
begin
  if not exists (select 1 from privado.codigos_acceso c join public.perfiles x on x.id = c.perfil_id
    where c.codigo = p_codigo and c.tipo = 'correo' and x.auth_id = p_auth) then raise exception 'codigo_no_existe'; end if;
  p := privado.comprobar_codigo(p_codigo, 'correo', true);
  update public.perfiles set correo_confirmado = true where id = p.id;
end $$;

-- El código vigente que dio la empresa a un chofer suyo, para enviárselo por correo.
create function public.srv_codigo_para_enviar(p_auth uuid, p_perfil uuid, p_tipo text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare yo public.perfiles; p public.perfiles; c privado.codigos_acceso; e public.empresas;
begin
  select * into yo from public.perfiles where auth_id = p_auth and estado = 'activa' and rol = 'propietario';
  if yo.id is null then raise exception 'no_autorizado'; end if;
  select * into p from public.perfiles where id = p_perfil and empresa_id = yo.empresa_id and rol = 'chofer';
  if p.id is null then raise exception 'chofer_no_encontrado'; end if;
  if p.correo is null then raise exception 'sin_correo'; end if;
  -- Evita que una cuenta cualquiera use Fleetora para escribir a desconocidos.
  if not yo.correo_confirmado then raise exception 'confirma_tu_correo'; end if;
  select * into c from privado.codigos_acceso x where x.perfil_id = p.id and x.tipo = p_tipo and x.correo is null
    and p_tipo in ('activacion', 'restablecimiento') and not x.usado and x.vence_en > now() order by x.creado_en desc limit 1;
  if c.id is null then raise exception 'codigo_vencido'; end if;
  select * into e from public.empresas where id = yo.empresa_id;
  -- El chofer nuevo aún no ha elegido idioma: se usa el de quien lo invita.
  return jsonb_build_object('nombre', p.nombre, 'correo', p.correo, 'codigo', c.codigo, 'empresa', e.nombre,
    'empresa_id', e.id, 'idioma', case when p.auth_id is null then yo.idioma else p.idioma end);
end $$;

-- A quién avisar de que su contraseña cambió. Null si no tiene un correo confirmado.
create function public.srv_a_quien_avisar(p_auth uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('nombre', nombre, 'idioma', idioma, 'correo', correo) from public.perfiles
  where auth_id = p_auth and correo_confirmado $$;

revoke execute on function public.srv_pedir_restablecimiento(text), public.srv_pedir_confirmacion(uuid), public.srv_confirmar_correo(uuid, text),
  public.srv_codigo_para_enviar(uuid, uuid, text), public.srv_a_quien_avisar(uuid) from public, anon, authenticated;
grant execute on function public.srv_pedir_restablecimiento(text), public.srv_pedir_confirmacion(uuid), public.srv_confirmar_correo(uuid, text),
  public.srv_codigo_para_enviar(uuid, uuid, text), public.srv_a_quien_avisar(uuid) to service_role;
revoke execute on function privado.nuevo_codigo(uuid, text, timestamptz, text) from public, anon, authenticated;
