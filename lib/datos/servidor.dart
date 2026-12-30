// Conversación con Supabase. Es lo único de la app que conoce sus librerías:
// el resto usa [Servidor], que en los tests se cambia por uno de mentira.
import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Proyecto "fleetora". La clave publicable va en la app a propósito: los permisos
/// los impone la base de datos según quién ha iniciado sesión.
const _url = 'https://dwytvietzbedubiltzch.supabase.co';
const _clavePublicable = 'sb_publishable_iDWSNx6X9ugY-BjPJYj5-A_v0ddp7HQ';

typedef Fila = Map<String, dynamic>;

/// No se pudo hablar con el servidor: hay que reintentar más tarde.
class ErrorRed implements Exception {
  const ErrorRed();
}

/// El servidor contestó que no. [codigo] es corto: "chofer_ocupado", "contacto_usado"...
class ErrorServidor implements Exception {
  const ErrorServidor(this.codigo);
  final String codigo;

  @override
  String toString() => 'ErrorServidor($codigo)';
}

abstract class Servidor {
  /// Id de la sesión abierta en este teléfono, o null.
  String? get sesion;

  /// Avisa cuando el servidor da por terminada la sesión.
  Stream<void> get sesionPerdida;

  /// Llama a la función "cuentas" (alta, inicio de sesión, códigos).
  Future<Fila> cuentas(String accion, Fila datos);
  Future<void> abrirSesion(String refreshToken);
  Future<void> cerrarSesion();

  /// Si la fila ya existe (reintento) no falla.
  Future<void> insertar(String tabla, Fila fila);
  Future<void> actualizar(String tabla, String id, Fila fila);
  Future<dynamic> rpc(String funcion, Fila args);

  /// Todo lo que puede ver esta cuenta, por tabla.
  Future<Map<String, List<Fila>>> leerTodo();

  Future<void> subir(String ruta, Uint8List bytes);
  Future<void> borrar(String ruta);
  Future<Uint8List> descargar(String ruta);

  /// Avisa cuando cambia algo en el servidor.
  void escuchar(void Function() alCambiar);
  void dejarDeEscuchar();
}

class ServidorSupabase implements Servidor {
  ServidorSupabase._();

  static Future<ServidorSupabase> conectar() async {
    await Supabase.initialize(url: _url, publishableKey: _clavePublicable);
    return ServidorSupabase._();
  }

  SupabaseClient get _c => Supabase.instance.client;
  RealtimeChannel? _canal;

  @override
  String? get sesion => _c.auth.currentUser?.id;

  @override
  Stream<void> get sesionPerdida => _c.auth.onAuthStateChange
      .handleError((_) {}) // sin conexión no se puede renovar; se reintenta solo
      .where((e) => e.event == AuthChangeEvent.signedOut);

  /// Convierte los errores de las librerías en [ErrorRed] o [ErrorServidor].
  Future<T> _traducir<T>(Future<T> Function() accion, {Duration limite = const Duration(seconds: 40)}) async {
    try {
      return await accion().timeout(limite);
    } on PostgrestException catch (e) {
      final c = e.code ?? '';
      if (c == '23505') throw ErrorServidor(e.message.contains('_pkey') ? 'ya_existe' : 'duplicado');
      if (c == 'P0001') throw ErrorServidor(e.message);
      if (c == '42501') throw const ErrorServidor('no_autorizado');
      // 08, 40, 53, 57: base de datos ocupada o caída. PGRST0/3: conexión o sesión caducada. 5xx: pasarela.
      if (RegExp(r'^(08|40|53|57)...$|^PGRST[03]|^5..$|^$').hasMatch(c)) throw const ErrorRed();
      throw const ErrorServidor('datos_no_validos');
    } on FunctionException catch (e) {
      final d = e.details;
      throw d is Map && d['error'] is String ? ErrorServidor(d['error']) : const ErrorRed();
    } on StorageException catch (e) {
      if (e.statusCode == '409' || e.error == 'Duplicate') throw const ErrorServidor('ya_existe');
      if (e.statusCode == null || e.statusCode!.startsWith('5')) throw const ErrorRed();
      throw const ErrorServidor('archivo');
    } on Exception {
      throw const ErrorRed(); // sin Internet, tiempo agotado, portal cautivo...
    }
  }

  @override
  Future<Fila> cuentas(String accion, Fila datos) => _traducir(() async {
    final r = await _c.functions.invoke('cuentas', body: {'accion': accion, ...datos});
    return Fila.from(r.data as Map);
  });

  @override
  Future<void> abrirSesion(String refreshToken) => _traducir(() => _c.auth.setSession(refreshToken));

  @override
  Future<void> cerrarSesion() async {
    try {
      // Solo este teléfono. Sin conexión se borra igual la sesión guardada aquí.
      await _c.auth.signOut(scope: SignOutScope.local).timeout(const Duration(seconds: 8));
    } on Exception catch (_) {}
  }

  @override
  Future<void> insertar(String tabla, Fila fila) => _traducir(() => _c.from(tabla).insert(fila));

  @override
  Future<void> actualizar(String tabla, String id, Fila fila) =>
      _traducir(() => _c.from(tabla).update(fila).eq('id', id));

  @override
  Future<dynamic> rpc(String funcion, Fila args) => _traducir(() => _c.rpc<dynamic>(funcion, params: args));

  static const _tablas = {
    'empresas': '*',
    'perfiles': '*',
    'camiones': '*',
    'clientes': '*',
    'viajes': '*, viajes_precio(precio, moneda), viaje_eventos(estado, actor_nombre, nota, ocurrido_en, creado_en)',
    'incidencias': '*',
    'gastos': '*',
    'notificaciones': 'id, tipo, datos, viaje_id, leida_en, creado_en',
  };

  /// El servidor entrega 1000 filas como máximo cada vez: se pide por páginas.
  Future<List<Fila>> _leer(String tabla, String columnas) async {
    const pagina = 1000;
    final filas = <Fila>[];
    while (true) {
      final r = await _c
          .from(tabla)
          .select(columnas)
          .order('creado_en', ascending: true)
          .order('id', ascending: true)
          .range(filas.length, filas.length + pagina - 1);
      filas.addAll(r);
      if (r.length < pagina) return filas;
    }
  }

  /// Los avisos se acumulan: bastan los 100 últimos.
  Future<List<Fila>> _leerAvisos() async {
    final r = await _c
        .from('notificaciones')
        .select(_tablas['notificaciones']!)
        .order('creado_en', ascending: false)
        .limit(100);
    return r.reversed.toList();
  }

  @override
  Future<Map<String, List<Fila>>> leerTodo() => _traducir(() async {
    final filas = await Future.wait([
      for (final t in _tablas.entries) t.key == 'notificaciones' ? _leerAvisos() : _leer(t.key, t.value),
    ]);
    return Map.fromIterables(_tablas.keys, filas);
  }, limite: const Duration(seconds: 90));

  @override
  Future<void> subir(String ruta, Uint8List b) => _traducir(() async {
    final tipo = b.length > 1 && b[0] == 0x89 && b[1] == 0x50
        ? 'image/png'
        : b.length > 1 && b[0] == 0x52 && b[1] == 0x49
        ? 'image/webp'
        : 'image/jpeg';
    await _c.storage.from('archivos').uploadBinary(ruta, b, fileOptions: FileOptions(contentType: tipo));
  }, limite: const Duration(minutes: 3));

  @override
  Future<void> borrar(String ruta) => _traducir(() => _c.storage.from('archivos').remove([ruta]));

  @override
  Future<Uint8List> descargar(String ruta) =>
      _traducir(() => _c.storage.from('archivos').download(ruta), limite: const Duration(minutes: 2));

  @override
  void escuchar(void Function() alCambiar) {
    dejarDeEscuchar();
    _canal = _c
        .channel('cambios')
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', callback: (_) => alCambiar())
        .subscribe();
  }

  @override
  void dejarDeEscuchar() {
    final canal = _canal;
    _canal = null;
    if (canal != null) unawaited(_c.removeChannel(canal).then((_) {}, onError: (_) {}));
  }
}
