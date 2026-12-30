// Cuentas de la app: empresas, usuarios (Propietario y choferes), inicio de sesión y
// códigos de activación / restablecimiento.
//
// Las pantallas solo conocen [ServicioCuentas]. La app usa ServicioCuentasNube
// (cuentas_nube.dart); [ServicioCuentasLocal] es para los tests y la demostración
// sin servidor (flutter run --dart-define=DEMO=true).
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'modelos.dart';

// ------------------------------------------------------------------ Modelos

enum Rol { propietario, chofer }

enum EstadoCuenta {
  pendiente('Pendiente de activar'),
  activa('Activo'),
  inactiva('Inactivo');

  const EstadoCuenta(this.nombre);

  /// Texto en español; las pantallas lo traducen con tr().
  final String nombre;
}

enum TipoCodigo { activacion, restablecimiento }

/// La empresa dueña de la flota. País, moneda y zona horaria salen de su sede.
class Empresa {
  Empresa({required this.id, required this.nombre, this.sede = const Sede()});

  final String id;
  String nombre;

  /// País, provincia, municipio, dirección, zona horaria y moneda.
  Sede sede;

  String get pais => sede.pais;
  String get moneda => sede.moneda;
  String get zonaHoraria => sede.zonaHoraria;
}

class Usuario {
  Usuario({
    required this.id,
    required this.nombre,
    required this.empresaId,
    required this.rol,
    this.telefono,
    this.correo,
    this.claveHash,
    this.sal,
    this.estado = EstadoCuenta.pendiente,
    this.correoConfirmado = true,
  });

  final String id;
  String nombre;

  /// Normalizados: teléfono sin espacios ni guiones ("+5355550107"), correo en minúsculas.
  String? telefono, correo;

  /// En la nube, si ya escribió el código que le llegó. Sin servidor no hay correos: siempre true.
  bool correoConfirmado;

  /// Hash de la contraseña y su sal. Null mientras la cuenta está pendiente de activar.
  String? claveHash, sal;
  final String empresaId;
  final Rol rol;
  EstadoCuenta estado;

  /// "+5355550107 · ana@correo.com", lo que haya.
  String get contacto => [telefono, correo].whereType<String>().join(' · ');
}

class CodigoAcceso {
  CodigoAcceso({
    required this.codigo,
    required this.tipo,
    required this.usuarioId,
    required this.venceEn,
    this.usado = false,
  });

  /// Normalizado: 6 caracteres en mayúsculas, sin guion.
  final String codigo;
  final TipoCodigo tipo;
  final String usuarioId;
  final DateTime venceEn;

  /// Usado o anulado (al reenviar se anula el anterior).
  bool usado;

  /// "ABC-DEF"
  String get visible => formatearCodigo(codigo);
}

/// Error de cuentas con un mensaje listo para mostrar (en español; se traduce con tr()).
class ErrorCuenta implements Exception {
  const ErrorCuenta(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

// Mensajes de error (también son las claves de traducción).
const kErrorCredenciales = 'Teléfono, correo o contraseña incorrectos';
const kErrorDesactivada = 'Tu cuenta está desactivada. Habla con tu empresa';
const kErrorCodigoNoExiste = 'Ese código no existe. Revisa que esté bien escrito';
const kErrorCodigoVencido = 'Ese código ha vencido. Pide uno nuevo a tu empresa';
const kErrorCodigoUsado = 'Ese código ya se usó. Pide uno nuevo a tu empresa';
const kErrorIdentificadorUsado = 'Ese teléfono o correo ya pertenece a otra cuenta';
const kErrorSinContacto = 'Escribe un teléfono o un correo';
const kErrorTelefono = 'Escribe un número de teléfono válido';
const kErrorCorreo = 'Escribe un correo válido';
const kErrorClaveCorta = 'La contraseña debe tener al menos 8 caracteres';
const kErrorConexion = 'No hay conexión. Revisa tu Internet e inténtalo de nuevo';
const kErrorClavesDistintas = 'Las contraseñas no coinciden';

// ------------------------------------------------------------------ Validación

/// Quita espacios, guiones, puntos y paréntesis. Acepta "+" y prefijo de país.
String normalizarTelefono(String t) => t.trim().replaceAll(RegExp(r'[\s\-().]'), '');

String normalizarCorreo(String c) => c.trim().toLowerCase();

bool telefonoValido(String t) => RegExp(r'^\+?\d{7,15}$').hasMatch(normalizarTelefono(t));

/// Debe tener "@" y un punto en el dominio.
bool correoValido(String c) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizarCorreo(c));

/// "ana@x.com" o "+53 5 555" -> forma con la que se guarda y se busca.
String normalizarIdentificador(String id) => id.contains('@') ? normalizarCorreo(id) : normalizarTelefono(id);

/// Un teléfono que solo tiene el prefijo del país ("+53 ") cuenta como vacío.
String? telefonoOVacio(String texto, {String prefijo = ''}) {
  final t = normalizarTelefono(texto);
  if (t.isEmpty || t == normalizarTelefono(prefijo)) return null;
  return t;
}

String? correoOVacio(String texto) {
  final c = normalizarCorreo(texto);
  return c.isEmpty ? null : c;
}

/// Revisa teléfono y correo (al menos uno, y bien escritos). Devuelve el error o null.
String? validarContacto({String? telefono, String? correo}) {
  if (telefono == null && correo == null) return kErrorSinContacto;
  if (telefono != null && !telefonoValido(telefono)) return kErrorTelefono;
  if (correo != null && !correoValido(correo)) return kErrorCorreo;
  return null;
}

String? validarClave(String clave, String repetida) {
  if (clave.length < 8) return kErrorClaveCorta;
  if (clave != repetida) return kErrorClavesDistintas;
  return null;
}

// ------------------------------------------------------------------ Códigos

/// Sin los caracteres que se confunden: 0, O, 1, I, L.
const kAlfabetoCodigos = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const kDuracionActivacion = Duration(days: 7);
const kDuracionRestablecimiento = Duration(hours: 24);

/// " abc-def " -> "ABCDEF". Acepta minúsculas, y el guion y los espacios son opcionales.
String normalizarCodigo(String texto) => texto.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');

/// "ABCDEF" -> "ABC-DEF"
String formatearCodigo(String codigo) {
  final c = normalizarCodigo(codigo);
  return c.length == 6 ? '${c.substring(0, 3)}-${c.substring(3)}' : c;
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// 14/12/2026
String fechaCorta(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}/${d.year}';

/// 14/12/2026 18:30
String fechaHora(DateTime d) => '${fechaCorta(d)} ${_dos(d.hour)}:${_dos(d.minute)}';

// ------------------------------------------------------------------ Servicio

/// Lo que las pantallas pueden hacer con las cuentas. Los métodos que fallan lanzan
/// [ErrorCuenta] con el mensaje que hay que mostrar.
abstract class ServicioCuentas extends ChangeNotifier {
  /// Usuario con la sesión abierta, o null.
  Usuario? get usuarioActual;

  /// Empresa del usuario con la sesión abierta, o null.
  Empresa? get empresaActual;

  Empresa empresa(String id);
  Usuario usuario(String id);
  Usuario? buscarUsuario(String? id);

  /// Alta de una empresa nueva con su Propietario, que queda con la sesión abierta.
  Future<Usuario> crearEmpresa({
    required String nombreEmpresa,
    required Sede sede,
    required String nombre,
    String? telefono,
    String? correo,
    required String clave,
  });

  /// Entra con teléfono o correo. Si falla, el mensaje no dice qué dato estaba mal.
  Future<Usuario> iniciarSesion(String identificador, String clave);
  Future<void> cerrarSesion();

  /// Crea un chofer en la empresa actual, pendiente de activar.
  Future<Usuario> crearChofer({required String nombre, String apellidos = '', String? telefono, String? correo});

  /// Nuevo código de activación (7 días). Anula los anteriores sin usar.
  Future<CodigoAcceso> generarCodigoActivacion(String usuarioId);

  /// Código de activación vigente del usuario, si lo hay.
  Future<CodigoAcceso?> codigoActivacionVigente(String usuarioId);

  /// Comprueba un código y devuelve su usuario. Lanza el error que corresponda.
  Future<Usuario> validarCodigo(String codigo, TipoCodigo tipo);

  /// Activa la cuenta con su código: guarda el contacto y la contraseña y abre la sesión.
  Future<Usuario> activarCuenta({required String codigo, String? telefono, String? correo, required String clave});

  /// Nuevo código de restablecimiento (24 horas). Anula los anteriores sin usar.
  Future<CodigoAcceso> generarCodigoRestablecimiento(String usuarioId);
  Future<void> restablecerClave({required String codigo, required String clave});

  // ---------------- Correos ----------------
  /// Envía un código para cambiar la contraseña, si ese correo es de una cuenta y está confirmado.
  /// No dice si lo es.
  Future<void> pedirRestablecimiento(String correo);

  /// Envía a quien tiene la sesión un código para confirmar su correo.
  Future<void> enviarConfirmacion();
  Future<void> confirmarCorreo(String codigo);

  /// Envía por correo a un chofer el código que se le acaba de generar.
  Future<void> enviarCodigo(CodigoAcceso codigo);

  /// Desactivar impide entrar; nunca borra el historial.
  Future<void> desactivar(String usuarioId);
  Future<void> reactivar(String usuarioId);

  /// Cambia nombre, teléfono o correo comprobando que no estén en otra cuenta.
  Future<void> actualizarContacto(
    String usuarioId, {
    String? nombre,
    String? apellidos,
    String? telefono,
    String? correo,
  });

  /// Guarda los cambios de una empresa (nombre o sede).
  void actualizarEmpresa(Empresa empresa);

  // Copia en el teléfono (la usa el almacén).
  Map<String, dynamic> aJson();
  void cargarJson(Map<String, dynamic> j);
}

/// Implementación en memoria (y guardada en el teléfono por el almacén).
class ServicioCuentasLocal extends ServicioCuentas {
  ServicioCuentasLocal({bool conDemo = true, DateTime Function()? reloj, Random? azar})
    : _reloj = reloj ?? DateTime.now,
      _azar = azar ?? Random.secure() {
    if (conDemo) _crearDemo();
  }

  final DateTime Function() _reloj;
  final Random _azar;
  final _empresas = <String, Empresa>{};
  final _usuarios = <String, Usuario>{};
  final _codigos = <CodigoAcceso>[];
  String? _sesion;

  @override
  Usuario? get usuarioActual => _usuarios[_sesion];

  @override
  Empresa? get empresaActual => _empresas[usuarioActual?.empresaId];

  @override
  Empresa empresa(String id) => _empresas[id]!;

  @override
  Usuario usuario(String id) => _usuarios[id]!;

  @override
  Usuario? buscarUsuario(String? id) => _usuarios[id];

  /// Usuarios de una empresa (para pruebas y depuración).
  Iterable<Usuario> usuariosDe(String empresaId) => _usuarios.values.where((u) => u.empresaId == empresaId);

  // ---------------- Contraseñas ----------------
  // Aquí basta un SHA-256 con sal para no guardar la contraseña en texto plano.
  // En producción el hash lo hace el backend con bcrypt o argon2; la app nunca lo guarda.
  String _nuevaSal() => base64Encode(List.generate(16, (_) => _azar.nextInt(256)));

  static String _hash(String clave, String sal) => sha256.convert(utf8.encode('$sal:$clave')).toString();

  void _ponerClave(Usuario u, String clave) {
    u.sal = _nuevaSal();
    u.claveHash = _hash(clave, u.sal!);
  }

  bool _claveCorrecta(Usuario u, String clave) =>
      u.claveHash != null && u.sal != null && _hash(clave, u.sal!) == u.claveHash;

  // ---------------- Identificadores ----------------
  String _id(String prefijo) => '$prefijo-${_reloj().microsecondsSinceEpoch}-${_azar.nextInt(1 << 20)}';

  Usuario? _porIdentificador(String id) {
    final n = normalizarIdentificador(id);
    if (n.isEmpty) return null;
    for (final u in _usuarios.values) {
      if (u.telefono == n || u.correo == n) return u;
    }
    return null;
  }

  /// Valida y normaliza teléfono y correo; comprueba que no los use otra cuenta.
  ({String? telefono, String? correo}) _contactoValido(String? telefono, String? correo, {String? exceptoId}) {
    final t = (telefono == null || telefono.trim().isEmpty) ? null : normalizarTelefono(telefono);
    final c = (correo == null || correo.trim().isEmpty) ? null : normalizarCorreo(correo);
    final error = validarContacto(telefono: t, correo: c);
    if (error != null) throw ErrorCuenta(error);
    for (final dato in [t, c].whereType<String>()) {
      final otro = _porIdentificador(dato);
      if (otro != null && otro.id != exceptoId) throw const ErrorCuenta(kErrorIdentificadorUsado);
    }
    return (telefono: t, correo: c);
  }

  void _comprobarClave(String clave) {
    if (clave.length < 8) throw const ErrorCuenta(kErrorClaveCorta);
  }

  // ---------------- Empresa y sesión ----------------
  @override
  Future<Usuario> crearEmpresa({
    required String nombreEmpresa,
    required Sede sede,
    required String nombre,
    String? telefono,
    String? correo,
    required String clave,
  }) async {
    final contacto = _contactoValido(telefono, correo);
    _comprobarClave(clave);
    final e = Empresa(id: _id('emp'), nombre: nombreEmpresa.trim(), sede: sede);
    final u = Usuario(
      id: _id('usr'),
      nombre: nombre.trim(),
      empresaId: e.id,
      rol: Rol.propietario,
      telefono: contacto.telefono,
      correo: contacto.correo,
      estado: EstadoCuenta.activa,
    );
    _ponerClave(u, clave);
    _empresas[e.id] = e;
    _usuarios[u.id] = u;
    _sesion = u.id;
    notifyListeners();
    return u;
  }

  @override
  Future<Usuario> iniciarSesion(String identificador, String clave) async {
    final u = _porIdentificador(identificador);
    if (u == null || !_claveCorrecta(u, clave)) throw const ErrorCuenta(kErrorCredenciales);
    // Solo se dice que está desactivada si la contraseña era correcta.
    if (u.estado == EstadoCuenta.inactiva) throw const ErrorCuenta(kErrorDesactivada);
    if (u.estado != EstadoCuenta.activa) throw const ErrorCuenta(kErrorCredenciales);
    _sesion = u.id;
    notifyListeners();
    return u;
  }

  @override
  Future<void> cerrarSesion() async {
    _sesion = null;
    notifyListeners();
  }

  // ---------------- Choferes ----------------
  @override
  Future<Usuario> crearChofer({required String nombre, String apellidos = '', String? telefono, String? correo}) async {
    final empresa = empresaActual;
    if (empresa == null || usuarioActual?.rol != Rol.propietario) {
      throw StateError('Solo el Propietario puede crear choferes');
    }
    final contacto = _contactoValido(telefono, correo);
    final u = Usuario(
      id: _id('usr'),
      nombre: '$nombre $apellidos'.trim(),
      empresaId: empresa.id,
      rol: Rol.chofer,
      telefono: contacto.telefono,
      correo: contacto.correo,
    );
    _usuarios[u.id] = u;
    notifyListeners();
    return u;
  }

  // ---------------- Códigos ----------------
  String _codigoNuevo() {
    while (true) {
      final c = List.generate(6, (_) => kAlfabetoCodigos[_azar.nextInt(kAlfabetoCodigos.length)]).join();
      if (!_codigos.any((x) => x.codigo == c)) return c;
    }
  }

  CodigoAcceso _generar(String usuarioId, TipoCodigo tipo, Duration duracion, [String? fijo]) {
    for (final c in _codigos) {
      if (c.usuarioId == usuarioId && c.tipo == tipo) c.usado = true; // anula los anteriores
    }
    final codigo = CodigoAcceso(
      codigo: fijo ?? _codigoNuevo(),
      tipo: tipo,
      usuarioId: usuarioId,
      venceEn: _reloj().add(duracion),
    );
    _codigos.add(codigo);
    notifyListeners();
    return codigo;
  }

  @override
  Future<CodigoAcceso> generarCodigoActivacion(String usuarioId) async {
    if (usuario(usuarioId).estado != EstadoCuenta.pendiente) throw StateError('La cuenta ya está activada');
    return _generar(usuarioId, TipoCodigo.activacion, kDuracionActivacion);
  }

  @override
  Future<CodigoAcceso?> codigoActivacionVigente(String usuarioId) async {
    for (final c in _codigos.reversed) {
      if (c.usuarioId == usuarioId && c.tipo == TipoCodigo.activacion && !c.usado && c.venceEn.isAfter(_reloj())) {
        return c;
      }
    }
    return null;
  }

  @override
  Future<CodigoAcceso> generarCodigoRestablecimiento(String usuarioId) async {
    if (usuario(usuarioId).estado != EstadoCuenta.activa) throw StateError('La cuenta no está activa');
    return _generar(usuarioId, TipoCodigo.restablecimiento, kDuracionRestablecimiento);
  }

  CodigoAcceso _comprobarCodigo(String texto, TipoCodigo tipo) {
    final n = normalizarCodigo(texto);
    final c = _codigos.where((x) => x.codigo == n && x.tipo == tipo).lastOrNull;
    if (c == null) throw const ErrorCuenta(kErrorCodigoNoExiste);
    if (c.usado) throw const ErrorCuenta(kErrorCodigoUsado);
    if (!c.venceEn.isAfter(_reloj())) throw const ErrorCuenta(kErrorCodigoVencido);
    if (usuario(c.usuarioId).estado == EstadoCuenta.inactiva) throw const ErrorCuenta(kErrorDesactivada);
    return c;
  }

  @override
  Future<Usuario> validarCodigo(String codigo, TipoCodigo tipo) async =>
      usuario(_comprobarCodigo(codigo, tipo).usuarioId);

  @override
  Future<Usuario> activarCuenta({
    required String codigo,
    String? telefono,
    String? correo,
    required String clave,
  }) async {
    final c = _comprobarCodigo(codigo, TipoCodigo.activacion);
    final u = usuario(c.usuarioId);
    final contacto = _contactoValido(telefono, correo, exceptoId: u.id);
    _comprobarClave(clave);
    u
      ..telefono = contacto.telefono
      ..correo = contacto.correo
      ..estado = EstadoCuenta.activa;
    _ponerClave(u, clave);
    c.usado = true;
    _sesion = u.id;
    notifyListeners();
    return u;
  }

  @override
  Future<void> restablecerClave({required String codigo, required String clave}) async {
    final c = _comprobarCodigo(codigo, TipoCodigo.restablecimiento);
    _comprobarClave(clave);
    _ponerClave(usuario(c.usuarioId), clave);
    c.usado = true;
    notifyListeners();
  }

  // ---------------- Altas y bajas ----------------
  // La demostración sin servidor no envía correos.
  @override
  Future<void> pedirRestablecimiento(String correo) async {}
  @override
  Future<void> enviarConfirmacion() async {}
  @override
  Future<void> confirmarCorreo(String codigo) async {}
  @override
  Future<void> enviarCodigo(CodigoAcceso codigo) async {}

  @override
  Future<void> desactivar(String usuarioId) async {
    final u = usuario(usuarioId);
    if (u.rol == Rol.propietario) throw StateError('El Propietario no se puede desactivar');
    u.estado = EstadoCuenta.inactiva;
    if (_sesion == u.id) _sesion = null;
    notifyListeners();
  }

  @override
  Future<void> reactivar(String usuarioId) async {
    final u = usuario(usuarioId);
    // Si nunca llegó a crear su contraseña, vuelve a quedar pendiente de activar.
    u.estado = u.claveHash == null ? EstadoCuenta.pendiente : EstadoCuenta.activa;
    notifyListeners();
  }

  @override
  Future<void> actualizarContacto(
    String usuarioId, {
    String? nombre,
    String? apellidos,
    String? telefono,
    String? correo,
  }) async {
    final u = usuario(usuarioId);
    final contacto = _contactoValido(telefono, correo, exceptoId: u.id);
    u
      ..telefono = contacto.telefono
      ..correo = contacto.correo;
    if (nombre != null && nombre.trim().isNotEmpty) u.nombre = '$nombre ${apellidos ?? ''}'.trim();
    notifyListeners();
  }

  @override
  void actualizarEmpresa(Empresa empresa) {
    _empresas[empresa.id] = empresa;
    notifyListeners();
  }

  // ---------------- Datos de demostración ----------------
  static const idDemo = 'emp-transcaribe';

  void _crearDemo() {
    _empresas[idDemo] = Empresa(
      id: idDemo,
      nombre: 'TransCaribe',
      sede: const Sede(direccion: 'Calle 23 e/ J y K, Vedado'),
    );
    Usuario alta(String id, String nombre, Rol rol, EstadoCuenta estado, {String? telefono, String? correo}) {
      final u = Usuario(
        id: id,
        nombre: nombre,
        empresaId: idDemo,
        rol: rol,
        telefono: telefono,
        correo: correo,
        estado: estado,
      );
      if (estado != EstadoCuenta.pendiente) _ponerClave(u, 'demo1234');
      return _usuarios[id] = u;
    }

    alta('usr-laura', 'Laura Méndez', Rol.propietario, EstadoCuenta.activa, correo: 'laura.mendez@transcaribe.example');
    alta('usr-ana', 'Ana Gómez', Rol.chofer, EstadoCuenta.activa, telefono: '+5355550107');
    alta('usr-carlos', 'Carlos Pérez', Rol.chofer, EstadoCuenta.activa, telefono: '+5355550108');
    alta('usr-luis', 'Luis Ramos', Rol.chofer, EstadoCuenta.pendiente);
    alta('usr-marta', 'Marta Díaz', Rol.chofer, EstadoCuenta.inactiva, telefono: '+5355550110');
    // Código fijo para probar la activación. Lleva una "L", que los códigos generados no usan.
    _generar('usr-luis', TipoCodigo.activacion, kDuracionActivacion, 'FLTRMS');
  }

  // ---------------- Guardado en el teléfono (lo usa el almacén) ----------------
  @override
  Map<String, dynamic> aJson() => {
    'sesion': _sesion,
    'empresas': [
      for (final e in _empresas.values) {'id': e.id, 'nombre': e.nombre, 'sede': sedeAMapa(e.sede)},
    ],
    'usuarios': [
      for (final u in _usuarios.values)
        {
          'id': u.id,
          'nombre': u.nombre,
          'telefono': u.telefono,
          'correo': u.correo,
          'claveHash': u.claveHash,
          'sal': u.sal,
          'empresaId': u.empresaId,
          'rol': u.rol.name,
          'estado': u.estado.name,
        },
    ],
    'codigos': [
      for (final c in _codigos)
        {
          'codigo': c.codigo,
          'tipo': c.tipo.name,
          'usuarioId': c.usuarioId,
          'venceEn': c.venceEn.toIso8601String(),
          'usado': c.usado,
        },
    ],
  };

  @override
  void cargarJson(Map<String, dynamic> j) {
    _empresas
      ..clear()
      ..addEntries([
        for (final e in (j['empresas'] as List? ?? const []))
          MapEntry(e['id'] as String, Empresa(id: e['id'], nombre: e['nombre'] ?? '', sede: sedeDeMapa(e['sede']))),
      ]);
    _usuarios
      ..clear()
      ..addEntries([
        for (final u in (j['usuarios'] as List? ?? const []))
          MapEntry(
            u['id'] as String,
            Usuario(
              id: u['id'],
              nombre: u['nombre'] ?? '',
              telefono: u['telefono'],
              correo: u['correo'],
              claveHash: u['claveHash'],
              sal: u['sal'],
              empresaId: u['empresaId'] ?? '',
              rol: Rol.values.firstWhere((r) => r.name == u['rol'], orElse: () => Rol.chofer),
              estado: EstadoCuenta.values.firstWhere(
                (s) => s.name == u['estado'],
                orElse: () => EstadoCuenta.pendiente,
              ),
            ),
          ),
      ]);
    _codigos
      ..clear()
      ..addAll([
        for (final c in (j['codigos'] as List? ?? const []))
          CodigoAcceso(
            codigo: c['codigo'],
            tipo: TipoCodigo.values.firstWhere((t) => t.name == c['tipo'], orElse: () => TipoCodigo.activacion),
            usuarioId: c['usuarioId'],
            venceEn: DateTime.tryParse(c['venceEn'] ?? '') ?? _reloj(),
            usado: c['usado'] ?? false,
          ),
      ]);
    // Una sesión guardada solo vale si la cuenta sigue activa.
    final s = j['sesion'] as String?;
    _sesion = _usuarios[s]?.estado == EstadoCuenta.activa ? s : null;
    notifyListeners();
  }
}

/// Instancia única que usan todas las pantallas. main.dart pone aquí la de la nube.
ServicioCuentas cuentas = ServicioCuentasLocal();

/// Sede <-> mapa (para guardar). Se define aquí para no depender de persistencia.dart.
Map<String, dynamic> sedeAMapa(Sede s) => {
  'pais': s.pais,
  'provincia': s.provincia,
  'municipio': s.municipio,
  'direccion': s.direccion,
  'zonaHoraria': s.zonaHoraria,
  'moneda': s.moneda,
};

Sede sedeDeMapa(Object? m) {
  if (m is! Map) return const Sede();
  const d = Sede();
  return Sede(
    pais: m['pais'] ?? d.pais,
    provincia: m['provincia'] ?? d.provincia,
    municipio: m['municipio'] ?? d.municipio,
    direccion: m['direccion'] ?? d.direccion,
    zonaHoraria: m['zonaHoraria'] ?? d.zonaHoraria,
    moneda: m['moneda'] ?? d.moneda,
  );
}
