// "Base de datos" de la app con los datos de ejemplo del prototipo.
// Cada empresa tiene su propia flota (camiones, choferes, viajes...); las pantallas
// ven siempre la de la empresa con la sesión abierta. Las cuentas y la sesión están
// en cuentas.dart. Cada cambio se guarda en el teléfono (ver persistencia.dart).
// Cuando exista el backend, solo habrá que cambiar este archivo y cuentas.dart.
import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import 'modelos.dart';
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
    this.fotoPropietario,
    this.nombrePropietario = '',
    this.apellidosPropietario = '',
    this.documentoPropietario = '',
    this.demo = false,
  }) : clientes = clientes ?? [],
       camiones = camiones ?? [],
       choferes = choferes ?? [],
       viajes = viajes ?? [],
       incidencias = incidencias ?? [],
       gastos = gastos ?? [];

  final List<Cliente> clientes;
  final List<Camion> camiones;
  final List<Chofer> choferes;
  final List<Viaje> viajes;
  final List<Incidencia> incidencias;
  final List<Gasto> gastos;
  Uint8List? fotoPropietario;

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
  }

  // ---------------- Flota de la empresa con la sesión abierta ----------------
  final _flotas = <String, DatosFlota>{ServicioCuentasLocal.idDemo: _flotaDemo()};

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
  Viaje viaje(String codigo) => viajes.firstWhere((v) => v.codigo == codigo);

  /// Cuenta del chofer que ha iniciado sesión.
  Chofer get choferActual => choferes.firstWhere((c) => c.completo == _actor, orElse: () => choferes.first);

  List<Viaje> get viajesDelChofer => viajes.where((v) => v.chofer == _actor).toList();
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

  Incidencia? incidenciaActiva(String codigo) {
    for (final i in incidencias) {
      if (i.viaje == codigo && i.estado != EstadoIncidencia.resuelta) return i;
    }
    return null;
  }

  int get incidenciasActivas => incidencias.where((i) => i.estado != EstadoIncidencia.resuelta).length;
  List<Gasto> gastosDe(String codigo) => gastos.where((g) => g.viaje == codigo).toList();
  double totalGastos(String codigo) =>
      gastosDe(codigo).where((g) => g.moneda == viaje(codigo).moneda).fold(0, (t, g) => t + g.importe);

  bool choferOcupado(String nombre) =>
      viajes.any((v) => v.chofer == nombre && (v.estado == EstadoViaje.enCurso || v.estado == EstadoViaje.llegada));

  String get siguienteCodigo {
    final mayor = viajes.map((v) => int.tryParse(v.codigo.split('-').last) ?? 0).fold(0, (a, b) => a > b ? a : b);
    return 'TRP-${(mayor + 1).toString().padLeft(4, '0')}';
  }

  String get ahora {
    final d = DateTime.now();
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(d.day)}/${dos(d.month)} ${dos(d.hour)}:${dos(d.minute)}';
  }

  // ---------------- Acciones ----------------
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

  void crearViaje(Viaje v) {
    viajes.insert(0, v);
    v.historial.add(Evento(EstadoViaje.pendiente, _actor, ahora));
    notifyListeners();
  }

  void asignar(Viaje v, String chofer, String camion) {
    final enRuta = _estaEnRuta(v);
    if (enRuta) {
      _marcarCamion(v.camion, EstadoCamion.disponible);
      _marcarCamion(camion, EstadoCamion.enViaje);
    }
    v.chofer = chofer;
    v.camion = camion;
    // Si el viaje ya va en camino, se reasigna sin retroceder de estado.
    _pasarA(v, enRuta ? v.estado : EstadoViaje.asignado, _actor, '$chofer · $camion');
  }

  bool _estaEnRuta(Viaje v) => v.estado == EstadoViaje.enCurso || v.estado == EstadoViaje.llegada;

  void aceptar(Viaje v) => _pasarA(v, EstadoViaje.aceptado, _actor);

  void rechazar(Viaje v, String motivo) {
    v.chofer = null;
    v.camion = null;
    _pasarA(v, EstadoViaje.pendiente, _actor, 'Rechazado: $motivo');
  }

  /// Devuelve false si el chofer ya tiene otro viaje activo.
  bool iniciar(Viaje v) {
    if (v.estado != EstadoViaje.aceptado || viajeActivo != null) return false;
    _marcarCamion(v.camion, EstadoCamion.enViaje);
    _pasarA(v, EstadoViaje.enCurso, _actor);
    return true;
  }

  void registrarLlegada(Viaje v) {
    if (v.estado == EstadoViaje.enCurso) _pasarA(v, EstadoViaje.llegada, _actor);
  }

  void confirmarEntrega(Viaje v, String receptor) {
    if (v.estado != EstadoViaje.llegada) return;
    _marcarCamion(v.camion, EstadoCamion.disponible);
    _pasarA(v, EstadoViaje.entregado, _actor, receptor);
  }

  void cerrar(Viaje v) {
    if (v.estado == EstadoViaje.entregado) _pasarA(v, EstadoViaje.completado, _actor);
  }

  void cancelar(Viaje v, String motivo) {
    if (_estaEnRuta(v)) _marcarCamion(v.camion, EstadoCamion.disponible);
    v.chofer = null;
    v.camion = null;
    _pasarA(v, EstadoViaje.cancelado, _actor, motivo);
  }

  void _marcarCamion(String? matricula, EstadoCamion estado) {
    for (final c in camiones) {
      if (c.matricula == matricula) c.estado = estado;
    }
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
    if (cuentas case final ServicioCuentasLocal local) 'cuentas': local.aJson(),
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
    if (cuentas case final ServicioCuentasLocal local when j['cuentas'] != null) {
      local.cargarJson(j['cuentas'] as Map<String, dynamic>);
    }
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
final almacen = Almacen();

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
      conFoto: true,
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
      conComprobante: true,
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
