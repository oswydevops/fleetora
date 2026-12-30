-- Fleetora: tablas y permisos. Los nombres de los estados son los de los enum de Dart.
create schema privado;
revoke all on schema privado from public;
grant usage on schema privado to authenticated, service_role;
alter default privileges in schema privado revoke execute on functions from public;
-- En public nada queda abierto por defecto: cada permiso se concede a mano.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;

create type public.rol as enum ('propietario', 'chofer');
create type public.estado_cuenta as enum ('pendiente', 'activa', 'inactiva');
create type public.estado_viaje as enum ('pendiente', 'asignado', 'aceptado', 'enCurso', 'llegada', 'entregado', 'completado', 'cancelado');
create type public.estado_camion as enum ('disponible', 'enViaje', 'mantenimiento', 'fueraServicio');
create type public.estado_incidencia as enum ('abierta', 'revisada', 'resuelta');

create table public.empresas (
  id uuid primary key default gen_random_uuid(),
  nombre text not null check (length(trim(nombre)) between 1 and 120),
  pais text not null check (pais in ('Cuba', 'Canadá', 'Estados Unidos', 'México')),
  provincia text not null default '',
  municipio text not null default '',
  direccion text not null default '',
  zona_horaria text not null,
  moneda text not null check (moneda ~ '^[A-Z]{3}$'),
  unidades text not null default 'km · kg' check (unidades in ('km · kg', 'mi · lb')),
  ultimo_viaje integer not null default 0,
  creado_en timestamptz not null default now()
);

create table public.camiones (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  matricula text not null check (length(trim(matricula)) between 1 and 20),
  marca text not null default '',
  modelo text not null default '',
  anio integer not null default 0,
  tipo text not null default '',
  capacidad numeric(12,2) not null default 0 check (capacidad >= 0),
  unidad text not null default 't',
  estado public.estado_camion not null default 'disponible',
  kilometraje integer not null default 0 check (kilometraje >= 0),
  creado_en timestamptz not null default now(),
  unique (empresa_id, id),
  unique (empresa_id, matricula)
);

-- Personas. auth_id queda vacío hasta que el chofer activa su cuenta.
create table public.perfiles (
  id uuid primary key default gen_random_uuid(),
  auth_id uuid unique references auth.users(id) on delete set null,
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  rol public.rol not null,
  estado public.estado_cuenta not null default 'pendiente',
  nombre text not null check (length(trim(nombre)) between 1 and 80),
  apellidos text not null default '' check (length(apellidos) <= 120),
  nombre_completo text not null generated always as (trim(nombre || ' ' || apellidos)) stored,
  telefono text unique check (telefono ~ '^\+?[0-9]{7,15}$'),
  correo text unique check (correo = lower(correo) and correo ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  correo_confirmado boolean not null default false,
  documento text not null default '' check (length(documento) <= 30),
  dom_provincia text not null default '',
  dom_municipio text not null default '',
  dom_direccion text not null default '',
  licencia text not null default '',
  categoria text not null default 'C',
  vencimiento date,
  camion_habitual_id uuid,
  foto_ruta text,
  idioma text not null default 'es' check (idioma in ('es', 'en', 'fr')),
  notificaciones boolean not null default true,
  creado_en timestamptz not null default now(),
  unique (empresa_id, id),
  check (telefono is not null or correo is not null),
  foreign key (empresa_id, camion_habitual_id) references public.camiones(empresa_id, id) on delete set null (camion_habitual_id)
);
create unique index un_propietario_por_empresa on public.perfiles (empresa_id) where rol = 'propietario';
create index on public.perfiles (empresa_id, camion_habitual_id);

create table public.clientes (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  nombre text not null check (length(trim(nombre)) between 1 and 120),
  es_empresa boolean not null default true,
  telefono text not null default '',
  correo text not null default '',
  direccion text not null default '',
  creado_en timestamptz not null default now(),
  unique (empresa_id, id)
);

create table public.viajes (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  codigo text not null,
  cliente_id uuid not null,
  origen text not null,
  destino text not null,
  tipo text not null default 'Carga general',
  salida timestamptz,
  llegada_estimada timestamptz,
  mercancia text not null default '',
  peso numeric(12,2) not null default 0 check (peso >= 0),
  unidad text not null default 't',
  observaciones text not null default '',
  estado public.estado_viaje not null default 'pendiente',
  chofer_id uuid,
  camion_id uuid,
  archivado boolean not null default false,
  creado_en timestamptz not null default now(),
  unique (empresa_id, id),
  unique (empresa_id, codigo),
  check (llegada_estimada > salida),
  foreign key (empresa_id, cliente_id) references public.clientes(empresa_id, id),
  foreign key (empresa_id, chofer_id) references public.perfiles(empresa_id, id),
  foreign key (empresa_id, camion_id) references public.camiones(empresa_id, id)
);
create index on public.viajes (empresa_id, creado_en desc);
create index on public.viajes (empresa_id, cliente_id);
create index on public.viajes (empresa_id, chofer_id);
create index on public.viajes (empresa_id, camion_id);
create index on public.viajes (chofer_id);
-- Un chofer y un camión solo pueden estar en un viaje en marcha a la vez.
create unique index un_viaje_activo_por_chofer on public.viajes (chofer_id) where estado in ('enCurso', 'llegada');
create unique index un_viaje_activo_por_camion on public.viajes (camion_id) where estado in ('enCurso', 'llegada');

-- El precio va aparte porque el chofer no lo ve.
create table public.viajes_precio (
  viaje_id uuid primary key,
  empresa_id uuid not null,
  precio numeric(14,2) not null default 0 check (precio >= 0),
  moneda text not null check (moneda ~ '^[A-Z]{3}$'),
  foreign key (empresa_id, viaje_id) references public.viajes(empresa_id, id) on delete cascade
);
create index on public.viajes_precio (empresa_id, viaje_id);

create table public.viaje_eventos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null,
  viaje_id uuid not null,
  estado public.estado_viaje not null,
  actor_id uuid references public.perfiles(id) on delete set null,
  actor_nombre text not null default '',
  nota text not null default '',
  ocurrido_en timestamptz not null default now(),
  creado_en timestamptz not null default clock_timestamp(),
  foreign key (empresa_id, viaje_id) references public.viajes(empresa_id, id) on delete cascade
);
create index on public.viaje_eventos (empresa_id, viaje_id);
create index on public.viaje_eventos (viaje_id, creado_en);
create index on public.viaje_eventos (actor_id);

create table public.incidencias (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null,
  viaje_id uuid not null,
  autor_id uuid references public.perfiles(id) on delete set null,
  tipo text not null,
  descripcion text not null check (length(trim(descripcion)) between 1 and 2000),
  estado public.estado_incidencia not null default 'abierta',
  resolucion text not null default '',
  foto_ruta text,
  latitud double precision check (latitud between -90 and 90),
  longitud double precision check (longitud between -180 and 180),
  ocurrido_en timestamptz not null default now(),
  creado_en timestamptz not null default now(),
  foreign key (empresa_id, viaje_id) references public.viajes(empresa_id, id) on delete cascade
);
create index on public.incidencias (empresa_id, viaje_id);
create index on public.incidencias (viaje_id);
create index on public.incidencias (autor_id);

create table public.gastos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null,
  viaje_id uuid not null,
  autor_id uuid references public.perfiles(id) on delete set null,
  categoria text not null,
  importe numeric(14,2) not null check (importe > 0),
  moneda text not null check (moneda ~ '^[A-Z]{3}$'),
  fecha date not null default current_date,
  descripcion text not null default '',
  comprobante_ruta text,
  creado_en timestamptz not null default now(),
  foreign key (empresa_id, viaje_id) references public.viajes(empresa_id, id) on delete cascade
);
create index on public.gastos (empresa_id, viaje_id);
create index on public.gastos (viaje_id);
create index on public.gastos (autor_id);

-- La app traduce el aviso según tipo + datos; por eso no se guarda un texto fijo.
create table public.notificaciones (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  destinatario_id uuid not null references public.perfiles(id) on delete cascade,
  tipo text not null,
  datos jsonb not null default '{}',
  viaje_id uuid references public.viajes(id) on delete cascade,
  leida_en timestamptz,
  creado_en timestamptz not null default now()
);
create index on public.notificaciones (destinatario_id, creado_en desc);
create index on public.notificaciones (empresa_id);
create index on public.notificaciones (viaje_id);

create table public.dispositivos (
  id uuid primary key default gen_random_uuid(),
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  token text not null unique,
  plataforma text not null check (plataforma in ('android', 'ios')),
  actualizado_en timestamptz not null default now()
);
create index on public.dispositivos (perfil_id);

create table privado.codigos_acceso (
  id uuid primary key default gen_random_uuid(),
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  codigo text not null unique,
  tipo text not null check (tipo in ('activacion', 'restablecimiento')),
  vence_en timestamptz not null,
  usado boolean not null default false,
  creado_en timestamptz not null default now()
);
create index on privado.codigos_acceso (perfil_id, tipo);
alter table privado.codigos_acceso enable row level security;

-- ------------------------------------------------ Quién soy (solo cuentas activas)
create function privado.mi_perfil() returns uuid language sql stable security definer set search_path = '' as
$$ select id from public.perfiles where auth_id = (select auth.uid()) and estado = 'activa' $$;
create function privado.mi_empresa() returns uuid language sql stable security definer set search_path = '' as
$$ select empresa_id from public.perfiles where auth_id = (select auth.uid()) and estado = 'activa' $$;
-- Empresa de la que soy Propietario; null si soy chofer.
create function privado.empresa_propia() returns uuid language sql stable security definer set search_path = '' as
$$ select empresa_id from public.perfiles where auth_id = (select auth.uid()) and estado = 'activa' and rol = 'propietario' $$;
grant execute on function privado.mi_perfil(), privado.mi_empresa(), privado.empresa_propia() to authenticated, service_role;

-- ------------------------------------------------ Permisos por fila
alter table public.empresas enable row level security;
alter table public.camiones enable row level security;
alter table public.perfiles enable row level security;
alter table public.clientes enable row level security;
alter table public.viajes enable row level security;
alter table public.viajes_precio enable row level security;
alter table public.viaje_eventos enable row level security;
alter table public.incidencias enable row level security;
alter table public.gastos enable row level security;
alter table public.notificaciones enable row level security;
alter table public.dispositivos enable row level security;

grant select on public.empresas, public.camiones, public.perfiles, public.clientes, public.viajes, public.viajes_precio,
  public.viaje_eventos, public.incidencias, public.gastos, public.notificaciones to authenticated;
grant update (nombre, provincia, municipio, direccion, zona_horaria, moneda, unidades) on public.empresas to authenticated;
grant insert (id, empresa_id, matricula, marca, modelo, anio, tipo, capacidad, unidad, estado, kilometraje),
  update (matricula, marca, modelo, anio, tipo, capacidad, unidad, estado, kilometraje) on public.camiones to authenticated;
grant update (nombre, apellidos, telefono, correo, documento, dom_provincia, dom_municipio, dom_direccion, licencia,
  categoria, vencimiento, camion_habitual_id, foto_ruta, idioma, notificaciones) on public.perfiles to authenticated;
grant insert (id, empresa_id, nombre, es_empresa, telefono, correo, direccion),
  update (nombre, es_empresa, telefono, correo, direccion) on public.clientes to authenticated;
-- Estado, chofer y camión de un viaje solo cambian con las funciones de más abajo.
grant insert (id, empresa_id, cliente_id, origen, destino, tipo, salida, llegada_estimada, mercancia, peso, unidad, observaciones),
  update (cliente_id, origen, destino, tipo, salida, llegada_estimada, mercancia, peso, unidad, observaciones, archivado)
  on public.viajes to authenticated;
grant insert, update (precio, moneda) on public.viajes_precio to authenticated;
grant insert (id, empresa_id, viaje_id, autor_id, tipo, descripcion, foto_ruta, latitud, longitud, ocurrido_en),
  update (estado, resolucion) on public.incidencias to authenticated;
grant insert (id, empresa_id, viaje_id, autor_id, categoria, importe, moneda, fecha, descripcion, comprobante_ruta)
  on public.gastos to authenticated;
grant update (leida_en) on public.notificaciones to authenticated;
grant select, delete on public.dispositivos to authenticated;
grant all on all tables in schema public to service_role;
grant all on all tables in schema privado to service_role;

create policy ver on public.empresas for select to authenticated using (id = (select privado.mi_empresa()));
create policy editar on public.empresas for update to authenticated
  using (id = (select privado.empresa_propia())) with check (id = (select privado.empresa_propia()));

create policy ver on public.perfiles for select to authenticated
  using (id = (select privado.mi_perfil()) or empresa_id = (select privado.empresa_propia()));
create policy editar on public.perfiles for update to authenticated
  using (id = (select privado.mi_perfil()) or empresa_id = (select privado.empresa_propia()))
  with check (id = (select privado.mi_perfil()) or empresa_id = (select privado.empresa_propia()));

create policy ver on public.viajes for select to authenticated
  using (empresa_id = (select privado.empresa_propia()) or chofer_id = (select privado.mi_perfil()));
create policy crear on public.viajes for insert to authenticated with check (empresa_id = (select privado.empresa_propia()));
create policy editar on public.viajes for update to authenticated
  using (empresa_id = (select privado.empresa_propia())) with check (empresa_id = (select privado.empresa_propia()));

-- El chofer solo ve los camiones y clientes de sus viajes (y su camión habitual).
create policy ver on public.camiones for select to authenticated using (
  empresa_id = (select privado.empresa_propia())
  or id in (select v.camion_id from public.viajes v where v.chofer_id = (select privado.mi_perfil()))
  or id in (select p.camion_habitual_id from public.perfiles p where p.id = (select privado.mi_perfil())));
create policy crear on public.camiones for insert to authenticated with check (empresa_id = (select privado.empresa_propia()));
create policy editar on public.camiones for update to authenticated
  using (empresa_id = (select privado.empresa_propia())) with check (empresa_id = (select privado.empresa_propia()));

create policy ver on public.clientes for select to authenticated using (
  empresa_id = (select privado.empresa_propia())
  or id in (select v.cliente_id from public.viajes v where v.chofer_id = (select privado.mi_perfil())));
create policy crear on public.clientes for insert to authenticated with check (empresa_id = (select privado.empresa_propia()));
create policy editar on public.clientes for update to authenticated
  using (empresa_id = (select privado.empresa_propia())) with check (empresa_id = (select privado.empresa_propia()));

create policy ver on public.viajes_precio for select to authenticated using (empresa_id = (select privado.empresa_propia()));
create policy crear on public.viajes_precio for insert to authenticated with check (empresa_id = (select privado.empresa_propia()));
create policy editar on public.viajes_precio for update to authenticated
  using (empresa_id = (select privado.empresa_propia())) with check (empresa_id = (select privado.empresa_propia()));

create policy ver on public.viaje_eventos for select to authenticated using (
  empresa_id = (select privado.empresa_propia())
  or viaje_id in (select v.id from public.viajes v where v.chofer_id = (select privado.mi_perfil())));

create policy ver on public.incidencias for select to authenticated using (
  empresa_id = (select privado.empresa_propia())
  or viaje_id in (select v.id from public.viajes v where v.chofer_id = (select privado.mi_perfil())));
create policy crear on public.incidencias for insert to authenticated with check (
  autor_id = (select privado.mi_perfil()) and empresa_id = (select privado.mi_empresa())
  and viaje_id in (select v.id from public.viajes v));
create policy editar on public.incidencias for update to authenticated
  using (empresa_id = (select privado.empresa_propia())) with check (empresa_id = (select privado.empresa_propia()));

create policy ver on public.gastos for select to authenticated using (
  empresa_id = (select privado.empresa_propia())
  or viaje_id in (select v.id from public.viajes v where v.chofer_id = (select privado.mi_perfil())));
create policy crear on public.gastos for insert to authenticated with check (
  autor_id = (select privado.mi_perfil()) and empresa_id = (select privado.mi_empresa())
  and viaje_id in (select v.id from public.viajes v));

create policy ver on public.notificaciones for select to authenticated using (destinatario_id = (select privado.mi_perfil()));
create policy leer on public.notificaciones for update to authenticated
  using (destinatario_id = (select privado.mi_perfil())) with check (destinatario_id = (select privado.mi_perfil()));
create policy ver on public.dispositivos for select to authenticated using (perfil_id = (select privado.mi_perfil()));
create policy borrar on public.dispositivos for delete to authenticated using (perfil_id = (select privado.mi_perfil()));

-- ------------------------------------------------ Fotos: empresa/perfiles/<perfil>/... y empresa/viajes/<viaje>/...
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('archivos', 'archivos', false, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

create function privado.puede_archivo(ruta text) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(
    split_part(ruta, '/', 1) = privado.empresa_propia()::text
    or (split_part(ruta, '/', 1) = privado.mi_empresa()::text and (
      (split_part(ruta, '/', 2) = 'perfiles' and split_part(ruta, '/', 3) = privado.mi_perfil()::text)
      or (split_part(ruta, '/', 2) = 'viajes' and exists (
        select 1 from public.viajes v where v.id::text = split_part(ruta, '/', 3) and v.chofer_id = privado.mi_perfil())))),
    false) $$;
grant execute on function privado.puede_archivo(text) to authenticated;
create policy archivos_ver on storage.objects for select to authenticated using (bucket_id = 'archivos' and privado.puede_archivo(name));
create policy archivos_subir on storage.objects for insert to authenticated with check (bucket_id = 'archivos' and privado.puede_archivo(name));
-- Solo las fotos de perfil se reemplazan o borran; las de viajes son comprobantes y se conservan.
create policy archivos_cambiar on storage.objects for update to authenticated
  using (bucket_id = 'archivos' and split_part(name, '/', 2) = 'perfiles' and privado.puede_archivo(name))
  with check (bucket_id = 'archivos' and split_part(name, '/', 2) = 'perfiles' and privado.puede_archivo(name));
create policy archivos_borrar on storage.objects for delete to authenticated
  using (bucket_id = 'archivos' and split_part(name, '/', 2) = 'perfiles' and privado.puede_archivo(name));

-- Cambios en vivo (respetan los permisos de arriba).
alter publication supabase_realtime add table public.viajes, public.viaje_eventos, public.incidencias, public.gastos,
  public.camiones, public.notificaciones;