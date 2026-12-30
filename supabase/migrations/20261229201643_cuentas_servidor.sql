-- Alta, inicio de sesión y códigos. Solo las llama la función "cuentas" (service_role), nunca la app.

create table privado.intentos (
  clave text primary key,
  cuantos integer not null default 1,
  desde timestamptz not null default now()
);
alter table privado.intentos enable row level security;
grant all on privado.intentos to service_role;

-- true si aún se puede intentar. Cuenta el intento.
create function public.srv_intento(p_clave text, p_maximo integer, p_minutos integer) returns boolean
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  delete from privado.intentos where desde < now() - interval '1 day';
  insert into privado.intentos as i (clave) values (p_clave)
  on conflict (clave) do update set
    cuantos = case when i.desde < now() - make_interval(mins => p_minutos) then 1 else i.cuantos + 1 end,
    desde = case when i.desde < now() - make_interval(mins => p_minutos) then now() else i.desde end
  returning cuantos into n;
  return n <= p_maximo;
end $$;

create function public.srv_olvidar_intentos(p_clave text) returns void language sql security definer set search_path = '' as
$$ delete from privado.intentos where clave = p_clave $$;

create function public.srv_buscar(p_identificador text) returns table (perfil_id uuid, estado public.estado_cuenta, correo_interno text)
language sql stable security definer set search_path = '' as $$
  select p.id, p.estado, u.email::text from public.perfiles p join auth.users u on u.id = p.auth_id
  where p.telefono = p_identificador or p.correo = p_identificador limit 1 $$;

create function public.srv_contacto_libre(p_telefono text, p_correo text, p_excepto uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select not exists (select 1 from public.perfiles
    where (telefono = p_telefono or correo = p_correo) and id is distinct from p_excepto) $$;

create function public.srv_crear_empresa(p_auth uuid, p_empresa text, p_sede jsonb, p_nombre text, p_apellidos text, p_telefono text, p_correo text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare e uuid; p uuid;
begin
  insert into public.empresas (nombre, pais, provincia, municipio, direccion, zona_horaria, moneda, unidades)
  values (trim(p_empresa), p_sede->>'pais', coalesce(p_sede->>'provincia', ''), coalesce(p_sede->>'municipio', ''),
    coalesce(p_sede->>'direccion', ''), p_sede->>'zonaHoraria', p_sede->>'moneda',
    case when p_sede->>'pais' = 'Estados Unidos' then 'mi · lb' else 'km · kg' end)
  returning id into e;
  insert into public.perfiles (auth_id, empresa_id, rol, estado, nombre, apellidos, telefono, correo)
  values (p_auth, e, 'propietario', 'activa', p_nombre, p_apellidos, p_telefono, p_correo) returning id into p;
  return p;
exception when unique_violation then raise exception 'contacto_usado';
end $$;

-- Comprueba un código; con p_consumir lo gasta.
create function privado.comprobar_codigo(p_codigo text, p_tipo text, p_consumir boolean) returns public.perfiles
language plpgsql security definer set search_path = '' as $$
declare c privado.codigos_acceso; p public.perfiles;
begin
  select * into c from privado.codigos_acceso where codigo = p_codigo and tipo = p_tipo for update;
  if c.id is null then raise exception 'codigo_no_existe'; end if;
  if c.usado then raise exception 'codigo_usado'; end if;
  if c.vence_en <= now() then raise exception 'codigo_vencido'; end if;
  select * into p from public.perfiles where id = c.perfil_id for update;
  if p.estado = 'inactiva' then raise exception 'cuenta_desactivada'; end if;
  if p_consumir then update privado.codigos_acceso set usado = true where id = c.id; end if;
  return p;
end $$;

create function public.srv_ver_codigo(p_codigo text, p_tipo text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles := privado.comprobar_codigo(p_codigo, p_tipo, false);
begin
  return (select jsonb_build_object('id', p.id, 'nombre', p.nombre_completo, 'telefono', p.telefono, 'correo', p.correo,
    'empresa', jsonb_build_object('id', e.id, 'nombre', e.nombre, 'pais', e.pais, 'provincia', e.provincia, 'municipio', e.municipio,
      'direccion', e.direccion, 'zona_horaria', e.zona_horaria, 'moneda', e.moneda))
    from public.empresas e where e.id = p.empresa_id);
end $$;

create function public.srv_activar(p_codigo text, p_auth uuid, p_telefono text, p_correo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles := privado.comprobar_codigo(p_codigo, 'activacion', true);
begin
  update public.perfiles set auth_id = p_auth, estado = 'activa', telefono = p_telefono, correo = p_correo where id = p.id;
  return p.id;
exception when unique_violation then raise exception 'contacto_usado';
end $$;

-- Gasta el código, cierra las sesiones abiertas y devuelve qué cuenta cambia de contraseña.
create function public.srv_restablecer(p_codigo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare p public.perfiles := privado.comprobar_codigo(p_codigo, 'restablecimiento', true);
begin
  delete from auth.sessions where user_id = p.auth_id;
  return p.auth_id;
end $$;

revoke execute on function public.srv_intento(text, integer, integer), public.srv_olvidar_intentos(text), public.srv_buscar(text),
  public.srv_contacto_libre(text, text, uuid), public.srv_crear_empresa(uuid, text, jsonb, text, text, text, text),
  public.srv_ver_codigo(text, text), public.srv_activar(text, uuid, text, text), public.srv_restablecer(text) from public, anon, authenticated;
grant execute on function public.srv_intento(text, integer, integer), public.srv_olvidar_intentos(text), public.srv_buscar(text),
  public.srv_contacto_libre(text, text, uuid), public.srv_crear_empresa(uuid, text, jsonb, text, text, text, text),
  public.srv_ver_codigo(text, text), public.srv_activar(text, uuid, text, text), public.srv_restablecer(text) to service_role;
revoke execute on function privado.comprobar_codigo(text, text, boolean) from public, anon, authenticated;

-- El Propietario ve en vivo cuándo un chofer activa su cuenta; el chofer, los cambios de la empresa.
alter publication supabase_realtime add table public.perfiles, public.empresas;