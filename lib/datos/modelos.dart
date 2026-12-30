// Las "cosas" que maneja la app: viajes, camiones, choferes, clientes...
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import '../tema.dart';
import 'cuentas.dart';

export 'cuentas.dart';

final _azar = Random.secure();

/// Identificador único (UUID v4). Lo crea el teléfono, así se puede trabajar sin conexión.
String nuevoId() {
  final b = List.generate(16, (_) => _azar.nextInt(256));
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

enum EstadoViaje {
  pendiente('Pendiente de asignación', C.plata),
  asignado('Asignado', C.azul),
  aceptado('Aceptado', C.cian),
  enCurso('En curso', C.durazno),
  llegada('Llegada al destino', C.ambar),
  entregado('Entrega confirmada', C.morado),
  completado('Completado', C.verde),
  cancelado('Cancelado', C.rojo);

  const EstadoViaje(this._nombre, this.color);
  final String _nombre;
  String get nombre => tr(_nombre);
  final Color color;
}

enum EstadoCamion {
  disponible('Disponible', C.verde),
  enViaje('En viaje', C.durazno),
  mantenimiento('Mantenimiento', C.ambar),
  fueraServicio('Fuera de servicio', C.rojo);

  const EstadoCamion(this._nombre, this.color);
  final String _nombre;
  String get nombre => tr(_nombre);
  final Color color;
}

enum EstadoIncidencia {
  abierta('Abierta', C.rojo),
  revisada('Revisada', C.ambar),
  resuelta('Resuelta', C.verde);

  const EstadoIncidencia(this._nombre, this.color);
  final String _nombre;
  String get nombre => tr(_nombre);
  final Color color;
}

/// Un cambio de estado guardado en el historial del viaje.
class Evento {
  Evento(this.estado, this.actor, this.cuando, [this.nota = '']);
  final EstadoViaje estado;
  final String actor;
  final String cuando;
  final String nota;
}

class Viaje {
  Viaje({
    String? id,
    required this.codigo,
    required this.cliente,
    required this.origen,
    required this.destino,
    this.tipo = 'Carga general',
    this.salida = '',
    this.llegadaEstimada = '',
    this.mercancia = '',
    this.peso = 0,
    this.unidad = 't',
    this.precio = 0,
    this.moneda = 'USD',
    this.observaciones = '',
    this.estado = EstadoViaje.pendiente,
    this.chofer,
    this.camion,
    this.archivado = false,
    this.clienteId,
    this.choferId,
    this.camionId,
    this.salidaEn,
    this.llegadaEn,
    List<Evento>? historial,
  }) : id = id ?? nuevoId(),
       historial = historial ?? [];

  final String id;

  /// "TRP-0001". Lo pone el servidor; el teléfono lo adelanta mientras no hay conexión.
  String codigo;
  String? clienteId, choferId, camionId;

  /// Salida y llegada estimada como fecha; [salida] y [llegadaEstimada] son su texto.
  DateTime? salidaEn, llegadaEn;
  String cliente, tipo, origen, destino, salida, llegadaEstimada;
  String mercancia, unidad, moneda, observaciones;
  double peso, precio;
  EstadoViaje estado;
  String? chofer;
  String? camion;

  /// Los viajes archivados solo salen en el historial del chofer.
  bool archivado;
  List<Evento> historial;

  /// Copia los datos de [o] sin cambiar de objeto: las pantallas abiertas siguen valiendo.
  void copiar(Viaje o) {
    codigo = o.codigo;
    clienteId = o.clienteId;
    choferId = o.choferId;
    camionId = o.camionId;
    cliente = o.cliente;
    tipo = o.tipo;
    origen = o.origen;
    destino = o.destino;
    salida = o.salida;
    llegadaEstimada = o.llegadaEstimada;
    salidaEn = o.salidaEn;
    llegadaEn = o.llegadaEn;
    mercancia = o.mercancia;
    unidad = o.unidad;
    moneda = o.moneda;
    observaciones = o.observaciones;
    peso = o.peso;
    precio = o.precio;
    estado = o.estado;
    chofer = o.chofer;
    camion = o.camion;
    archivado = o.archivado;
    historial = o.historial;
  }

  /// "La Habana, Almacén Central" -> "La Habana"
  String get ruta => '${origen.split(',').first} → ${destino.split(',').first}';
  String get carga => '$mercancia · ${numero(peso)} $unidad';
}

class Camion {
  Camion({
    String? id,
    required this.matricula,
    required this.marca,
    required this.modelo,
    required this.anio,
    required this.tipo,
    required this.capacidad,
    this.unidad = 't',
    this.estado = EstadoCamion.disponible,
    this.kilometraje = 0,
    this.choferHabitual,
  }) : id = id ?? nuevoId();

  final String id;
  String matricula, marca, modelo, tipo, unidad;
  int anio, kilometraje;
  double capacidad;
  EstadoCamion estado;
  String? choferHabitual;

  void copiar(Camion o) {
    matricula = o.matricula;
    marca = o.marca;
    modelo = o.modelo;
    tipo = o.tipo;
    unidad = o.unidad;
    anio = o.anio;
    kilometraje = o.kilometraje;
    capacidad = o.capacidad;
    estado = o.estado;
    choferHabitual = o.choferHabitual;
  }
}

/// Dónde está la base (sede) de la flota y cómo se trabaja allí: zona horaria y moneda.
class Sede {
  const Sede({
    this.pais = 'Cuba',
    this.provincia = 'La Habana',
    this.municipio = 'Plaza de la Revolución',
    this.direccion = '',
    this.zonaHoraria = 'America/Havana',
    this.moneda = 'USD',
  });

  final String pais, provincia, municipio, direccion, zonaHoraria, moneda;

  Sede copyWith({
    String? pais,
    String? provincia,
    String? municipio,
    String? direccion,
    String? zonaHoraria,
    String? moneda,
  }) => Sede(
    pais: pais ?? this.pais,
    provincia: provincia ?? this.provincia,
    municipio: municipio ?? this.municipio,
    direccion: direccion ?? this.direccion,
    zonaHoraria: zonaHoraria ?? this.zonaHoraria,
    moneda: moneda ?? this.moneda,
  );

  /// "Calle 23 #456, Plaza de la Revolución, La Habana, Cuba"
  String get resumen => [direccion, municipio, provincia, pais].where((t) => t.trim().isNotEmpty).join(', ');

  /// "Calle 23 #456, Plaza de la Revolución, La Habana" (sin el país).
  String get resumenSinPais => [direccion, municipio, provincia].where((t) => t.trim().isNotEmpty).join(', ');
}

/// Lo que comparten el perfil del Propietario y el del chofer y se edita en "Editar perfil".
/// Nombre, teléfono y correo viven en su [Usuario] (ver cuentas.dart): son con los que entra.
abstract class Cuenta {
  String? get usuarioId;
  String get nombreCompleto;
  String get telefono;
  String get correo;

  /// Foto de perfil (bytes de la imagen). Null = se muestran las iniciales.
  Uint8List? get foto;
  set foto(Uint8List? valor);

  /// Dónde está la foto en el servidor.
  String? get fotoRuta;
  set fotoRuta(String? valor);

  /// Sede de la empresa (el chofer solo la ve; la cambia el Propietario).
  Sede get sede;
}

class Chofer implements Cuenta {
  Chofer({
    required this.nombre,
    required this.apellidos,
    this.usuarioId,
    this.foto,
    this.fotoRuta,
    this.documento = '',
    this.domicilio,
    this.licencia = '',
    this.categoria = 'C',
    this.vencimiento = '',
    this.camionHabitual,
  });

  String nombre, apellidos, licencia, categoria, vencimiento;
  String? camionHabitual;

  /// Su cuenta para entrar a la app (estado, teléfono y correo).
  @override
  String? usuarioId;
  @override
  Uint8List? foto;

  @override
  String? fotoRuta;

  void copiar(Chofer o) {
    nombre = o.nombre;
    apellidos = o.apellidos;
    licencia = o.licencia;
    categoria = o.categoria;
    vencimiento = o.vencimiento;
    camionHabitual = o.camionHabitual;
    documento = o.documento;
    domicilio = o.domicilio;
    if (fotoRuta != o.fotoRuta) foto = null; // se descarga la nueva
    fotoRuta = o.fotoRuta;
  }

  /// Carnet de identidad (Cuba), CURP (México) o ID/pasaporte (EE. UU. y Canadá). Lo escribe el chofer.
  String documento;

  /// Dónde vive el chofer (país de su empresa). Null hasta que activa su cuenta.
  Sede? domicilio;

  /// La sede de su empresa: el chofer trabaja desde ahí y no la puede cambiar.
  @override
  Sede get sede {
    final id = usuario?.empresaId;
    return id == null ? const Sede() : cuentas.empresa(id).sede;
  }

  /// "Calle 10 #45, Arroyo Naranjo, La Habana" (sin país), o "" si aún no lo ha puesto.
  String get domicilioResumen => domicilio?.resumenSinPais ?? '';

  Usuario? get usuario => cuentas.buscarUsuario(usuarioId);
  EstadoCuenta get estado => usuario?.estado ?? EstadoCuenta.inactiva;
  bool get activo => estado == EstadoCuenta.activa;
  bool get pendiente => estado == EstadoCuenta.pendiente;

  @override
  String get telefono => usuario?.telefono ?? '';
  @override
  String get correo => usuario?.correo ?? '';

  String get completo => '$nombre $apellidos'.trim();

  @override
  String get nombreCompleto => completo;
}

class Cliente {
  Cliente({
    String? id,
    required this.nombre,
    this.esEmpresa = true,
    this.telefono = '',
    this.correo = '',
    this.direccion = '',
  }) : id = id ?? nuevoId();

  final String id;
  String nombre, telefono, correo, direccion;
  bool esEmpresa;
  String get tipo => esEmpresa ? 'Empresa' : 'Persona';

  void copiar(Cliente o) {
    nombre = o.nombre;
    telefono = o.telefono;
    correo = o.correo;
    direccion = o.direccion;
    esEmpresa = o.esEmpresa;
  }
}

class Incidencia {
  Incidencia({
    String? id,
    required this.tipo,
    required this.viaje,
    required this.descripcion,
    required this.fecha,
    this.estado = EstadoIncidencia.abierta,
    this.fotoRuta,
    this.latitud,
    this.longitud,
    this.resolucion = '',
  }) : id = id ?? nuevoId();

  final String id;

  /// [viaje] es el id de su viaje (o el código, en los datos de ejemplo).
  String tipo, viaje, descripcion, fecha;
  EstadoIncidencia estado;
  String? fotoRuta;
  double? latitud, longitud;
  String resolucion;

  void copiar(Incidencia o) {
    tipo = o.tipo;
    viaje = o.viaje;
    descripcion = o.descripcion;
    fecha = o.fecha;
    estado = o.estado;
    fotoRuta = o.fotoRuta;
    latitud = o.latitud;
    longitud = o.longitud;
    resolucion = o.resolucion;
  }
}

/// Un aviso del servidor. Guarda el tipo y los datos: el texto se compone en el idioma actual.
class Aviso {
  Aviso({
    required this.id,
    required this.tipo,
    required this.creadoEn,
    this.datos = const {},
    this.viajeId,
    this.leido = false,
  });

  /// [creadoEn] es la hora del servidor, tal cual, para poder devolvérsela exacta.
  final String id, tipo, creadoEn;
  final Map<String, dynamic> datos;
  final String? viajeId;
  bool leido;

  DateTime get fecha => DateTime.parse(creadoEn).toLocal();

  static const _titulos = {
    'viajeAsignado': 'Viaje nuevo',
    'viajeCambiado': 'Viaje modificado',
    'viajeRetirado': 'Viaje retirado',
    'viajeCancelado': 'Viaje cancelado',
    'viajeAceptado': 'Viaje aceptado',
    'viajeRechazado': 'Viaje rechazado',
    'viajeIniciado': 'Viaje iniciado',
    'viajeLlegada': 'Llegada al destino',
    'viajeEntregado': 'Viaje entregado',
    'incidencia': 'Nueva incidencia',
  };

  String get titulo => tr(_titulos[tipo] ?? 'Aviso');

  /// "TRP-0147 · Ana Gómez · Habana → Matanzas": lo que traiga cada tipo.
  String get detalle => [
    datos['codigo'],
    datos['chofer'],
    if (datos['origen'] != null) '${datos['origen']} → ${datos['destino']}',
    datos['camion'],
    if (datos['tipo'] != null) tr('${datos['tipo']}'),
    datos['motivo'],
    datos['nota'],
  ].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
}

class Gasto {
  Gasto({
    String? id,
    required this.viaje,
    required this.categoria,
    required this.importe,
    required this.fecha,
    this.moneda = 'USD',
    this.descripcion = '',
    this.comprobanteRuta,
  }) : id = id ?? nuevoId();

  final String id;

  /// [viaje] es el id de su viaje (o el código, en los datos de ejemplo).
  final String viaje, categoria, fecha, moneda, descripcion;
  final double importe;
  final String? comprobanteRuta;
}

/// 2400 -> "2 400"  |  8.5 -> "8.5"
String numero(num valor) {
  final partes = valor.toStringAsFixed(valor == valor.roundToDouble() ? 0 : 2).split('.');
  final entero = partes.first.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ');
  return partes.length > 1 ? '$entero.${partes[1]}' : entero;
}

String iniciales(String nombre) {
  return nombre.trim().split(RegExp(r'\s+')).take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// "09/12 06:00": cómo se ven las fechas de los viajes.
String fechaViaje(DateTime d) => '${_dos(d.day)}/${_dos(d.month)} ${_dos(d.hour)}:${_dos(d.minute)}';

/// "14/12/2026" -> fecha. Null si no es una fecha real (31/02/2026).
DateTime? leerFecha(String texto) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(texto.trim());
  if (m == null) return null;
  final dia = int.parse(m[1]!), mes = int.parse(m[2]!), anio = int.parse(m[3]!);
  final d = DateTime(anio, mes, dia);
  return d.day == dia && d.month == mes ? d : null;
}

/// "14/12/2026" -> "2026-12-14", como la quiere la base de datos. Null si está vacía o mal escrita.
String? fechaIso(String texto) {
  final d = leerFecha(texto);
  return d == null ? null : '${d.year}-${_dos(d.month)}-${_dos(d.day)}';
}
