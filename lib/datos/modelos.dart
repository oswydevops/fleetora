// Las "cosas" que maneja la app: viajes, camiones, choferes, clientes...
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import '../tema.dart';
import 'cuentas.dart';

export 'cuentas.dart';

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
    List<Evento>? historial,
  }) : historial = historial ?? [];

  final String codigo;
  String cliente, tipo, origen, destino, salida, llegadaEstimada;
  String mercancia, unidad, moneda, observaciones;
  double peso, precio;
  EstadoViaje estado;
  String? chofer;
  String? camion;

  /// Los viajes archivados solo salen en el historial del chofer.
  final bool archivado;
  final List<Evento> historial;

  /// "La Habana, Almacén Central" -> "La Habana"
  String get ruta => '${origen.split(',').first} → ${destino.split(',').first}';
  String get carga => '$mercancia · ${numero(peso)} $unidad';
}

class Camion {
  Camion({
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
  });

  String matricula, marca, modelo, tipo, unidad;
  int anio, kilometraje;
  double capacidad;
  EstadoCamion estado;
  String? choferHabitual;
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

  /// Sede de la empresa (el chofer solo la ve; la cambia el Propietario).
  Sede get sede;
}

class Chofer implements Cuenta {
  Chofer({
    required this.nombre,
    required this.apellidos,
    this.usuarioId,
    this.foto,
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
  Cliente({required this.nombre, this.esEmpresa = true, this.telefono = '', this.correo = '', this.direccion = ''});

  String nombre, telefono, correo, direccion;
  bool esEmpresa;
  String get tipo => esEmpresa ? 'Empresa' : 'Persona';
}

class Incidencia {
  Incidencia({
    required this.tipo,
    required this.viaje,
    required this.descripcion,
    required this.fecha,
    this.estado = EstadoIncidencia.abierta,
    this.conFoto = false,
    this.resolucion = '',
  });

  final String tipo, viaje, descripcion, fecha;
  EstadoIncidencia estado;
  final bool conFoto;
  String resolucion;
}

class Gasto {
  Gasto({
    required this.viaje,
    required this.categoria,
    required this.importe,
    required this.fecha,
    this.moneda = 'USD',
    this.descripcion = '',
    this.conComprobante = false,
  });

  final String viaje, categoria, fecha, moneda, descripcion;
  final double importe;
  final bool conComprobante;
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
