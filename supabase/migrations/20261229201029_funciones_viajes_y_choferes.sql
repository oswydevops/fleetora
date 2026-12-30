-- Reglas de negocio. La lógica está en "privado"; en "public" solo hay puertas de entrada.
-- Los errores llevan un código corto que la app traduce.

create function privado.notificar(p_para uuid, p_tipo text, p_datos jsonb, p_viaje uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.notificaciones (empresa_id, destinatario_id, tipo, datos, viaje_id)
  select empresa_id, id, p_tipo, p_datos, p_viaje from public.perfiles
  where id = p_para and estado = 'activa' and auth_id is distinct from (select auth.uid()) $$;

create function privado.registrar_evento(v public.viajes, p_actor public.perfiles, p_estado public.estado_viaje, p_nota text, p_cuando timestamptz)
returns void language sql security definer set search_path = '' as $$
  insert into public.viaje_eventos (empresa_id, viaje_id, estado, actor_id, actor_nombre, nota, ocurrido_en)
  values (v.empresa_id, v.id, p_estado, p_actor.id, p_actor.nombre_completo, coalesce(p_nota, ''),
    -- La hora puede venir de un teléfono sin conexión: ni futura ni de hace más de una semana.
    greatest(least(coalesce(p_cuando, now()), now()), now() - interval '7 days')) $$;

-- Código TRP-0001 correlativo por empresa y primer evento del historial.
create function privado.antes_de_crear_viaje() returns trigger language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  update public.empresas set ultimo_viaje = ultimo_viaje + 1 where id = new.empresa_id returning ultimo_viaje into n;
  new.codigo := 'TRP-' || lpad(n::text, greatest(4, length(n::text)), '0');
  return new;
end $$;
create trigger antes_de_crear before insert on public.viajes for each row execute function privado.antes_de_crear_viaje();

create function privado.despues_de_crear_viaje() returns trigger language plpgsql security definer set search_path = '' as $$
declare yo public.perfiles;
begin
  select * into yo from public.perfiles where auth_id = (select auth.uid());
  perform privado.registrar_evento(new, yo, new.estado, '', now());
  return null;
end $$;
create trigger despues_de_crear after insert on public.viajes for each row execute function privado.despues_de_crear_viaje();

-- Si cambian los datos de un viaje ya asignado, se avisa a su chofer.
create function privado.viaje_editado() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.chofer_id is not null and new.estado in ('asignado', 'aceptado', 'enCurso', 'llegada')
    and (new.origen, new.destino, new.salida, new.llegada_estimada, new.mercancia, new.peso, new.unidad, new.observaciones, new.cliente_id)
      is distinct from (old.origen, old.destino, old.salida, old.llegada_estimada, old.mercancia, old.peso, old.unidad, old.observaciones, old.cliente_id)
  then perform privado.notificar(new.chofer_id, 'viajeCambiado', jsonb_build_object('codigo', new.codigo), new.id);
  end if;
  return null;
end $$;
create trigger al_editar after update of cliente_id, origen, destino, salida, llegada_estimada, mercancia, peso, unidad, observaciones
  on public.viajes for each row execute function privado.viaje_editado();

create function privado.incidencia_creada() returns trigger language plpgsql security definer set search_path = '' as $$
declare dueno uuid; cod text;
begin
  select id into dueno from public.perfiles where empresa_id = new.empresa_id and rol = 'propietario';
  select codigo into cod from public.viajes where id = new.viaje_id;
  perform privado.notificar(dueno, 'incidencia', jsonb_build_object('codigo', cod, 'tipo', new.tipo, 'incidencia', new.id), new.viaje_id);
  return null;
end $$;
create trigger al_crear after insert on public.incidencias for each row execute function privado.incidencia_creada();

-- El chofer no puede cambiar su licencia ni su camión habitual; cambiar el correo obliga a confirmarlo de nuevo.
create function privado.antes_de_editar_perfil() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is not null and privado.empresa_propia() is distinct from new.empresa_id
    and (new.licencia, new.categoria, new.vencimiento, new.camion_habitual_id)
      is distinct from (old.licencia, old.categoria, old.vencimiento, old.camion_habitual_id)
  then raise exception 'no_autorizado' using errcode = '42501';
  end if;
  if new.correo is distinct from old.correo then new.correo_confirmado := false; end if;
  return new;
end $$;
create trigger antes_de_editar before update on public.perfiles for each row execute function privado.antes_de_editar_perfil();

-- Un camión que va en ruta no se cambia de estado a mano.
create function privado.antes_de_editar_camion() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if current_setting('fleetora.interno', true) is distinct from 'si' and new.estado is distinct from old.estado
    and (new.estado = 'enViaje' or exists (select 1 from public.viajes where camion_id = new.id and estado in ('enCurso', 'llegada')))
  then raise exception 'camion_en_viaje' using errcode = 'P0001';
  end if;
  return new;
end $$;
create trigger antes_de_editar before update of estado on public.camiones for each row execute function privado.antes_de_editar_camion();

create function privado.marcar_camion(p_camion uuid, p_estado public.estado_camion) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform set_config('fleetora.interno', 'si', true);
  update public.camiones set estado = p_estado where id = p_camion;
  perform set_config('fleetora.interno', '', true);
end $$;

-- ------------------------------------------------ Asignar (Propietario)
create function privado.asignar_viaje(p_viaje uuid, p_chofer uuid, p_camion uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare yo public.perfiles; v public.viajes; ch public.perfiles; ca public.camiones; en_ruta boolean; nuevo public.estado_viaje;
begin
  select * into yo from public.perfiles where auth_id = (select auth.uid()) and estado = 'activa' and rol = 'propietario';
  if yo.id is null then raise exception 'no_autorizado' using errcode = '42501'; end if;
  select * into v from public.viajes where id = p_viaje and empresa_id = yo.empresa_id for update;
  if v.id is null then raise exception 'viaje_no_encontrado'; end if;
  if v.estado not in ('pendiente', 'asignado', 'aceptado', 'enCurso', 'llegada') then raise exception 'estado_no_valido'; end if;
  if v.chofer_id = p_chofer and v.camion_id = p_camion then return; end if;
  select * into ch from public.perfiles where id = p_chofer and empresa_id = yo.empresa_id and rol = 'chofer' and estado = 'activa';
  if ch.id is null then raise exception 'chofer_no_disponible'; end if;
  select * into ca from public.camiones where id = p_camion and empresa_id = yo.empresa_id for update;
  if ca.id is null or (ca.id is distinct from v.camion_id and ca.estado <> 'disponible') then raise exception 'camion_no_disponible'; end if;

  en_ruta := v.estado in ('enCurso', 'llegada');
  nuevo := case when en_ruta then v.estado else 'asignado'::public.estado_viaje end;
  begin
    update public.viajes set chofer_id = ch.id, camion_id = ca.id, estado = nuevo where id = v.id;
  exception when unique_violation then raise exception 'chofer_ocupado';
  end;
  if en_ruta and ca.id is distinct from v.camion_id then
    perform privado.marcar_camion(v.camion_id, 'disponible');
    perform privado.marcar_camion(ca.id, 'enViaje');
  end if;
  perform privado.registrar_evento(v, yo, nuevo, ch.nombre_completo || ' · ' || ca.matricula, now());
  if v.chofer_id is distinct from ch.id then
    perform privado.notificar(v.chofer_id, 'viajeRetirado', jsonb_build_object('codigo', v.codigo), null);
  end if;
  perform privado.notificar(ch.id, 'viajeAsignado',
    jsonb_build_object('codigo', v.codigo, 'origen', v.origen, 'destino', v.destino, 'camion', ca.matricula), v.id);
end $$;

-- ------------------------------------------------ Resto de cambios de estado
-- Chofer: aceptar, rechazar, iniciar, llegar, entregar. Propietario: cerrar, cancelar.
-- Repetir una acción ya hecha no falla: el teléfono puede reenviarla al recuperar la señal.
create function privado.accion_viaje(p_viaje uuid, p_accion text, p_nota text, p_cuando timestamptz) returns void
language plpgsql security definer set search_path = '' as $$
declare yo public.perfiles; v public.viajes; dueno uuid; desde public.estado_viaje[]; nuevo public.estado_viaje;
begin
  select * into yo from public.perfiles where auth_id = (select auth.uid()) and estado = 'activa';
  if yo.id is null then raise exception 'no_autorizado' using errcode = '42501'; end if;
  if (yo.rol = 'propietario') is distinct from (p_accion in ('cerrar', 'cancelar')) then
    raise exception 'no_autorizado' using errcode = '42501';
  end if;
  select * into v from public.viajes where id = p_viaje and empresa_id = yo.empresa_id
    and (yo.rol = 'propietario' or chofer_id = yo.id) for update;
  if v.id is null then raise exception 'viaje_no_encontrado'; end if;

  case p_accion
    when 'aceptar' then desde := '{asignado}'; nuevo := 'aceptado';
    when 'rechazar' then desde := '{asignado}'; nuevo := 'pendiente';
    when 'iniciar' then desde := '{aceptado}'; nuevo := 'enCurso';
    when 'llegar' then desde := '{enCurso}'; nuevo := 'llegada';
    when 'entregar' then desde := '{llegada}'; nuevo := 'entregado';
    when 'cerrar' then desde := '{entregado}'; nuevo := 'completado';
    when 'cancelar' then desde := '{pendiente,asignado,aceptado,enCurso,llegada}'; nuevo := 'cancelado';
    else raise exception 'accion_no_valida';
  end case;
  if v.estado = nuevo then return; end if;
  if not v.estado = any (desde) then raise exception 'estado_no_valido'; end if;
  if p_accion in ('rechazar', 'cancelar') and coalesce(trim(p_nota), '') = '' then raise exception 'falta_motivo'; end if;

  if p_accion = 'iniciar' and not exists (select 1 from public.camiones where id = v.camion_id and estado = 'disponible') then
    raise exception 'camion_no_disponible';
  end if;
  begin
    update public.viajes set estado = nuevo,
      chofer_id = case when p_accion in ('rechazar', 'cancelar') then null else chofer_id end,
      camion_id = case when p_accion in ('rechazar', 'cancelar') then null else camion_id end
    where id = v.id;
  exception when unique_violation then raise exception 'chofer_ocupado';
  end;
  if p_accion = 'iniciar' then perform privado.marcar_camion(v.camion_id, 'enViaje');
  elsif p_accion = 'entregar' or (p_accion = 'cancelar' and v.estado in ('enCurso', 'llegada')) then
    perform privado.marcar_camion(v.camion_id, 'disponible');
  end if;
  perform privado.registrar_evento(v, yo, nuevo, case when p_accion = 'rechazar' then 'Rechazado: ' else '' end || coalesce(p_nota, ''), p_cuando);

  if yo.rol = 'propietario' then
    if p_accion = 'cancelar' then
      perform privado.notificar(v.chofer_id, 'viajeCancelado', jsonb_build_object('codigo', v.codigo, 'motivo', p_nota), null);
    end if;
  else
    select id into dueno from public.perfiles where empresa_id = v.empresa_id and rol = 'propietario';
    perform privado.notificar(dueno, case p_accion when 'aceptar' then 'viajeAceptado' when 'rechazar' then 'viajeRechazado'
      when 'iniciar' then 'viajeIniciado' when 'llegar' then 'viajeLlegada' else 'viajeEntregado' end,
      jsonb_build_object('codigo', v.codigo, 'chofer', yo.nombre_completo, 'nota', coalesce(p_nota, '')), v.id);
  end if;
end $$;

-- ------------------------------------------------ Choferes y códigos (Propietario)
create function privado.exigir_propietario() returns uuid language plpgsql stable security definer set search_path = '' as $$
declare e uuid := privado.empresa_propia();
begin
  if e is null then raise exception 'no_autorizado' using errcode = '42501'; end if;
  return e;
end $$;

create function privado.crear_chofer(p_nombre text, p_apellidos text, p_telefono text, p_correo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare e uuid := privado.exigir_propietario(); nuevo uuid;
begin
  insert into public.perfiles (empresa_id, rol, nombre, apellidos, telefono, correo)
  values (e, 'chofer', trim(p_nombre), coalesce(trim(p_apellidos), ''), nullif(trim(p_telefono), ''), nullif(lower(trim(p_correo)), ''))
  returning id into nuevo;
  return nuevo;
exception when unique_violation then raise exception 'contacto_usado';
end $$;

-- 6 caracteres sin los que se confunden (0, O, 1, I, L). Anula los códigos anteriores.
create function privado.generar_codigo(p_perfil uuid, p_tipo text) returns table (codigo text, vence_en timestamptz)
language plpgsql security definer set search_path = '' as $$
declare e uuid := privado.exigir_propietario(); p public.perfiles; c text; b integer; vence timestamptz;
  alfabeto constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
begin
  select * into p from public.perfiles x where x.id = p_perfil and x.empresa_id = e and x.rol = 'chofer' for update;
  if p.id is null then raise exception 'chofer_no_encontrado'; end if;
  if p_tipo not in ('activacion', 'restablecimiento')
    or p.estado <> (case p_tipo when 'activacion' then 'pendiente' else 'activa' end)::public.estado_cuenta
  then raise exception 'estado_no_valido'; end if;
  update privado.codigos_acceso x set usado = true where x.perfil_id = p.id and x.tipo = p_tipo and not x.usado;
  vence := now() + case p_tipo when 'activacion' then interval '7 days' else interval '24 hours' end;
  loop
    c := '';
    while length(c) < 6 loop
      b := get_byte(extensions.gen_random_bytes(1), 0);
      if b < 248 then c := c || substr(alfabeto, b % 31 + 1, 1); end if;
    end loop;
    begin
      insert into privado.codigos_acceso (perfil_id, codigo, tipo, vence_en) values (p.id, c, p_tipo, vence);
      exit;
    exception when unique_violation then null; -- repetido: se prueba con otro
    end;
  end loop;
  return query select c, vence;
end $$;

create function privado.codigo_vigente(p_perfil uuid) returns table (codigo text, vence_en timestamptz)
language sql stable security definer set search_path = '' as $$
  select c.codigo, c.vence_en from privado.codigos_acceso c join public.perfiles p on p.id = c.perfil_id
  where p.id = p_perfil and p.empresa_id = privado.empresa_propia() and c.tipo = 'activacion' and not c.usado and c.vence_en > now()
  order by c.creado_en desc limit 1 $$;

create function privado.activar_chofer(p_perfil uuid, p_activo boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare e uuid := privado.exigir_propietario(); a uuid; encontrado uuid;
begin
  update public.perfiles set estado = case when not p_activo then 'inactiva' when auth_id is null then 'pendiente' else 'activa' end::public.estado_cuenta
  where id = p_perfil and empresa_id = e and rol = 'chofer' returning id, auth_id into encontrado, a;
  if encontrado is null then raise exception 'chofer_no_encontrado'; end if;
  if not p_activo then
    delete from auth.sessions where user_id = a; -- cierra la sesión en todos sus teléfonos
    delete from public.dispositivos where perfil_id = p_perfil;
  end if;
end $$;

-- El mismo teléfono puede pasar de una cuenta a otra: el token cambia de dueño.
create function privado.registrar_dispositivo(p_token text, p_plataforma text) returns void
language plpgsql security definer set search_path = '' as $$
declare yo uuid := privado.mi_perfil();
begin
  if yo is null then raise exception 'no_autorizado' using errcode = '42501'; end if;
  insert into public.dispositivos (perfil_id, token, plataforma) values (yo, p_token, p_plataforma)
  on conflict (token) do update set perfil_id = yo, plataforma = excluded.plataforma, actualizado_en = now();
end $$;

grant execute on function privado.asignar_viaje(uuid, uuid, uuid), privado.accion_viaje(uuid, text, text, timestamptz),
  privado.crear_chofer(text, text, text, text), privado.generar_codigo(uuid, text), privado.codigo_vigente(uuid),
  privado.activar_chofer(uuid, boolean), privado.registrar_dispositivo(text, text) to authenticated;

-- ------------------------------------------------ Lo que llama la app
create function public.asignar_viaje(viaje uuid, chofer uuid, camion uuid) returns void language sql set search_path = '' as
$$ select privado.asignar_viaje(viaje, chofer, camion) $$;
create function public.accion_viaje(viaje uuid, accion text, nota text default '', cuando timestamptz default null) returns void language sql set search_path = '' as
$$ select privado.accion_viaje(viaje, accion, nota, cuando) $$;
create function public.crear_chofer(nombre text, apellidos text default '', telefono text default null, correo text default null) returns uuid language sql set search_path = '' as
$$ select privado.crear_chofer(nombre, apellidos, telefono, correo) $$;
create function public.generar_codigo(perfil uuid, tipo text) returns table (codigo text, vence_en timestamptz) language sql set search_path = '' as
$$ select * from privado.generar_codigo(perfil, tipo) $$;
create function public.codigo_vigente(perfil uuid) returns table (codigo text, vence_en timestamptz) language sql stable set search_path = '' as
$$ select * from privado.codigo_vigente(perfil) $$;
create function public.desactivar_chofer(perfil uuid) returns void language sql set search_path = '' as $$ select privado.activar_chofer(perfil, false) $$;
create function public.reactivar_chofer(perfil uuid) returns void language sql set search_path = '' as $$ select privado.activar_chofer(perfil, true) $$;
create function public.registrar_dispositivo(token text, plataforma text) returns void language sql set search_path = '' as
$$ select privado.registrar_dispositivo(token, plataforma) $$;
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;