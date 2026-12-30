-- ALTER DEFAULT PRIVILEGES ... IN SCHEMA no quita el EXECUTE que Postgres da a PUBLIC: se quita a mano.
revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.mi_perfil(), privado.mi_empresa(), privado.empresa_propia(), privado.puede_archivo(text),
  privado.asignar_viaje(uuid, uuid, uuid), privado.accion_viaje(uuid, text, text, timestamptz),
  privado.crear_chofer(text, text, text, text), privado.generar_codigo(uuid, text), privado.codigo_vigente(uuid),
  privado.activar_chofer(uuid, boolean), privado.registrar_dispositivo(text, text) to authenticated;
grant execute on all functions in schema privado to service_role;
alter default privileges revoke execute on functions from public;