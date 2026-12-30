// "Base de datos" de la app con los datos de ejemplo del prototipo.
// Cada empresa tiene su propia flota (camiones, choferes, viajes...); las pantallas
// ven siempre la de la empresa con la sesión abierta. Las cuentas y la sesión están
// en cuentas.dart. Cada cambio se guarda en el teléfono (ver persistencia.dart) y se
// envía al servidor (ver nube.dart).
import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import 'modelos.dart';
import 'nube.dart';
import 'persistencia.dart';

/// Los datos de la flota de una empresa.
class DatosFlota {
  DatosFlota({
    List<Cliente>? clientes,
    List<Camion>? camiones,
    List<Chofer>? choferes,
    List<Viaje>? viajes,
    List<Incidencia>? incidencias,
    List<Gasto>? gastos,
    List<Aviso>? avisos,
    this.fotoPropietario,
    this.fotoRutaPropietario,
    this.nombrePropietario = '',
    this.apellidosPropietario = '',
    this.documentoPropietario = '',
    this.demo = false,
  }) : clientes = clientes ?? [],
       camiones = camiones ?? [],
       choferes = choferes ?? [],
       viajes = viajes ?? [],
       incidencias = incidencias ?? [],
       gastos = gastos ?? [],
       avisos = avisos ?? [];

  final List<Cliente> clientes;
  final List<Camion> camiones;
  final List<Chofer> choferes;
  final List<Viaje> viajes;
  final List<Incidencia> incidencias;
  final List<Gasto> gastos;

  /// Los más nuevos primero.
  final List<Aviso> avisos;
  Uint8List? fotoPropietario;
  String? fotoRutaPropietario;

  /// Nombre y apellidos por separado del Propietario (vacíos = se sacan de su nombre completo)
  /// y su documento de identidad (carnet, CURP o ID según el país; opcional).
  String nombrePropietario, apellidosPropietario, documentoPropietario;

  /// La flota de ejemplo muestra cifras de resumen mayores que lo que lista.
  final bool demo;
}

/// Perfil del Propietario: une su [Usuario], su [Empresa] (la sede) y su foto.
class Administrador implements Cuenta {
  Administrador(this.usuario, this._flota);
  final Usuario usuario;
  final DatosFlota _flota;

  Empresa get empresa => cuentas.empresa(usuario.empresaId);

  /// Nombre completo, tal como lo ven los demás ("Laura Méndez").
  String get nombre => usuario.nombre;

  /// Solo el nombre de pila: "Laura". Si aún no lo ha separado, la primera palabra del nombre completo.
  String get nombrePila {
    if (_flota.nombrePropietario.isNotEmpty) return _flota.nombrePropietario;
    return usuario.nombre.trim().split(RegExp(r'\s+')).first;
  }

  /// Apellidos: "Méndez". Si aún no los ha separado, el resto del nombre completo.
  String get apellidos {
    if (_flota.nombrePropietario.isNotEmpty) return _flota.apellidosPropietario;
    final partes = usuario.nombre.trim().split(RegExp(r'\s+'));
    return partes.skip(1).join(' ');
  }

  /// Guarda nombre y apellidos por separado (el nombre completo se cambia en su cuenta).
  void separarNombre(String nombre, String apellidos) {
    _flota
      ..nombrePropietario = nombre
      ..apellidosPropietario = apellidos;
  }

  String get documento => _flota.documentoPropietario;
  set documento(String valor) => _flota.documentoPropietario = valor;

  @override
  String? get usuarioId => usuario.id;
  @override
  String get nombreCompleto => usuario.nombre;
  @override
  String get telefono => usuario.telefono ?? '';
  @override
  String get correo => usuario.correo ?? '';
  @override
  Uint8List? get foto => _flota.fotoPropietario;
  @override
  set foto(Uint8List? valor) => _flota.fotoPropietario = valor;
  @override
  String? get fotoRuta => _flota.fotoRutaPropietario;
  @override
  set fotoRuta(String? valor) => _flota.fotoRutaPropietario = valor;

  /// La sede del Propietario es la de su empresa (país, moneda, zona horaria...).
  @override
  Sede get sede => empresa.sede;
  set sede(Sede valor) => cuentas.actualizarEmpresa(empresa..sede = valor);
}

class Almacen extends ChangeNotifier {
  Almacen() {
    // Cualquier cambio en las cuentas (sesión, altas, bajas) redibuja y se guarda.
    cuentas.addListener(notifyListeners);
  }

  /// Preferencias de la app: idioma, unidades, GPS, notificaciones.
  final ajustes = <String, String>{'idioma': 'es', 'unidades': 'km · kg', 'gps': 'Cada 20 s', 'notificaciones': 'si'};

  String get idioma => ajustes['idioma']!;

  /// Carga el paquete del idioma y redibuja toda la app en ese idioma.
  Future<void> cambiarIdioma(String codigo) async {
    await cargarIdioma(codigo);
    guardar(() => ajustes['idioma'] = codigo);
    // Para que los avisos lleguen en su idioma.
    if (cuentas.usuarioActual case final u?) nube?.actualizar('perfiles', u.id, {'idioma': codigo}, 'Idioma');
  }

  // ---------------- Flota de la empresa con la sesión abierta ----------------
  final _flotas = <String, DatosFlota>{if (cuentas is ServicioCuentasLocal) ServicioCuentasLocal.idDemo: _flotaDemo()};

  /// Sin sesión abierta se devuelve una flota vacía que no se guarda.
  DatosFlota get _f {
    final id = cuentas.empresaActual?.id;
    return id == null ? DatosFlota() : _flotas.putIfAbsent(id, DatosFlota.new);
  }

  /// true en la empresa de demostración (su mapa y sus cifras son de ejemplo).
  bool get flotaDemo => _f.demo;

  List<Cliente> get clientes => _f.clientes;
  List<Camion> get camiones => _f.camiones;
  List<Chofer> get choferes => _f.choferes;
  List<Viaje> get viajes => _f.viajes;
  List<Incidencia> get incidencias => _f.incidencias;
  List<Gasto> get gastos => _f.gastos;
  List<Aviso> get avisos => _f.avisos;
  int get avisosSinLeer => avisos.where((a) => !a.leido).length;

  /// Perfil del Propietario de la empresa actual.
  Administrador get admin {
    final empresa = cuentas.empresaActual;
    if (empresa == null) throw StateError('No hay sesión abierta');
    final propietario = cuentas is ServicioCuentasLocal
        ? (cuentas as ServicioCuentasLocal).usuariosDe(empresa.id).firstWhere((u) => u.rol == Rol.propietario)
        : cuentas.usuarioActual!;
    return Administrador(propietario, _f);
  }

  /// Nombre de quien hace la acción (queda en el historial de los viajes).
  String get _actor => cuentas.usuarioActual?.nombre ?? '';

  // ---------------- Cifras del resumen ----------------
  // La flota de ejemplo muestra más registros de los que lista (12 camiones,
  // 11 choferes, 20 viajes). Estos números "extra" completan esas cifras y solo
  // se suman en la empresa de demostración.
  static const _camionesExtra = {EstadoCamion.disponible: 4, EstadoCamion.enViaje: 3, EstadoCamion.mantenimiento: 1};
  static const _choferesActivosExtra = 6;
  static const _choferesInactivosExtra = 1;
  static const _viajesExtra = {
    EstadoViaje.pendiente: 2,
    EstadoViaje.asignado: 1,
    EstadoViaje.enCurso: 3,
    EstadoViaje.completado: 9,
  };

  int camionesEn(EstadoCamion e) =>
      camiones.where((c) => c.estado == e).length + (_f.demo ? _camionesExtra[e] ?? 0 : 0);
  int get totalCamiones => EstadoCamion.values.fold(0, (t, e) => t + camionesEn(e));
  int get choferesActivos => choferes.where((c) => c.activo).length + (_f.demo ? _choferesActivosExtra : 0);
  int get totalChoferes => choferes.length + (_f.demo ? _choferesActivosExtra + _choferesInactivosExtra : 0);
  int viajesEn(EstadoViaje e) =>
      viajes.where((v) => v.estado == e && !v.archivado).length + (_f.demo ? _viajesExtra[e] ?? 0 : 0);
  int get totalViajes =>
      viajes.where((v) => !v.archivado).length + (_f.demo ? _viajesExtra.values.fold(0, (a, b) => a + b) : 0);

  // ---------------- Consultas ----------------
  /// Busca por id (o por código, que es lo que usan los datos de ejemplo).
  Viaje viaje(String id) => viajes.firstWhere(
    (v) => v.id == id || v.codigo == id,
    orElse: () => _idos[id] ?? (throw StateError('No existe el viaje $id')),
  );

  /// Cuenta del chofer que ha iniciado sesión.
  Chofer get choferActual => choferes.firstWhere((c) => c.usuarioId == cuentas.usuarioActual?.id);

  List<Viaje> get viajesDelChofer => viajes.where((v) => v.chofer == _actor && v.chofer != null).toList();
  Viaje? get viajeActivo {
    for (final v in viajesDelChofer) {
      if (v.estado == EstadoViaje.enCurso || v.estado == EstadoViaje.llegada) return v;
    }
    return null;
  }

  Cliente? clientePorNombre(String nombre) {
    for (final c in clientes) {
      if (c.nombre == nombre) return c;
    }
    return null;
  }

  Incidencia? incidenciaActiva(Viaje v) {
    for (final i in incidencias) {
      if ((i.viaje == v.id || i.viaje == v.codigo) && i.estado != EstadoIncidencia.resuelta) return i;
    }
    return null;
  }

  int get incidenciasActivas => incidencias.where((i) => i.estado != EstadoIncidencia.resuelta).length;
  List<Gasto> gastosDe(Viaje v) => gastos.where((g) => g.viaje == v.id || g.viaje == v.codigo).toList();
  double totalGastos(Viaje v) => gastosDe(v).where((g) => g.moneda == v.moneda).fold(0, (t, g) => t + g.importe);

  bool choferOcupado(String nombre) =>
      viajes.any((v) => v.chofer == nombre && (v.estado == EstadoViaje.enCurso || v.estado == EstadoViaje.llegada));

  String get siguienteCodigo {
    final mayor = viajes.map((v) => int.tryParse(v.codigo.split('-').last) ?? 0).fold(0, (a, b) => a > b ? a : b);
    return 'TRP-${(mayor + 1).toString().padLeft(4, '0')}';
  }

  String get ahora => fechaViaje(DateTime.now());

  // ---------------- Acciones ----------------
  // Cada acción cambia los datos de aquí al momento y, con sesión en la nube, deja el
  // cambio en la cola de [nube], que lo envía cuando haya conexión.

  /// Guarda cualquier cambio y avisa a las pantallas para que se redibujen.
  void guardar(VoidCallback cambio) {
    cambio();
    notifyListeners();
  }

  void _pasarA(Viaje v, EstadoViaje nuevo, String actor, [String nota = '']) {
    v.estado = nuevo;
    v.historial.add(Evento(nuevo, actor, ahora, nota));
    notifyListeners();
  }

  void _accion(Viaje v, String accion, [String nota = '']) => nube?.rpc('accion_viaje', {
    'viaje': v.id,
    'accion': accion,
    'nota': nota,
    'cuando': DateTime.now().toUtc().toIso8601String(),
  }, v.codigo);

  void crearViaje(Viaje v) {
    v.clienteId ??= clientePorNombre(v.cliente)?.id;
    viajes.insert(0, v);
    v.historial.add(Evento(EstadoViaje.pendiente, _actor, ahora));
    notifyListeners();
    nube
      ?..insertar('viajes', {
        'id': v.id,
        'cliente_id': v.clienteId,
        'origen': v.origen,
        'destino': v.destino,
        'tipo': v.tipo,
        'salida': v.salidaEn?.toUtc().toIso8601String(),
        'llegada_estimada': v.llegadaEn?.toUtc().toIso8601String(),
        'mercancia': v.mercancia,
        'peso': v.peso,
        'unidad': v.unidad,
        'observaciones': v.observaciones,
      }, v.codigo)
      ..insertar('viajes_precio', {'viaje_id': v.id, 'precio': v.precio, 'moneda': v.moneda}, v.codigo);
  }

  void asignar(Viaje v, Chofer chofer, Camion camion) {
    final enRuta = _estaEnRuta(v);
    if (enRuta) {
      _marcarCamion(v, EstadoCamion.disponible);
      camion.estado = EstadoCamion.enViaje;
    }
    v
      ..chofer = chofer.completo
      ..choferId = chofer.usuarioId
      ..camion = camion.matricula
      ..camionId = camion.id;
    // Si el viaje ya va en camino, se reasigna sin retroceder de estado.
    _pasarA(v, enRuta ? v.estado : EstadoViaje.asignado, _actor, '${chofer.completo} · ${camion.matricula}');
    nube?.rpc('asignar_viaje', {'viaje': v.id, 'chofer': chofer.usuarioId, 'camion': camion.id}, v.codigo);
  }

  bool _estaEnRuta(Viaje v) => v.estado == EstadoViaje.enCurso || v.estado == EstadoViaje.llegada;

  void aceptar(Viaje v) {
    _pasarA(v, EstadoViaje.aceptado, _actor);
    _accion(v, 'aceptar');
  }

  void _soltar(Viaje v) => v
    ..chofer = null
    ..choferId = null
    ..camion = null
    ..camionId = null;

  void rechazar(Viaje v, String motivo) {
    _soltar(v);
    _pasarA(v, EstadoViaje.pendiente, _actor, 'Rechazado: $motivo');
    _accion(v, 'rechazar', motivo);
  }

  /// Devuelve false si el chofer ya tiene otro viaje activo.
  bool iniciar(Viaje v) {
    if (v.estado != EstadoViaje.aceptado || viajeActivo != null) return false;
    _marcarCamion(v, EstadoCamion.enViaje);
    _pasarA(v, EstadoViaje.enCurso, _actor);
    _accion(v, 'iniciar');
    return true;
  }

  void registrarLlegada(Viaje v) {
    if (v.estado != EstadoViaje.enCurso) return;
    _pasarA(v, EstadoViaje.llegada, _actor);
    _accion(v, 'llegar');
  }

  /// La foto y la firma van antes que la entrega, para que estén cuando el Propietario la revise.
  void confirmarEntrega(Viaje v, String nota, {Uint8List? foto, Uint8List? firma}) {
    if (v.estado != EstadoViaje.llegada) return;
    if (foto != null) nube?.subirFoto('viajes/${v.id}', foto, nombre: 'entrega');
    if (firma != null) nube?.subirFoto('viajes/${v.id}', firma, nombre: 'firma');
    _marcarCamion(v, EstadoCamion.disponible);
    _pasarA(v, EstadoViaje.entregado, _actor, nota);
    _accion(v, 'entregar', nota);
  }

  /// Ruta de la foto ("entrega") o la firma ("firma") de un viaje entregado. Null sin nube.
  String? rutaEntrega(Viaje v, String nombre) =>
      nube == null ? null : '${cuentas.empresaActual!.id}/viajes/${v.id}/$nombre';

  void cerrar(Viaje v) {
    if (v.estado != EstadoViaje.entregado) return;
    _pasarA(v, EstadoViaje.completado, _actor);
    _accion(v, 'cerrar');
  }

  void cancelar(Viaje v, String motivo) {
    if (_estaEnRuta(v)) _marcarCamion(v, EstadoCamion.disponible);
    _soltar(v);
    _pasarA(v, EstadoViaje.cancelado, _actor, motivo);
    _accion(v, 'cancelar', motivo);
  }

  void _marcarCamion(Viaje v, EstadoCamion estado) {
    for (final c in camiones) {
      if (c.id == v.camionId || c.matricula == v.camion) c.estado = estado;
    }
  }

  /// Guarda un camión nuevo o editado. [habitual] es su chofer habitual (null = ninguno) y
  /// [antes] la matrícula que tenía.
  void guardarCamion(Camion c, {Chofer? habitual, String? antes}) {
    final nuevo = !camiones.contains(c);
    if (nuevo) camiones.add(c);
    if (antes != null && antes != c.matricula) {
      for (final x in choferes.where((x) => x.camionHabitual == antes)) {
        x.camionHabitual = c.matricula;
      }
      for (final v in viajes.where((v) => v.camion == antes)) {
        v.camion = c.matricula;
      }
    }
    final fila = {
      'matricula': c.matricula,
      'marca': c.marca,
      'modelo': c.modelo,
      'anio': c.anio,
      'tipo': c.tipo,
      'capacidad': c.capacidad,
      'unidad': c.unidad,
      'kilometraje': c.kilometraje,
    };
    if (nuevo) {
      nube?.insertar('camiones', {'id': c.id, ...fila, 'estado': c.estado.name}, c.matricula);
    } else {
      nube?.actualizar('camiones', c.id, fila, c.matricula);
    }
    if (c.choferHabitual != habitual?.completo) {
      for (final x in choferes.where((x) => x.camionHabitual == c.matricula)) {
        x.camionHabitual = null;
        _guardarHabitual(x);
      }
      if (habitual != null) {
        habitual.camionHabitual = c.matricula;
        _guardarHabitual(habitual);
      }
    }
    _ponerHabituales();
    notifyListeners();
  }

  void cambiarEstadoCamion(Camion c, EstadoCamion estado) {
    if (c.estado == estado) return;
    c.estado = estado;
    notifyListeners();
    nube?.actualizar('camiones', c.id, {'estado': estado.name}, c.matricula);
  }

  String? _idCamion(String? matricula) => camiones.where((c) => c.matricula == matricula).firstOrNull?.id;

  void _guardarHabitual(Chofer c) =>
      nube?.actualizar('perfiles', c.usuarioId!, {'camion_habitual_id': _idCamion(c.camionHabitual)}, c.completo);

  /// El chofer habitual de cada camión se deduce del camión habitual de cada chofer.
  void _ponerHabituales() {
    for (final c in camiones) {
      c.choferHabitual = choferes.where((x) => x.camionHabitual == c.matricula).firstOrNull?.completo;
    }
  }

  /// Datos que lleva el Propietario: licencia y camión habitual (el contacto va en su cuenta).
  void guardarChofer(Chofer c) {
    if (!choferes.any((x) => x.usuarioId == c.usuarioId)) choferes.add(c);
    _ponerHabituales();
    notifyListeners();
    nube?.actualizar('perfiles', c.usuarioId!, {
      'licencia': c.licencia,
      'categoria': c.categoria,
      'vencimiento': fechaIso(c.vencimiento),
      'camion_habitual_id': _idCamion(c.camionHabitual),
    }, c.completo);
  }

  /// Datos que lleva cada uno en su perfil: documento, domicilio (solo el chofer) y foto.
  void guardarPerfil(Cuenta c, {required String documento, Sede? domicilio, Uint8List? foto}) {
    final id = c.usuarioId!, anterior = c.fotoRuta;
    final cambiaFoto = foto != c.foto;
    if (cambiaFoto) {
      c.foto = foto;
      if (nube != null) c.fotoRuta = foto == null ? null : nube!.subirFoto('perfiles/$id', foto);
    }
    if (c is Administrador) c.documento = documento;
    if (c is Chofer) {
      c
        ..documento = documento
        ..domicilio = domicilio;
    }
    notifyListeners();
    nube?.actualizar('perfiles', id, {
      'documento': documento,
      if (cambiaFoto) 'foto_ruta': c.fotoRuta,
      if (domicilio != null) ...{
        'dom_provincia': domicilio.provincia,
        'dom_municipio': domicilio.municipio,
        'dom_direccion': domicilio.direccion,
      },
    }, 'Datos del perfil');
    if (cambiaFoto && anterior != null) nube?.borrarFoto(anterior);
  }

  /// Unidades de distancia y peso de la empresa.
  void cambiarUnidades(String unidades) {
    ajustes['unidades'] = unidades;
    notifyListeners();
    nube?.actualizar('empresas', cuentas.empresaActual!.id, {'unidades': unidades}, 'Datos de la empresa');
  }

  void cambiarNotificaciones(bool valor) {
    ajustes['notificaciones'] = valor ? 'si' : 'no';
    notifyListeners();
    nube?.actualizar('perfiles', cuentas.usuarioActual!.id, {'notificaciones': valor}, 'Datos del perfil');
  }

  /// Marca como leídos todos los avisos que hay ahora.
  void leerAvisos() {
    if (avisosSinLeer == 0) return;
    for (final a in avisos) {
      a.leido = true;
    }
    notifyListeners();
    nube?.rpc('leer_avisos', {'hasta': avisos.first.creadoEn}, 'Avisos leídos');
  }

  void guardarCliente(Cliente c) {
    final nuevo = !clientes.contains(c);
    if (nuevo) clientes.add(c);
    notifyListeners();
    final fila = {
      'nombre': c.nombre,
      'es_empresa': c.esEmpresa,
      'telefono': c.telefono,
      'correo': c.correo,
      'direccion': c.direccion,
    };
    nuevo
        ? nube?.insertar('clientes', {'id': c.id, ...fila}, c.nombre)
        : nube?.actualizar('clientes', c.id, fila, c.nombre);
  }

  void reportarIncidencia(
    Viaje v,
    String tipo,
    String descripcion, {
    Uint8List? foto,
    double? latitud,
    double? longitud,
  }) {
    final i = Incidencia(
      tipo: tipo,
      viaje: v.id,
      descripcion: descripcion,
      fecha: ahora,
      fotoRuta: foto == null ? null : nube?.subirFoto('viajes/${v.id}', foto),
      latitud: latitud,
      longitud: longitud,
    );
    incidencias.insert(0, i);
    notifyListeners();
    nube?.insertar('incidencias', {
      'id': i.id,
      'viaje_id': v.id,
      'autor_id': cuentas.usuarioActual!.id,
      'tipo': tipo,
      'descripcion': descripcion,
      'foto_ruta': i.fotoRuta,
      'latitud': latitud,
      'longitud': longitud,
      'ocurrido_en': DateTime.now().toUtc().toIso8601String(),
    }, tipo);
  }

  void marcarIncidencia(Incidencia i, EstadoIncidencia estado, String resolucion) {
    i
      ..estado = estado
      ..resolucion = resolucion;
    notifyListeners();
    nube?.actualizar('incidencias', i.id, {'estado': estado.name, 'resolucion': resolucion}, i.tipo);
  }

  void registrarGasto(
    Viaje v, {
    required String categoria,
    required double importe,
    required String moneda,
    required String fecha,
    String descripcion = '',
    Uint8List? comprobante,
  }) {
    final g = Gasto(
      viaje: v.id,
      categoria: categoria,
      importe: importe,
      moneda: moneda,
      fecha: fecha,
      descripcion: descripcion,
      comprobanteRuta: comprobante == null ? null : nube?.subirFoto('viajes/${v.id}', comprobante),
    );
    gastos.add(g);
    notifyListeners();
    nube?.insertar('gastos', {
      'id': g.id,
      'viaje_id': v.id,
      'autor_id': cuentas.usuarioActual!.id,
      'categoria': categoria,
      'importe': importe,
      'moneda': moneda,
      'fecha': fechaIso(fecha),
      'descripcion': descripcion,
      'comprobante_ruta': g.comprobanteRuta,
    }, categoria);
  }

  // ---------------- Datos que llegan del servidor ----------------
  /// Null en la demostración local y en los tests: todo se queda en el teléfono.
  Nube? nube;

  /// Viajes que ya no nos envía el servidor (reasignados): una pantalla abierta aún puede mostrarlos.
  final _idos = <String, Viaje>{};

  void olvidarFlotas() {
    _flotas.clear();
    _idos.clear();
  }

  /// Pone en [lista] lo que hay en [nuevas], conservando los objetos que ya existían.
  static void _fundir<T>(List<T> lista, List<T> nuevas, String? Function(T) id, void Function(T, T) copiar) {
    final antes = {for (final x in lista) id(x): x};
    lista
      ..clear()
      ..addAll([
        for (final n in nuevas)
          if (antes[id(n)] case final x?) _copiado(x, n, copiar) else n,
      ]);
  }

  static T _copiado<T>(T viejo, T nuevo, void Function(T, T) copiar) {
    copiar(viejo, nuevo);
    return viejo;
  }

  void ponerDatos(Map<String, dynamic> yo, Map<String, List<Map<String, dynamic>>> filas) {
    String hora(Object? t) => t == null ? '' : fechaViaje(DateTime.parse('$t').toLocal());
    final f = _f;
    final empresa = filas['empresas']!.first;
    final perfiles = {for (final p in filas['perfiles']!) p['id'] as String: p};
    final matriculas = {for (final c in filas['camiones']!) c['id'] as String: c['matricula'] as String};
    final nombres = {for (final c in filas['clientes']!) c['id'] as String: c['nombre'] as String};

    ajustes['unidades'] = empresa['unidades'];
    ajustes['notificaciones'] = yo['notificaciones'] == true ? 'si' : 'no';

    if (yo['rol'] == Rol.propietario.name) {
      f
        // El alta pide el nombre completo en un solo campo: vacío = se separa solo.
        ..nombrePropietario = yo['apellidos'] == '' ? '' : yo['nombre']
        ..apellidosPropietario = yo['apellidos']
        ..documentoPropietario = yo['documento'];
      if (f.fotoRutaPropietario != yo['foto_ruta']) f.fotoPropietario = null;
      f.fotoRutaPropietario = yo['foto_ruta'];
    }

    final choferes = [
      for (final p in filas['perfiles']!)
        if (p['rol'] == Rol.chofer.name)
          Chofer(
            usuarioId: p['id'],
            nombre: p['nombre'],
            apellidos: p['apellidos'],
            fotoRuta: p['foto_ruta'],
            documento: p['documento'],
            domicilio: '${p['dom_municipio']}${p['dom_direccion']}'.isEmpty
                ? null
                : Sede(
                    pais: empresa['pais'],
                    provincia: p['dom_provincia'],
                    municipio: p['dom_municipio'],
                    direccion: p['dom_direccion'],
                  ),
            licencia: p['licencia'],
            categoria: p['categoria'],
            vencimiento: p['vencimiento'] == null ? '' : fechaCorta(DateTime.parse(p['vencimiento'])),
            camionHabitual: matriculas[p['camion_habitual_id']],
          ),
    ]..sort((a, b) => a.completo.toLowerCase().compareTo(b.completo.toLowerCase()));

    final camiones = [
      for (final c in filas['camiones']!)
        Camion(
          id: c['id'],
          matricula: c['matricula'],
          marca: c['marca'],
          modelo: c['modelo'],
          anio: c['anio'],
          tipo: c['tipo'],
          capacidad: (c['capacidad'] as num).toDouble(),
          unidad: c['unidad'],
          estado: EstadoCamion.values.byName(c['estado']),
          kilometraje: c['kilometraje'],
        ),
    ]..sort((a, b) => a.matricula.compareTo(b.matricula));

    final viajes = [
      for (final v in filas['viajes']!.reversed) // los más nuevos primero
        () {
          final precio = (v['viajes_precio'] as List? ?? const []).firstOrNull as Map?;
          final eventos = [...(v['viaje_eventos'] as List? ?? const []).cast<Map<dynamic, dynamic>>()]
            ..sort((a, b) => '${a['creado_en']}'.compareTo('${b['creado_en']}'));
          final salida = DateTime.tryParse('${v['salida']}')?.toLocal();
          final llegada = DateTime.tryParse('${v['llegada_estimada']}')?.toLocal();
          return Viaje(
            id: v['id'],
            codigo: v['codigo'],
            clienteId: v['cliente_id'],
            cliente: nombres[v['cliente_id']] ?? '—',
            origen: v['origen'],
            destino: v['destino'],
            tipo: v['tipo'],
            salidaEn: salida,
            llegadaEn: llegada,
            salida: salida == null ? '' : fechaViaje(salida),
            llegadaEstimada: llegada == null ? '' : fechaViaje(llegada),
            mercancia: v['mercancia'],
            peso: (v['peso'] as num).toDouble(),
            unidad: v['unidad'],
            precio: (precio?['precio'] as num?)?.toDouble() ?? 0,
            moneda: precio?['moneda'] ?? empresa['moneda'],
            observaciones: v['observaciones'],
            estado: EstadoViaje.values.byName(v['estado']),
            choferId: v['chofer_id'],
            chofer: perfiles[v['chofer_id']]?['nombre_completo'],
            camionId: v['camion_id'],
            camion: matriculas[v['camion_id']],
            archivado: v['archivado'],
            historial: [
              for (final e in eventos)
                Evento(EstadoViaje.values.byName(e['estado']), e['actor_nombre'], hora(e['ocurrido_en']), e['nota']),
            ],
          );
        }(),
    ];

    for (final v in f.viajes) {
      if (!viajes.any((n) => n.id == v.id)) _idos[v.id] = v;
    }
    _fundir(
      f.clientes,
      [
        for (final c in filas['clientes']!)
          Cliente(
            id: c['id'],
            nombre: c['nombre'],
            esEmpresa: c['es_empresa'],
            telefono: c['telefono'],
            correo: c['correo'],
            direccion: c['direccion'],
          ),
      ],
      (c) => c.id,
      (a, b) => a.copiar(b),
    );
    _fundir(f.camiones, camiones, (c) => c.id, (a, b) => a.copiar(b));
    _fundir(f.choferes, choferes, (c) => c.usuarioId, (a, b) => a.copiar(b));
    _fundir(f.viajes, viajes, (v) => v.id, (a, b) => a.copiar(b));
    _fundir(
      f.incidencias,
      [
        for (final i in filas['incidencias']!.reversed)
          Incidencia(
            id: i['id'],
            viaje: i['viaje_id'],
            tipo: i['tipo'],
            descripcion: i['descripcion'],
            fecha: hora(i['ocurrido_en']),
            estado: EstadoIncidencia.values.byName(i['estado']),
            fotoRuta: i['foto_ruta'],
            latitud: (i['latitud'] as num?)?.toDouble(),
            longitud: (i['longitud'] as num?)?.toDouble(),
            resolucion: i['resolucion'],
          ),
      ],
      (i) => i.id,
      (a, b) => a.copiar(b),
    );
    f.gastos
      ..clear()
      ..addAll([
        for (final g in filas['gastos']!)
          Gasto(
            id: g['id'],
            viaje: g['viaje_id'],
            categoria: g['categoria'],
            importe: (g['importe'] as num).toDouble(),
            moneda: g['moneda'],
            fecha: fechaCorta(DateTime.parse(g['fecha'])),
            descripcion: g['descripcion'],
            comprobanteRuta: g['comprobante_ruta'],
          ),
      ]);
    f.avisos
      ..clear()
      ..addAll([
        for (final a in filas['notificaciones']!.reversed)
          Aviso(
            id: a['id'],
            tipo: a['tipo'],
            creadoEn: a['creado_en'],
            datos: Map<String, dynamic>.from(a['datos'] ?? const {}),
            viajeId: a['viaje_id'],
            leido: a['leida_en'] != null,
          ),
      ]);
    _ponerHabituales();
    notifyListeners();
  }

  // ---------------- Guardado en el teléfono ----------------
  Timer? _pendiente;

  /// Cada cambio avisa a las pantallas y, medio segundo después, se guarda en el teléfono.
  @override
  void notifyListeners() {
    super.notifyListeners();
    _pendiente?.cancel();
    _pendiente = Timer(const Duration(milliseconds: 500), guardarAhora);
  }

  /// Guarda ya, sin esperar (p. ej. cuando la app pasa a segundo plano).
  Future<void> guardarAhora() async {
    _pendiente?.cancel();
    _pendiente = null;
    await escribirDatos(aJson());
  }

  Map<String, dynamic> aJson() => {
    'ajustes': ajustes,
    'cuentas': cuentas.aJson(),
    'cola': ?nube?.cola,
    'flotas': {for (final e in _flotas.entries) e.key: flotaAJson(e.value)},
  };

  /// Recupera lo guardado y carga el idioma. La primera vez no hay nada guardado:
  /// se quedan los datos de ejemplo y el idioma del teléfono.
  Future<void> cargar() async {
    final j = await leerDatos();
    if (j == null) {
      ajustes['idioma'] = idiomaDelSistema();
      await cargarIdioma(idioma);
      return;
    }
    ajustes.addAll({for (final e in (j['ajustes'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'});
    if (j['cuentas'] case final Map<String, dynamic> c) cuentas.cargarJson(c);
    nube?.cola.addAll([for (final op in (j['cola'] as List? ?? const [])) op as Map<String, dynamic>]);
    _flotas
      ..clear()
      ..addAll({
        for (final e in (j['flotas'] as Map? ?? const {}).entries)
          '${e.key}': flotaDeJson(e.value as Map<String, dynamic>),
      });
    await cargarIdioma(idioma);
    super.notifyListeners();
  }
}

/// Instancia única que usan todas las pantallas.
Almacen almacen = Almacen();

const _laura = 'Laura Méndez';
const _ana = 'Ana Gómez';

/// Flota de ejemplo de TransCaribe (la empresa de demostración de cuentas.dart).
DatosFlota _flotaDemo() => DatosFlota(
  demo: true,
  clientes: [
    Cliente(
      nombre: 'Distribuidora Habana',
      telefono: '+53 5 555 0142',
      correo: 'compras@disthabana.example',
      direccion: 'Calle 23 e/ J y K, La Habana',
    ),
    Cliente(nombre: 'Agro Cienfuegos', telefono: '+53 5 555 0177'),
    Cliente(nombre: 'Mario Fonseca', esEmpresa: false, telefono: '+53 5 555 0190'),
  ],

  camiones: [
    Camion(
      matricula: 'TRK-101',
      marca: 'Hino',
      modelo: '500',
      anio: 2019,
      tipo: 'Rígido',
      capacidad: 8,
      kilometraje: 184320,
      choferHabitual: 'Carlos Pérez',
    ),
    Camion(
      matricula: 'TRK-204',
      marca: 'Volvo',
      modelo: 'FH',
      anio: 2020,
      tipo: 'Tractocamión',
      capacidad: 24,
      kilometraje: 212880,
      estado: EstadoCamion.enViaje,
      choferHabitual: _ana,
    ),
    Camion(
      matricula: 'TRK-307',
      marca: 'Isuzu',
      modelo: 'FTR',
      anio: 2018,
      tipo: 'Rígido',
      capacidad: 6,
      kilometraje: 301450,
      estado: EstadoCamion.mantenimiento,
    ),
    Camion(
      matricula: 'TRK-519',
      marca: 'Kamaz',
      modelo: '6520',
      anio: 2015,
      tipo: 'Volquete',
      capacidad: 20,
      kilometraje: 410090,
      estado: EstadoCamion.fueraServicio,
    ),
  ],

  choferes: [
    Chofer(
      nombre: 'Ana',
      apellidos: 'Gómez',
      usuarioId: 'usr-ana',
      documento: '90031512345',
      domicilio: const Sede(municipio: 'Cerro', direccion: 'Calle Tulipán #512 e/ Boyeros y Ayestarán'),
      licencia: 'LIC-448210',
      categoria: 'E',
      vencimiento: '30/01/2027',
      camionHabitual: 'TRK-204',
    ),
    Chofer(
      nombre: 'Carlos',
      apellidos: 'Pérez',
      usuarioId: 'usr-carlos',
      documento: '87072254321',
      domicilio: const Sede(municipio: 'Diez de Octubre', direccion: 'Calzada de Luyanó #1020'),
      vencimiento: '14/03/2027',
      camionHabitual: 'TRK-101',
    ),
    Chofer(nombre: 'Luis', apellidos: 'Ramos', usuarioId: 'usr-luis', vencimiento: '20/09/2027'),
    Chofer(nombre: 'Marta', apellidos: 'Díaz', usuarioId: 'usr-marta', vencimiento: '02/06/2026'),
  ],

  viajes: [
    Viaje(
      codigo: 'TRP-0143',
      cliente: 'Agro Cienfuegos',
      origen: 'Cienfuegos, Almacén Sur',
      destino: 'Matanzas, Puerto',
      salida: '09/12 06:00',
      llegadaEstimada: '09/12 11:30',
      mercancia: 'Sacos de arroz',
      peso: 12,
      precio: 1800,
      historial: [Evento(EstadoViaje.pendiente, _laura, '08/12 09:00')],
    ),
    Viaje(
      codigo: 'TRP-0144',
      cliente: 'Distribuidora Habana',
      origen: 'La Habana, Almacén Central',
      destino: 'Pinar del Río, Mercado',
      salida: '09/12 06:00',
      llegadaEstimada: '09/12 11:00',
      mercancia: 'Cajas de refrescos',
      peso: 9,
      precio: 1500,
      observaciones: 'Presentarse en el muelle 2 con 30 min de antelación.',
      estado: EstadoViaje.asignado,
      chofer: _ana,
      camion: 'TRK-101',
      historial: [Evento(EstadoViaje.asignado, _laura, '08/12 08:00')],
    ),
    Viaje(
      codigo: 'TRP-0142',
      cliente: 'Distribuidora Habana',
      origen: 'La Habana, Almacén Central',
      destino: 'Santa Clara, Mercado Norte',
      salida: '08:40',
      llegadaEstimada: '13:30',
      mercancia: 'Pallets de bebidas',
      peso: 18,
      precio: 2400,
      observaciones: 'Descargar por muelle 3',
      estado: EstadoViaje.enCurso,
      chofer: _ana,
      camion: 'TRK-204',
      historial: [
        Evento(EstadoViaje.pendiente, _laura, '07/12 16:10'),
        Evento(EstadoViaje.asignado, _laura, '08/12 07:55'),
        Evento(EstadoViaje.aceptado, _ana, '08/12 08:10'),
        Evento(EstadoViaje.enCurso, _ana, '08/12 08:40'),
      ],
    ),
    Viaje(
      codigo: 'TRP-0141',
      cliente: 'Mario Fonseca',
      origen: 'Matanzas',
      destino: 'Varadero',
      mercancia: 'Muebles',
      peso: 4,
      precio: 1800,
      estado: EstadoViaje.entregado,
      chofer: 'Luis Ramos',
      camion: 'TRK-412',
      historial: [Evento(EstadoViaje.entregado, 'Luis Ramos', '08/12 11:52')],
    ),
    Viaje(
      codigo: 'TRP-0138',
      cliente: 'Agro Cienfuegos',
      origen: 'Cienfuegos',
      destino: 'La Habana',
      salida: '05/12/2026',
      mercancia: 'Viandas',
      peso: 15,
      precio: 2000,
      estado: EstadoViaje.completado,
      chofer: _ana,
      camion: 'TRK-204',
    ),
    Viaje(
      codigo: 'TRP-0146',
      cliente: 'Agro Cienfuegos',
      origen: 'Cienfuegos',
      destino: 'Trinidad',
      salida: '10/12 07:30',
      llegadaEstimada: '10/12 10:00',
      mercancia: 'Fertilizante',
      peso: 7,
      precio: 900,
      estado: EstadoViaje.aceptado,
      chofer: _ana,
      camion: 'TRK-204',
      historial: [
        Evento(EstadoViaje.asignado, _laura, '08/12 09:30'),
        Evento(EstadoViaje.aceptado, _ana, '08/12 09:45'),
      ],
    ),
    Viaje(
      codigo: 'TRP-0131',
      cliente: 'Mario Fonseca',
      origen: 'Matanzas',
      destino: 'Holguín',
      salida: '01/12/2026',
      estado: EstadoViaje.completado,
      chofer: _ana,
      camion: 'TRK-204',
      archivado: true,
    ),
    Viaje(
      codigo: 'TRP-0127',
      cliente: 'Distribuidora Habana',
      origen: 'La Habana',
      destino: 'Cárdenas',
      salida: '28/11/2026',
      observaciones: 'cancelado por el cliente',
      estado: EstadoViaje.cancelado,
      chofer: _ana,
      camion: 'TRK-204',
      archivado: true,
    ),
  ],

  incidencias: [
    Incidencia(
      tipo: 'Avería',
      viaje: 'TRP-0142',
      fecha: '08/12/2026 10:15',
      descripcion:
          'Pinchazo en neumático delantero derecho. Cambiando la rueda de repuesto, se estima 40 min de retraso.',
    ),
    Incidencia(
      tipo: 'Retraso',
      viaje: 'TRP-0141',
      fecha: '08/12/2026 09:05',
      descripcion: 'Tráfico en la entrada de Varadero.',
      estado: EstadoIncidencia.revisada,
    ),
    Incidencia(
      tipo: 'Problema de carga',
      viaje: 'TRP-0138',
      fecha: '05/12/2026 07:40',
      descripcion: 'Una caja llegó mal estibada.',
      estado: EstadoIncidencia.resuelta,
    ),
  ],

  gastos: [
    Gasto(
      viaje: 'TRP-0142',
      categoria: 'Combustible',
      importe: 320,
      fecha: '08/12 09:20',
      descripcion: 'Estación Autopista',
    ),
    Gasto(viaje: 'TRP-0142', categoria: 'Peajes', importe: 45, fecha: '08/12 10:05', descripcion: 'Peaje Sur'),
    Gasto(
      viaje: 'TRP-0142',
      categoria: 'Alimentación/dietas',
      importe: 30,
      fecha: '08/12 12:30',
      descripcion: 'Almuerzo',
    ),
    Gasto(viaje: 'TRP-0141', categoria: 'Combustible', importe: 200, fecha: '08/12 08:00'),
    Gasto(viaje: 'TRP-0141', categoria: 'Peajes', importe: 35, fecha: '08/12 09:00'),
    Gasto(viaje: 'TRP-0141', categoria: 'Alimentación/dietas', importe: 25, fecha: '08/12 10:00'),
  ],
);
