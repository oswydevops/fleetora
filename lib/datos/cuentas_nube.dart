// Cuentas en Supabase. Guarda en memoria (y en el teléfono) a las personas y la empresa
// que ve esta sesión, para que las pantallas funcionen también sin conexión.
import 'modelos.dart';
import 'nube.dart';
import 'servidor.dart';

const kErrorCuentaLista = 'Tu cuenta ya está lista, pero se perdió la conexión. Inicia sesión para entrar';
const kErrorServidor = 'No se pudo completar. Inténtalo de nuevo en un momento';

/// Código corto del servidor -> mensaje para mostrar.
String mensajeDe(String codigo) =>
    const {
      'credenciales': kErrorCredenciales,
      'cuenta_desactivada': kErrorDesactivada,
      'codigo_no_existe': kErrorCodigoNoExiste,
      'codigo_vencido': kErrorCodigoVencido,
      'codigo_usado': kErrorCodigoUsado,
      'contacto_usado': kErrorIdentificadorUsado,
      'sin_contacto': kErrorSinContacto,
      'telefono_no_valido': kErrorTelefono,
      'correo_no_valido': kErrorCorreo,
      'clave_corta': kErrorClaveCorta,
      'clave_larga': 'La contraseña es demasiado larga',
      'clave_debil': 'Esa contraseña es muy fácil de adivinar. Elige otra',
      'demasiados_intentos': 'Demasiados intentos. Espera unos minutos y vuelve a probar',
      'datos_no_validos': 'Hay datos que no son válidos. Revísalos',
      'no_autorizado': 'No tienes permiso para hacer eso',
      'viaje_no_encontrado': 'Ese viaje ya no está disponible',
      'estado_no_valido': 'El viaje cambió de estado y esa acción ya no se puede hacer',
      'chofer_no_disponible': 'Ese chofer no está disponible',
      'camion_no_disponible': 'Ese camión no está disponible',
      'chofer_ocupado': 'El chofer o el camión ya está en otro viaje en marcha',
      'camion_en_viaje': 'El camión está en un viaje: su estado cambia solo',
      'duplicado': 'Ya existe un registro con esos datos',
      'archivo': 'No se pudo guardar la foto',
      'correo_no_disponible': 'El envío de correos todavía no está disponible',
      'correo_no_enviado': 'No se pudo enviar el correo. Inténtalo más tarde',
      'sin_correo': 'Esa cuenta no tiene correo',
      'correo_ya_confirmado': 'Tu correo ya está confirmado',
      'confirma_tu_correo': 'Para enviar correos, confirma antes el tuyo en tu perfil',
    }[codigo] ??
    kErrorServidor;

class ServicioCuentasNube extends ServicioCuentas {
  ServicioCuentasNube(this._servidor);
  final Servidor _servidor;

  /// La pone el almacén al conectarse.
  late Nube nube;

  final _empresas = <String, Empresa>{};
  final _usuarios = <String, Usuario>{};
  String? _yo;

  @override
  Usuario? get usuarioActual => _usuarios[_yo];
  @override
  Empresa? get empresaActual => _empresas[usuarioActual?.empresaId];
  @override
  Empresa empresa(String id) => _empresas[id]!;
  @override
  Usuario usuario(String id) => _usuarios[id]!;
  @override
  Usuario? buscarUsuario(String? id) => _usuarios[id];

  /// Hace una llamada y convierte sus fallos en un mensaje para la pantalla.
  Future<T> _pedir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ErrorRed {
      throw const ErrorCuenta(kErrorConexion);
    } on ErrorServidor catch (e) {
      throw ErrorCuenta(mensajeDe(e.codigo == 'duplicado' ? 'contacto_usado' : e.codigo));
    }
  }

  /// Abre la sesión y descarga los datos. Si se corta a medias, no deja la sesión colgada.
  Future<Usuario> _entrar(String accion, Fila datos, {bool nueva = false}) async {
    final r = await _pedir(() => _servidor.cuentas(accion, datos));
    try {
      await _servidor.abrirSesion(r['refresh_token'] as String);
      await nube.entrar();
      return usuarioActual!;
    } on Exception {
      await nube.salir();
      throw ErrorCuenta(nueva ? kErrorCuentaLista : kErrorConexion);
    }
  }

  @override
  Future<Usuario> crearEmpresa({
    required String nombreEmpresa,
    required Sede sede,
    required String nombre,
    String? telefono,
    String? correo,
    required String clave,
  }) => _entrar('crear_empresa', {
    'empresa': nombreEmpresa,
    'sede': sedeAMapa(sede),
    'nombre': nombre,
    'telefono': telefono,
    'correo': correo,
    'clave': clave,
  }, nueva: true);

  @override
  Future<Usuario> iniciarSesion(String identificador, String clave) =>
      _entrar('iniciar_sesion', {'identificador': identificador, 'clave': clave});

  @override
  Future<void> cerrarSesion() => nube.salir();

  @override
  Future<Usuario> crearChofer({required String nombre, String apellidos = '', String? telefono, String? correo}) async {
    final id = await _pedir(
      () => _servidor.rpc('crear_chofer', {
        'nombre': nombre,
        'apellidos': apellidos,
        'telefono': telefono,
        'correo': correo,
      }),
    );
    nube.descartarBajada();
    final u = Usuario(
      id: id as String,
      nombre: '$nombre $apellidos'.trim(),
      empresaId: empresaActual!.id,
      rol: Rol.chofer,
      telefono: telefono,
      correo: correo,
    );
    _usuarios[u.id] = u;
    notifyListeners();
    return u;
  }

  CodigoAcceso _codigo(Map<dynamic, dynamic> f, TipoCodigo tipo, String usuarioId) => CodigoAcceso(
    codigo: f['codigo'] as String,
    tipo: tipo,
    usuarioId: usuarioId,
    venceEn: DateTime.parse(f['vence_en'] as String).toLocal(),
  );

  Future<CodigoAcceso> _generar(String usuarioId, TipoCodigo tipo) async {
    final r = await _pedir(() => _servidor.rpc('generar_codigo', {'perfil': usuarioId, 'tipo': tipo.name})) as List;
    return _codigo(r.first as Map, tipo, usuarioId);
  }

  @override
  Future<CodigoAcceso> generarCodigoActivacion(String usuarioId) => _generar(usuarioId, TipoCodigo.activacion);

  @override
  Future<CodigoAcceso> generarCodigoRestablecimiento(String usuarioId) =>
      _generar(usuarioId, TipoCodigo.restablecimiento);

  @override
  Future<CodigoAcceso?> codigoActivacionVigente(String usuarioId) async {
    final r = await _pedir(() => _servidor.rpc('codigo_vigente', {'perfil': usuarioId})) as List;
    return r.isEmpty ? null : _codigo(r.first as Map, TipoCodigo.activacion, usuarioId);
  }

  @override
  Future<Usuario> validarCodigo(String codigo, TipoCodigo tipo) async {
    final r = await _pedir(() => _servidor.cuentas('ver_codigo', {'codigo': codigo}));
    final e = empresaDeFila(r['empresa'] as Fila);
    _empresas[e.id] = e;
    return Usuario(
      id: r['id'],
      nombre: r['nombre'],
      empresaId: e.id,
      rol: Rol.chofer,
      telefono: r['telefono'],
      correo: r['correo'],
    );
  }

  @override
  Future<Usuario> activarCuenta({required String codigo, String? telefono, String? correo, required String clave}) =>
      _entrar('activar', {'codigo': codigo, 'telefono': telefono, 'correo': correo, 'clave': clave}, nueva: true);

  @override
  Future<void> restablecerClave({required String codigo, required String clave}) =>
      _pedir(() => _servidor.cuentas('restablecer', {'codigo': codigo, 'clave': clave}));

  @override
  Future<void> pedirRestablecimiento(String correo) =>
      _pedir(() => _servidor.cuentas('pedir_restablecimiento', {'correo': correo}));

  @override
  Future<void> enviarConfirmacion() async {
    try {
      await _pedir(() => _servidor.cuentas('pedir_confirmacion', {}));
    } on ErrorCuenta catch (e) {
      // Lo confirmó desde otro teléfono.
      if (e.mensaje == mensajeDe('correo_ya_confirmado')) _confirmado();
      rethrow;
    }
  }

  @override
  Future<void> confirmarCorreo(String codigo) async {
    await _pedir(() => _servidor.cuentas('confirmar_correo', {'codigo': codigo}));
    _confirmado();
  }

  void _confirmado() {
    nube.descartarBajada();
    usuarioActual?.correoConfirmado = true;
    notifyListeners();
  }

  @override
  Future<void> enviarCodigo(CodigoAcceso codigo) =>
      _pedir(() => _servidor.cuentas('enviar_codigo', {'perfil': codigo.usuarioId, 'tipo': codigo.tipo.name}));

  Future<void> _activar(String usuarioId, String funcion, EstadoCuenta estado) async {
    await _pedir(() => _servidor.rpc(funcion, {'perfil': usuarioId}));
    nube.descartarBajada();
    usuario(usuarioId).estado = estado;
    notifyListeners();
    nube.sincronizarPronto(); // trae el estado definitivo (puede volver a "pendiente")
  }

  @override
  Future<void> desactivar(String usuarioId) => _activar(usuarioId, 'desactivar_chofer', EstadoCuenta.inactiva);
  @override
  Future<void> reactivar(String usuarioId) => _activar(usuarioId, 'reactivar_chofer', EstadoCuenta.activa);

  @override
  Future<void> actualizarContacto(
    String usuarioId, {
    String? nombre,
    String? apellidos,
    String? telefono,
    String? correo,
  }) async {
    final u = usuario(usuarioId);
    final fila = {
      'nombre': ?nombre,
      if (nombre != null) 'apellidos': apellidos ?? '',
      'telefono': telefono,
      'correo': correo,
    };
    if (telefono == u.telefono && correo == u.correo) {
      nube.actualizar('perfiles', usuarioId, fila, 'Datos del perfil');
    } else {
      // El teléfono y el correo son únicos en todo el sistema: hay que preguntarlo al momento.
      await _pedir(() => _servidor.actualizar('perfiles', usuarioId, fila));
      nube.descartarBajada();
    }
    if (correo != u.correo) u.correoConfirmado = false;
    u
      ..telefono = telefono
      ..correo = correo;
    if (nombre != null) u.nombre = '$nombre ${apellidos ?? ''}'.trim();
    notifyListeners();
  }

  @override
  void actualizarEmpresa(Empresa empresa) {
    _empresas[empresa.id] = empresa;
    final s = empresa.sede;
    nube.actualizar('empresas', empresa.id, {
      'nombre': empresa.nombre,
      'provincia': s.provincia,
      'municipio': s.municipio,
      'direccion': s.direccion,
      'zona_horaria': s.zonaHoraria,
      'moneda': s.moneda,
    }, 'Datos de la empresa');
    notifyListeners();
  }

  // ---------------- Lo que llega del servidor ----------------
  static Empresa empresaDeFila(Fila f) => Empresa(
    id: f['id'],
    nombre: f['nombre'],
    sede: Sede(
      pais: f['pais'],
      provincia: f['provincia'],
      municipio: f['municipio'],
      direccion: f['direccion'],
      zonaHoraria: f['zona_horaria'],
      moneda: f['moneda'],
    ),
  );

  /// Actualiza en su sitio: las pantallas abiertas conservan sus objetos.
  void ponerDatos(String yo, List<Fila> empresas, List<Fila> perfiles) {
    for (final f in empresas) {
      final e = empresaDeFila(f), previa = _empresas[e.id];
      if (previa == null) {
        _empresas[e.id] = e;
      } else {
        previa
          ..nombre = e.nombre
          ..sede = e.sede;
      }
    }
    _usuarios.removeWhere((id, _) => !perfiles.any((p) => p['id'] == id));
    for (final p in perfiles) {
      final u = _usuarios.putIfAbsent(
        p['id'],
        () => Usuario(id: p['id'], nombre: '', empresaId: p['empresa_id'], rol: Rol.values.byName(p['rol'])),
      );
      u
        ..nombre = p['nombre_completo']
        ..telefono = p['telefono']
        ..correo = p['correo']
        ..correoConfirmado = p['correo_confirmado']
        ..estado = EstadoCuenta.values.byName(p['estado']);
    }
    _yo = yo;
  }

  void olvidarTodo() {
    _yo = null;
    _usuarios.clear();
    _empresas.clear();
    notifyListeners();
  }

  @override
  Map<String, dynamic> aJson() => {
    'yo': _yo,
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
          'correoConfirmado': u.correoConfirmado,
          'empresaId': u.empresaId,
          'rol': u.rol.name,
          'estado': u.estado.name,
        },
    ],
  };

  @override
  void cargarJson(Map<String, dynamic> j) {
    for (final e in j['empresas'] as List) {
      _empresas[e['id']] = Empresa(id: e['id'], nombre: e['nombre'], sede: sedeDeMapa(e['sede']));
    }
    for (final u in j['usuarios'] as List) {
      _usuarios[u['id']] = Usuario(
        id: u['id'],
        nombre: u['nombre'],
        telefono: u['telefono'],
        correo: u['correo'],
        correoConfirmado: u['correoConfirmado'] ?? true, // la siguiente descarga trae el dato bueno
        empresaId: u['empresaId'],
        rol: Rol.values.byName(u['rol']),
        estado: EstadoCuenta.values.byName(u['estado']),
      );
    }
    _yo = j['yo'];
  }
}
