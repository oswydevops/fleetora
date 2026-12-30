-- Push: cada aviso nuevo despierta a la función "avisos", que toma los pendientes y los manda por Firebase.
-- La llamada no lleva datos ni claves: quien llame a la función solo consigue que salga lo que ya tenía que salir.
create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron;

-- Estado del envío, aparte de "notificaciones" para que los teléfonos no se sincronicen por cada push.
create table privado.envios (
  aviso_id uuid primary key references public.notificaciones(id) on delete cascade,
  creado_en timestamptz not null default now(),
  tomado_en timestamptz,
  enviado_en timestamptz,
  intentos smallint not null default 0
);
alter table privado.envios enable row level security;
create index on privado.envios (creado_en) where enviado_en is null;

-- Cada teléfono queda atado a la sesión con la que se registró: al cerrarla (o cambiar la contraseña) deja de recibir.
alter table public.dispositivos add column sesion_id uuid;

create or replace function privado.registrar_dispositivo(p_token text, p_plataforma text) returns void
language plpgsql security definer set search_path = '' as $$
declare yo uuid := privado.mi_perfil(); s uuid := ((select auth.jwt()) ->> 'session_id')::uuid;
begin
  if yo is null then raise exception 'no_autorizado' using errcode = '42501'; end if;
  if length(p_token) not between 20 and 4096 then raise exception 'datos_no_validos'; end if;
  delete from public.dispositivos d where d.perfil_id = yo and d.token <> p_token
    and (d.sesion_id = s or not exists (select 1 from auth.sessions x where x.id = d.sesion_id));
  insert into public.dispositivos (perfil_id, token, plataforma, sesion_id) values (yo, p_token, p_plataforma, s)
  on conflict (token) do update set perfil_id = yo, plataforma = excluded.plataforma, sesion_id = s, actualizado_en = now();
end $$;

create function privado.despertar_avisos() returns void language plpgsql security definer set search_path = '' as $$
begin
  -- Pendientes: de las últimas 6 horas, hasta 5 intentos, y no tomados hace menos de 2 minutos.
  if exists (select 1 from privado.envios where enviado_en is null and creado_en > now() - interval '6 hours'
    and intentos < 5 and (tomado_en is null or tomado_en < now() - interval '2 minutes')) then
    perform net.http_post(url := 'https://dwytvietzbedubiltzch.supabase.co/functions/v1/avisos', body := '{}'::jsonb,
      headers := '{"Content-Type": "application/json", "apikey": "sb_publishable_iDWSNx6X9ugY-BjPJYj5-A_v0ddp7HQ"}'::jsonb,
      timeout_milliseconds := 20000);
  end if;
exception when others then
  raise warning 'avisos: %', sqlerrm; -- un fallo del push nunca debe impedir guardar un viaje
end $$;

create function privado.al_notificar() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into privado.envios (aviso_id) select id from nuevas;
  perform privado.despertar_avisos();
  return null;
end $$;
create trigger al_notificar after insert on public.notificaciones referencing new table as nuevas for each statement execute function privado.al_notificar();

-- Para la función "avisos": toma los pendientes y dice a qué teléfonos van.
create function public.srv_tomar_avisos() returns table (id uuid, tipo text, codigo text, viaje_id uuid, idioma text, telefonos text[])
language sql security definer set search_path = '' as $$
  with elegidos as (
    -- Al bloquear se vuelven a mirar las condiciones: dos llamadas a la vez no toman lo mismo.
    select e.aviso_id as id from privado.envios e where e.enviado_en is null and e.creado_en > now() - interval '6 hours'
      and e.intentos < 5 and (e.tomado_en is null or e.tomado_en < now() - interval '2 minutes')
    order by e.creado_en limit 50 for update skip locked
  ), destinos as (
    select n.id, n.tipo, n.datos ->> 'codigo' as codigo, n.viaje_id, p.idioma, array_agg(d.token) as telefonos
    from elegidos e join public.notificaciones n on n.id = e.id
      join public.perfiles p on p.id = n.destinatario_id and p.estado = 'activa' and p.notificaciones
      join public.dispositivos d on d.perfil_id = p.id
      join auth.sessions s on s.id = d.sesion_id
    where n.leida_en is null
    group by n.id, p.idioma
  ), tomados as (
    -- Sin ningún teléfono al que mandarlo, queda resuelto.
    update privado.envios v set tomado_en = now(), intentos = v.intentos + 1,
      enviado_en = case when exists (select 1 from destinos x where x.id = v.aviso_id) then null else now() end
    from elegidos e where v.aviso_id = e.id
  )
  select d.id, d.tipo, d.codigo, d.viaje_id, d.idioma, d.telefonos from destinos d $$;

create function public.srv_avisos_enviados(p_ids uuid[], p_muertos text[]) returns void
language sql security definer set search_path = '' as $$
  update privado.envios set enviado_en = now() where aviso_id = any (p_ids);
  delete from public.dispositivos where token = any (p_muertos) $$;

-- Todo lo visto hasta ese momento queda leído (con los permisos de quien llama).
create function public.leer_avisos(hasta timestamptz) returns void language sql set search_path = '' as $$
  update public.notificaciones set leida_en = now()
  where leida_en is null and creado_en <= hasta and destinatario_id = (select privado.mi_perfil()) $$;

revoke all on privado.envios from public, anon, authenticated;
revoke execute on function privado.despertar_avisos(), privado.al_notificar() from public, anon, authenticated;
revoke execute on function public.srv_tomar_avisos(), public.srv_avisos_enviados(uuid[], text[]) from public, anon, authenticated;
grant execute on function public.srv_tomar_avisos(), public.srv_avisos_enviados(uuid[], text[]) to service_role;
revoke execute on function public.leer_avisos(timestamptz) from public, anon;
grant execute on function public.leer_avisos(timestamptz) to authenticated;

select cron.schedule('reintentar-avisos', '*/5 * * * *', 'select privado.despertar_avisos()');
select cron.schedule('borrar-avisos-viejos', '17 6 * * *', $$delete from public.notificaciones where creado_en < now() - interval '90 days'$$);
