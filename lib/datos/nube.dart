// Sincronización con el servidor.
//
// Cada cambio se ve al momento en el teléfono y entra en una cola guardada en disco. La cola
// se envía en orden; cuando queda vacía se descargan los datos del servidor, que mandan
// siempre. Sin conexión, la cola espera y se reintenta sola.
import 'dart:async';
import 'dart:typed_data';

import 'almacen.dart';
import 'cuentas_nube.dart';
import 'modelos.dart';
import 'persistencia.dart';
import 'push.dart';
import 'servidor.dart';

class Nube {
  /// [reintento] null = sin reintentos automáticos (tests).
  Nube(this.servidor, this.cuentasNube, this.almacen, {this.reintento = const Duration(seconds: 30)}) {
    cuentasNube.nube = this;
    servidor.sesionPerdida.listen((_) => _expulsar());
  }

  final Servidor servidor;
  final ServicioCuentasNube cuentasNube;
  final Almacen almacen;
  final Duration? reintento;

  /// Cambios por enviar, del más antiguo al más nuevo (solo datos que caben en JSON).
  final cola = <Fila>[];

  /// false si el último intento de hablar con el servidor falló.
  bool enLinea = true;

  /// Muestra un mensaje aunque la pantalla que hizo el cambio ya no esté.
  void Function(String mensaje)? alAvisar;

  /// El servidor cerró la sesión (cuenta desactivada, contraseña cambiada...).
  void Function()? alExpulsar;

  /// Sube con cada cambio local: una descarga empezada antes ya no vale.
  int _revision = 0;
  Timer? _reloj, _pronto;
  DateTime _ultima = DateTime(0);

  /// Aún no se han descargado datos desde que se abrió la app o la sesión.
  bool _primera = true;

  bool get _abierta => cuentasNube.usuarioActual != null;

  // ---------------- Sesión ----------------
  /// Primera descarga después de iniciar sesión. Lanza si no se puede.
  Future<void> entrar() async {
    cola.clear();
    _revision++;
    while (!await _bajar()) {}
    enLinea = true;
    arrancar();
  }

  /// Al abrir la app (con la sesión guardada) o al entrar: escucha cambios y reintenta.
  void arrancar() {
    if (!_abierta) return;
    if (servidor.sesion == null) return _expulsar();
    servidor.escuchar(sincronizarPronto);
    unawaited(_registrar());
    _reloj?.cancel();
    if (reintento case final cada?) {
      _reloj = Timer.periodic(cada, (_) {
        // Con conexión y sin nada pendiente basta con mirar cada 5 minutos, por si se perdió un aviso.
        final reciente = DateTime.now().difference(_ultima) < const Duration(minutes: 5);
        if (cola.isNotEmpty || !enLinea || !reciente) unawaited(sincronizar());
      });
    }
  }

  Future<void> salir() async {
    _limpiar();
    olvidarMovil();
    await servidor.cerrarSesion();
    await borrarArchivos();
    await almacen.guardarAhora();
  }

  void _limpiar() {
    _revision++;
    _primera = true;
    _registrado = false;
    _idiomaServidor = null;
    _reloj?.cancel();
    _pronto?.cancel();
    servidor.dejarDeEscuchar();
    cola.clear();
    _fotos.clear();
    almacen.olvidarFlotas();
    cuentasNube.olvidarTodo();
  }

  void _expulsar() {
    if (!_abierta) return;
    unawaited(salir());
    alExpulsar?.call();
  }

  // ---------------- Push ----------------
  Push? _push;
  Push? get push => _push;
  set push(Push? p) {
    _push = p;
    _registrado = false;
    p?.recibido.listen((_) => sincronizarPronto());
    p?.renovado.listen((_) {
      _registrado = false;
      unawaited(_registrar());
    });
  }

  bool _registrado = false;
  String? _idiomaServidor;
  Future<void> _olvido = Future.value();

  /// Dice al servidor a qué teléfono mandar los avisos y en qué idioma. Si falla, se repite
  /// en la siguiente sincronización.
  Future<void> _registrar() async {
    if (_registrado || !_abierta) return;
    _registrado = true;
    try {
      final idioma = almacen.idioma;
      if (_idiomaServidor case final i? when i != idioma) {
        await servidor.actualizar('perfiles', cuentasNube.usuarioActual!.id, {'idioma': idioma});
        _idiomaServidor = idioma;
      }
      if (_push case final p?) {
        await _olvido;
        await p.pedirPermiso();
        final token = await p.registrar();
        if (_abierta) await servidor.rpc('registrar_dispositivo', {'token': token, 'plataforma': 'android'});
      }
    } on Exception catch (_) {
      _registrado = false;
    }
  }

  /// Sin sesión, este teléfono no debe recibir avisos (aunque se cerrara sin conexión).
  void olvidarMovil() => _olvido = _push?.olvidar().catchError((_) {}) ?? Future.value();

  // ---------------- Cola ----------------
  void _encolar(Fila op) {
    if (!_abierta) return;
    cola.add({...op, 'hora': DateTime.now().toIso8601String()});
    _revision++;
    unawaited(almacen.guardarAhora());
    almacen.notifyListeners();
    unawaited(sincronizar());
  }

  // [texto] es lo que se lee en la lista de cambios pendientes.
  void insertar(String tabla, Fila fila, String texto) => _encolar({
    'op': 'insertar',
    'tabla': tabla,
    'fila': {'empresa_id': cuentasNube.empresaActual!.id, ...fila},
    'texto': texto,
  });

  void actualizar(String tabla, String id, Fila fila, String texto) =>
      _encolar({'op': 'actualizar', 'tabla': tabla, 'id': id, 'fila': fila, 'texto': texto});

  void rpc(String funcion, Fila args, String texto) =>
      _encolar({'op': 'rpc', 'f': funcion, 'args': args, 'texto': texto});

  /// Sube una foto y devuelve su ruta. [carpeta] es `perfiles/ID` o `viajes/ID`.
  String subirFoto(String carpeta, Uint8List bytes, {String? nombre}) {
    final ruta = '${cuentasNube.empresaActual!.id}/$carpeta/${nombre ?? nuevoId()}';
    _fotos[ruta] = bytes;
    _encolar({'op': 'subir', 'ruta': ruta, 'texto': 'Foto'});
    unawaited(guardarArchivo(ruta, bytes));
    return ruta;
  }

  void borrarFoto(String ruta) => _encolar({'op': 'borrar', 'ruta': ruta, 'texto': 'Foto'});

  Future<void> _ejecutar(Fila op) async {
    // Sin sesión el servidor diría que no y se perdería el cambio: mejor esperar.
    if (servidor.sesion == null) throw const ErrorRed();
    switch (op['op']) {
      case 'insertar':
        await servidor.insertar(op['tabla'], Fila.from(op['fila']));
      case 'actualizar':
        await servidor.actualizar(op['tabla'], op['id'], Fila.from(op['fila']));
      case 'rpc':
        await servidor.rpc(op['f'], Fila.from(op['args']));
      case 'subir':
        final bytes = _fotos[op['ruta']] ?? await leerArchivo(op['ruta']);
        if (bytes != null) await servidor.subir(op['ruta'], bytes);
        await borrarArchivo(op['ruta']);
      case 'borrar':
        await servidor.borrar(op['ruta']);
    }
  }

  /// Fallos que solo dicen "eso ya estaba hecho" (se cortó la conexión antes de recibir el sí).
  bool _yaEstaba(Fila op, ErrorServidor e) =>
      e.codigo == 'ya_existe' ||
      (e.codigo == 'viaje_no_encontrado' && op['args']?['accion'] == 'rechazar' && op['reintento'] == true);

  Future<void>? _enCurso;

  /// Envía lo pendiente y trae los datos. Si ya se está haciendo, espera a que termine.
  Future<void> sincronizar() => _enCurso ??= _sincronizar().whenComplete(() => _enCurso = null);

  /// Agrupa varios avisos seguidos en una sola descarga.
  void sincronizarPronto() {
    _pronto?.cancel();
    if (reintento != null) _pronto = Timer(const Duration(seconds: 1), () => unawaited(sincronizar()));
  }

  Future<void> _sincronizar() async {
    if (!_abierta) return;
    var red = true;
    String? rechazo;
    try {
      do {
        while (cola.isNotEmpty) {
          final op = cola.first;
          try {
            await _ejecutar(op);
          } on ErrorServidor catch (e) {
            // El servidor no lo acepta: se descarta y la descarga devuelve los datos buenos.
            if (!_yaEstaba(op, e)) rechazo ??= mensajeDe(e.codigo);
          } on ErrorRed {
            op['reintento'] = true;
            rethrow;
          }
          cola.remove(op);
          unawaited(almacen.guardarAhora());
        }
      } while (_abierta && !await _bajar());
    } on ErrorRed {
      red = false;
    } on ErrorServidor {
      red = false; // la descarga no debería rechazarse nunca; se reintenta
    }
    if (rechazo != null) alAvisar?.call(rechazo);
    enLinea = red;
    if (red) unawaited(_registrar());
    almacen.notifyListeners();
  }

  // ---------------- Descarga ----------------
  /// Una descarga en marcha se repite: acaba de cambiar algo directamente en el servidor.
  void descartarBajada() => _revision++;

  /// false si mientras tanto cambió algo aquí y hay que volver a empezar.
  Future<bool> _bajar() async {
    final revision = _revision, sesion = servidor.sesion;
    if (sesion == null) throw const ErrorRed();
    final filas = await servidor.leerTodo();
    if (revision != _revision) return false;
    final yo = filas['perfiles']!.where((p) => p['auth_id'] == sesion).firstOrNull;
    if (yo == null) {
      // Sin perfil visible = la cuenta está desactivada.
      if (!_abierta) throw const ErrorServidor('no_autorizado');
      _expulsar();
      return true;
    }
    cuentasNube.ponerDatos(yo['id'], filas['empresas']!, filas['perfiles']!);
    final vistos = {for (final a in almacen.avisos) a.id};
    almacen.ponerDatos(yo, filas);
    _idiomaServidor = yo['idioma'];
    // Con la app abierta, el aviso se ve aunque el push no llegue.
    final nuevo = almacen.avisos.where((a) => !a.leido && !vistos.contains(a.id)).firstOrNull;
    if (!_primera && nuevo != null) alAvisar?.call('${nuevo.titulo} · ${nuevo.datos['codigo']}');
    _primera = false;
    _ultima = DateTime.now();
    unawaited(_bajarFotosDePerfil());
    return true;
  }

  // ---------------- Fotos ----------------
  final _fotos = <String, Uint8List>{};

  /// Foto por su ruta: la que aún no se ha subido, la ya vista o la del servidor. Null si no se puede.
  Future<Uint8List?> foto(String ruta) async {
    final local = _fotos[ruta] ?? await leerArchivo(ruta);
    if (local != null) return local;
    try {
      return _fotos[ruta] = await servidor.descargar(ruta);
    } on Exception {
      return null;
    }
  }

  Future<void> _bajarFotosDePerfil() async {
    var cambio = false;
    for (final Cuenta c in [
      ...almacen.choferes,
      if (cuentasNube.usuarioActual?.rol == Rol.propietario) almacen.admin,
    ]) {
      final ruta = c.fotoRuta;
      if (ruta == null || c.foto != null) continue;
      final bytes = await foto(ruta);
      if (bytes == null || c.fotoRuta != ruta) continue;
      c.foto = bytes;
      cambio = true;
    }
    if (cambio) almacen.notifyListeners();
  }
}
