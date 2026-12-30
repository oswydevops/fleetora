-- Prueba de permisos y reglas. Se ejecuta entera en el editor SQL de Supabase.
-- Acaba siempre en un "error" con el resultado (p. ej. 76 pruebas, 0 fallos): así se deshace y no deja datos.
do $prueba$
declare
  r text := ''; n int; t text; fallos int := 0; total int := 0;
  ea uuid := gen_random_uuid(); eb uuid := gen_random_uuid();
  ua uuid := gen_random_uuid(); ub uuid := gen_random_uuid(); uc uuid := gen_random_uuid(); ud uuid := gen_random_uuid();
  pa uuid := gen_random_uuid(); pb uuid := gen_random_uuid(); pc uuid := gen_random_uuid(); pd uuid := gen_random_uuid();
  ka uuid := gen_random_uuid(); ka2 uuid := gen_random_uuid(); kb uuid := gen_random_uuid(); cla uuid := gen_random_uuid(); clb uuid := gen_random_uuid();
  va uuid := gen_random_uuid(); va2 uuid := gen_random_uuid(); vb uuid := gen_random_uuid(); nuevo uuid;
  caso record;
begin
  insert into auth.users (id, email) values (ua, ua||'@x.test'), (ub, ub||'@x.test'), (uc, uc||'@x.test'), (ud, ud||'@x.test');
  insert into public.empresas (id, nombre, pais, zona_horaria, moneda) values (ea, 'A', 'Cuba', 'America/Havana', 'CUP'), (eb, 'B', 'México', 'America/Mexico_City', 'MXN');
  insert into public.perfiles (id, auth_id, empresa_id, rol, estado, nombre, apellidos, telefono) values
    (pa, ua, ea, 'propietario', 'activa', 'Dueño', 'A', '+5350000001'), (pb, ub, eb, 'propietario', 'activa', 'Dueño', 'B', '+5250000002'),
    (pc, uc, ea, 'chofer', 'activa', 'Chofer', 'Uno', '+5350000003'), (pd, ud, ea, 'chofer', 'activa', 'Chofer', 'Dos', '+5350000004');
  insert into public.camiones (id, empresa_id, matricula) values (ka, ea, 'A1'), (ka2, ea, 'A2'), (kb, eb, 'B1');
  insert into public.clientes (id, empresa_id, nombre) values (cla, ea, 'CA'), (clb, eb, 'CB');
  execute 'set local role authenticated';

  -- quien: usuario; espera: texto = resultado, o 'error:xxx'
  for caso in select * from (values
    (1, ua, 'dueño crea viaje', format($q$insert into public.viajes(id,empresa_id,cliente_id,origen,destino) values(%L,%L,%L,'O','D') returning codigo$q$, va, ea, cla), 'TRP-0001'),
    (2, ua, 'segundo viaje correlativo', format($q$insert into public.viajes(id,empresa_id,cliente_id,origen,destino) values(%L,%L,%L,'O','D') returning codigo$q$, va2, ea, cla), 'TRP-0002'),
    (3, ub, 'B numera aparte', format($q$insert into public.viajes(id,empresa_id,cliente_id,origen,destino) values(%L,%L,%L,'O','D') returning codigo$q$, vb, eb, clb), 'TRP-0001'),
    (4, ua, 'precio', format($q$insert into public.viajes_precio values(%L,%L,900,'CUP') returning precio::text$q$, va, ea), '900.00'),
    (5, ub, 'B no crea en A', format($q$insert into public.viajes(empresa_id,cliente_id,origen,destino) values(%L,%L,'O','D') returning codigo$q$, ea, cla), 'error:42501'),
    (6, ua, 'A no usa cliente de B', format($q$insert into public.viajes(empresa_id,cliente_id,origen,destino) values(%L,%L,'O','D') returning codigo$q$, ea, clb), 'error:23503'),
    (7, uc, 'chofer no crea viajes', format($q$insert into public.viajes(empresa_id,cliente_id,origen,destino) values(%L,%L,'O','D') returning codigo$q$, ea, cla), 'error:42501'),
    (8, ua, 'dueño no toca el estado directo', format($q$update public.viajes set estado='completado' where id=%L returning codigo$q$, va), 'error:42501'),
    (9, uc, 'chofer no ve viaje sin asignar', 'select count(*)::text from public.viajes', '0'),
    (10, ub, 'B solo ve su viaje', 'select count(*)::text from public.viajes', '1'),
    (11, ub, 'B solo ve su gente', 'select count(*)::text from public.perfiles', '1'),
    (12, ub, 'B no asigna viaje de A', format('select public.asignar_viaje(%L,%L,%L)::text', va, pc, ka), 'error:viaje_no_encontrado'),
    (13, ua, 'A no asigna camión de B', format('select public.asignar_viaje(%L,%L,%L)::text', va, pc, kb), 'error:camion_no_disponible'),
    (14, uc, 'chofer no asigna', format('select public.asignar_viaje(%L,%L,%L)::text', va, pc, ka), 'error:42501'),
    (15, ua, 'asignar', format('select public.asignar_viaje(%L,%L,%L)::text', va, pc, ka), ''),
    (16, uc, 'chofer ve su viaje', 'select codigo from public.viajes', 'TRP-0001'),
    (17, uc, 'chofer no ve el precio', 'select count(*)::text from public.viajes_precio', '0'),
    (18, uc, 'chofer solo se ve a sí mismo', 'select count(*)::text from public.perfiles', '1'),
    (19, uc, 'chofer ve solo su camión', $q$select string_agg(matricula,',') from public.camiones$q$, 'A1'),
    (20, uc, 'chofer recibe aviso', 'select tipo from public.notificaciones', 'viajeAsignado'),
    (21, ud, 'otro chofer no ve nada', $q$select ((select count(*) from public.viajes)+(select count(*) from public.camiones)+(select count(*) from public.notificaciones)+(select count(*) from public.viaje_eventos))::text$q$, '0'),
    (22, ud, 'otro chofer no acepta', format($q$select public.accion_viaje(%L,'aceptar')::text$q$, va), 'error:viaje_no_encontrado'),
    (23, uc, 'no iniciar sin aceptar', format($q$select public.accion_viaje(%L,'iniciar')::text$q$, va), 'error:estado_no_valido'),
    (24, uc, 'aceptar', format($q$select public.accion_viaje(%L,'aceptar')::text$q$, va), ''),
    (25, uc, 'aceptar repetido no falla', format($q$select public.accion_viaje(%L,'aceptar')::text$q$, va), ''),
    (26, uc, 'iniciar', format($q$select public.accion_viaje(%L,'iniciar')::text$q$, va), ''),
    (27, uc, 'camión en viaje', 'select estado::text from public.camiones', 'enViaje'),
    (28, ua, 'camión en ruta no se cambia a mano', format($q$update public.camiones set estado='disponible' where id=%L returning matricula$q$, ka), 'error:camion_en_viaje'),
    (29, ua, 'asignar 2º al mismo chofer', format('select public.asignar_viaje(%L,%L,%L)::text', va2, pc, ka2), ''),
    (30, uc, 'acepta 2º', format($q$select public.accion_viaje(%L,'aceptar')::text$q$, va2), ''),
    (31, uc, 'no inicia dos a la vez', format($q$select public.accion_viaje(%L,'iniciar')::text$q$, va2), 'error:chofer_ocupado'),
    (32, uc, 'incidencia', format($q$insert into public.incidencias(empresa_id,viaje_id,autor_id,tipo,descripcion) values(%L,%L,%L,'Avería','x') returning estado::text$q$, ea, va, pc), 'abierta'),
    (33, ud, 'incidencia en viaje ajeno', format($q$insert into public.incidencias(empresa_id,viaje_id,autor_id,tipo,descripcion) values(%L,%L,%L,'Avería','x') returning estado::text$q$, ea, va, pd), 'error:42501'),
    (34, uc, 'gasto', format($q$insert into public.gastos(empresa_id,viaje_id,autor_id,categoria,importe,moneda) values(%L,%L,%L,'Peajes',5,'CUP') returning categoria$q$, ea, va, pc), 'Peajes'),
    (35, ub, 'B no ve gastos ni incidencias de A', 'select ((select count(*) from public.gastos)+(select count(*) from public.incidencias))::text', '0'),
    (36, uc, 'llegar', format($q$select public.accion_viaje(%L,'llegar')::text$q$, va), ''),
    (37, uc, 'entregar', format($q$select public.accion_viaje(%L,'entregar','Receptor')::text$q$, va), ''),
    (38, uc, 'chofer no cierra', format($q$select public.accion_viaje(%L,'cerrar')::text$q$, va), 'error:42501'),
    (39, ua, 'cerrar', format($q$select public.accion_viaje(%L,'cerrar')::text$q$, va), ''),
    (40, ua, 'historial completo', format($q$select string_agg(estado::text,',' order by creado_en) from public.viaje_eventos where viaje_id=%L$q$, va), 'pendiente,asignado,aceptado,enCurso,llegada,entregado,completado'),
    (41, ua, 'avisos al dueño', $q$select string_agg(distinct tipo,',' order by tipo) from public.notificaciones$q$, 'incidencia,viajeAceptado,viajeEntregado,viajeIniciado,viajeLlegada'),
    (42, ua, 'editar avisa al chofer', format($q$update public.viajes set destino='Otro' where id=%L returning destino$q$, va2), 'Otro'),
    (43, ua, 'cancelar pide motivo', format($q$select public.accion_viaje(%L,'cancelar')::text$q$, va2), 'error:falta_motivo'),
    (44, ua, 'cancelar', format($q$select public.accion_viaje(%L,'cancelar','motivo')::text$q$, va2), ''),
    (45, uc, 'avisos al chofer', $q$select string_agg(distinct tipo,',' order by tipo) from public.notificaciones$q$, 'viajeAsignado,viajeCambiado,viajeCancelado'),
    (46, uc, 'chofer edita su domicilio', $q$update public.perfiles set dom_direccion='Calle 1' returning dom_direccion$q$, 'Calle 1'),
    (47, uc, 'chofer no cambia su licencia', $q$update public.perfiles set licencia='X' returning licencia$q$, 'error:42501'),
    (48, uc, 'chofer no se hace propietario', $q$update public.perfiles set rol='propietario' returning rol::text$q$, 'error:42501'),
    (49, uc, 'chofer no cambia la empresa', $q$with u as (update public.empresas set nombre='Z' returning 1) select count(*)::text from u$q$, '0'),
    (50, ua, 'crear chofer', $q$select (public.crear_chofer('Nuevo','Chofer','+5350000009') is not null)::text$q$, 'true'),
    (51, ua, 'teléfono repetido', $q$select public.crear_chofer('Otro','','+5350000009')::text$q$, 'error:contacto_usado'),
    (52, ua, 'código de activación', $q$select (codigo ~ '^[A-HJKMNP-Z2-9]{6}$')::text from public.generar_codigo((select id from public.perfiles where telefono='+5350000009'),'activacion')$q$, 'true'),
    (53, ua, 'regenerar anula y queda uno vigente', $q$select (g.codigo = (select v.codigo from public.codigo_vigente((select id from public.perfiles where telefono='+5350000009')) v))::text from public.codigo_vigente((select id from public.perfiles where telefono='+5350000009')) g$q$, 'true'),
    (54, ub, 'B no saca códigos de A', format($q$select codigo from public.generar_codigo(%L,'restablecimiento')$q$, pc), 'error:chofer_no_encontrado'),
    (55, uc, 'chofer no saca códigos', format($q$select codigo from public.generar_codigo(%L,'restablecimiento')$q$, pc), 'error:42501'),
    (56, uc, 'nadie lee los códigos directo', 'select count(*)::text from privado.codigos_acceso', 'error:42501'),
    (57, uc, 'ruta de foto propia', format('select privado.puede_archivo(%L)::text', ea||'/viajes/'||va||'/x.jpg'), 'true'),
    (58, ud, 'ruta de foto ajena', format('select privado.puede_archivo(%L)::text', ea||'/viajes/'||va||'/x.jpg'), 'false'),
    (59, ub, 'fotos de otra empresa', format('select privado.puede_archivo(%L)::text', ea||'/perfiles/'||pc||'/x.jpg'), 'false'),
    (60, uc, 'nadie falsifica avisos', format($q$select privado.notificar(%L,'x','{}',null)::text$q$, pa), 'error:42501'),
    (61, ua, 'desactivar chofer', format('select public.desactivar_chofer(%L)::text', pc), ''),
    (62, uc, 'desactivado no ve nada', $q$select ((select count(*) from public.viajes)+(select count(*) from public.perfiles)+(select count(*) from public.empresas))::text$q$, '0'),
    (63, ua, 'no asignar a un desactivado', format('select public.asignar_viaje(%L,%L,%L)::text', va2, pc, ka2), 'error:estado_no_valido'),
    (64, ua, 'reactivar', format('select public.reactivar_chofer(%L)::text', pc), ''),
    (65, uc, 'reactivado conserva historial', 'select count(*)::text from public.viajes', '1'),
    (66, uc, 'registrar el teléfono', $q$select public.registrar_dispositivo('identificador-de-prueba-1','android')::text$q$, ''),
    (67, ua, 'nadie ve los teléfonos de otro', 'select count(*)::text from public.dispositivos', '0'),
    (68, ua, 'nadie toma los envíos', 'select count(*)::text from public.srv_tomar_avisos()', 'error:42501'),
    (69, uc, 'nadie lee los envíos', 'select count(*)::text from privado.envios', 'error:42501'),
    (70, uc, 'leer los avisos propios', $q$select public.leer_avisos(now())::text$q$, ''),
    (71, uc, 'quedan leídos', 'select count(*)::text from public.notificaciones where leida_en is null', '0'),
    (72, ua, 'los de otro siguen sin leer', 'select (count(*) > 0)::text from public.notificaciones where leida_en is null', 'true')
  ) as x(i, quien, nombre, q, espera) order by i loop
    total := total + 1;
    perform set_config('request.jwt.claims', json_build_object('sub', caso.quien, 'role', 'authenticated')::text, true);
    begin
      execute caso.q into t; t := coalesce(t, '');
    exception when others then t := 'error:' || case when sqlstate = 'P0001' then sqlerrm else sqlstate end;
    end;
    if t is distinct from caso.espera then fallos := fallos + 1; r := r || format(E'\n%s %s: esperaba [%s], salió [%s]', caso.i, caso.nombre, caso.espera, t); end if;
  end loop;

  execute 'set local role anon';
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  foreach t in array array['empresas','perfiles','camiones','clientes','viajes','viajes_precio','viaje_eventos','incidencias','gastos','notificaciones','dispositivos'] loop
    total := total + 1;
    begin execute 'select count(*) from public.' || t into n; fallos := fallos + 1; r := r || E'\nanon lee ' || t;
    exception when insufficient_privilege then null; end;
  end loop;
  raise exception 'RESULTADO: % pruebas, % fallos%', total, fallos, r;
end $prueba$;
