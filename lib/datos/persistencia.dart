// Guarda los datos de la app en el teléfono (SharedPreferences) para que no se
// pierdan al cerrarla. Todo se serializa como un único JSON con número de versión.
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'almacen.dart' show DatosFlota;
import 'modelos.dart';

const _clave = 'fleetora.datos';

/// Sube este número si cambia la forma de los datos guardados de manera incompatible.
const versionDatos = 2;

/// Lee el JSON guardado. Null si no hay nada (primera vez) o si está dañado.
Future<Map<String, dynamic>?> leerDatos() async {
  try {
    final texto = (await SharedPreferences.getInstance()).getString(_clave);
    if (texto == null) return null;
    final json = jsonDecode(texto) as Map<String, dynamic>;
    return json['version'] == versionDatos ? json : null;
  } catch (_) {
    return null;
  }
}

Future<void> escribirDatos(Map<String, dynamic> datos) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_clave, jsonEncode({'version': versionDatos, ...datos}));
}

Future<void> borrarDatos() async => (await SharedPreferences.getInstance()).remove(_clave);

// ---------------------------------------------------------------- Modelos <-> JSON

T _enum<T extends Enum>(List<T> valores, Object? nombre, T porDefecto) =>
    valores.firstWhere((v) => v.name == nombre, orElse: () => porDefecto);

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

Map<String, dynamic> sedeAJson(Sede s) => sedeAMapa(s);
Sede sedeDeJson(Map<String, dynamic>? j) => sedeDeMapa(j);

Map<String, dynamic> choferAJson(Chofer c) => {
  'usuarioId': c.usuarioId,
  'foto': c.foto == null ? null : base64Encode(c.foto!),
  'documento': c.documento,
  'domicilio': c.domicilio == null ? null : sedeAJson(c.domicilio!),
  'nombre': c.nombre,
  'apellidos': c.apellidos,
  'licencia': c.licencia,
  'categoria': c.categoria,
  'vencimiento': c.vencimiento,
  'camionHabitual': c.camionHabitual,
};

Chofer choferDeJson(Map<String, dynamic> j) => Chofer(
  nombre: j['nombre'] ?? '',
  apellidos: j['apellidos'] ?? '',
  usuarioId: j['usuarioId'],
  foto: j['foto'] == null ? null : base64Decode(j['foto']),
  documento: j['documento'] ?? '',
  domicilio: j['domicilio'] == null ? null : sedeDeJson(j['domicilio']),
  licencia: j['licencia'] ?? '',
  categoria: j['categoria'] ?? 'C',
  vencimiento: j['vencimiento'] ?? '',
  camionHabitual: j['camionHabitual'],
);

Map<String, dynamic> clienteAJson(Cliente c) => {
  'nombre': c.nombre,
  'esEmpresa': c.esEmpresa,
  'telefono': c.telefono,
  'correo': c.correo,
  'direccion': c.direccion,
};

Cliente clienteDeJson(Map<String, dynamic> j) => Cliente(
  nombre: j['nombre'] ?? '',
  esEmpresa: j['esEmpresa'] ?? true,
  telefono: j['telefono'] ?? '',
  correo: j['correo'] ?? '',
  direccion: j['direccion'] ?? '',
);

Map<String, dynamic> camionAJson(Camion c) => {
  'matricula': c.matricula,
  'marca': c.marca,
  'modelo': c.modelo,
  'anio': c.anio,
  'tipo': c.tipo,
  'capacidad': c.capacidad,
  'unidad': c.unidad,
  'estado': c.estado.name,
  'kilometraje': c.kilometraje,
  'choferHabitual': c.choferHabitual,
};

Camion camionDeJson(Map<String, dynamic> j) => Camion(
  matricula: j['matricula'] ?? '',
  marca: j['marca'] ?? '',
  modelo: j['modelo'] ?? '',
  anio: (j['anio'] as num?)?.toInt() ?? 0,
  tipo: j['tipo'] ?? '',
  capacidad: _num(j['capacidad']),
  unidad: j['unidad'] ?? 't',
  estado: _enum(EstadoCamion.values, j['estado'], EstadoCamion.disponible),
  kilometraje: (j['kilometraje'] as num?)?.toInt() ?? 0,
  choferHabitual: j['choferHabitual'],
);

Map<String, dynamic> _eventoAJson(Evento e) => {
  'estado': e.estado.name,
  'actor': e.actor,
  'cuando': e.cuando,
  'nota': e.nota,
};

Evento _eventoDeJson(Map<String, dynamic> j) => Evento(
  _enum(EstadoViaje.values, j['estado'], EstadoViaje.pendiente),
  j['actor'] ?? '',
  j['cuando'] ?? '',
  j['nota'] ?? '',
);

Map<String, dynamic> viajeAJson(Viaje v) => {
  'codigo': v.codigo,
  'cliente': v.cliente,
  'origen': v.origen,
  'destino': v.destino,
  'tipo': v.tipo,
  'salida': v.salida,
  'llegadaEstimada': v.llegadaEstimada,
  'mercancia': v.mercancia,
  'peso': v.peso,
  'unidad': v.unidad,
  'precio': v.precio,
  'moneda': v.moneda,
  'observaciones': v.observaciones,
  'estado': v.estado.name,
  'chofer': v.chofer,
  'camion': v.camion,
  'archivado': v.archivado,
  'historial': [for (final e in v.historial) _eventoAJson(e)],
};

Viaje viajeDeJson(Map<String, dynamic> j) => Viaje(
  codigo: j['codigo'] ?? '',
  cliente: j['cliente'] ?? '',
  origen: j['origen'] ?? '',
  destino: j['destino'] ?? '',
  tipo: j['tipo'] ?? 'Carga general',
  salida: j['salida'] ?? '',
  llegadaEstimada: j['llegadaEstimada'] ?? '',
  mercancia: j['mercancia'] ?? '',
  peso: _num(j['peso']),
  unidad: j['unidad'] ?? 't',
  precio: _num(j['precio']),
  moneda: j['moneda'] ?? 'USD',
  observaciones: j['observaciones'] ?? '',
  estado: _enum(EstadoViaje.values, j['estado'], EstadoViaje.pendiente),
  chofer: j['chofer'],
  camion: j['camion'],
  archivado: j['archivado'] ?? false,
  historial: [for (final e in (j['historial'] as List? ?? const [])) _eventoDeJson(e)],
);

Map<String, dynamic> incidenciaAJson(Incidencia i) => {
  'tipo': i.tipo,
  'viaje': i.viaje,
  'descripcion': i.descripcion,
  'fecha': i.fecha,
  'estado': i.estado.name,
  'conFoto': i.conFoto,
  'resolucion': i.resolucion,
};

Incidencia incidenciaDeJson(Map<String, dynamic> j) => Incidencia(
  tipo: j['tipo'] ?? '',
  viaje: j['viaje'] ?? '',
  descripcion: j['descripcion'] ?? '',
  fecha: j['fecha'] ?? '',
  estado: _enum(EstadoIncidencia.values, j['estado'], EstadoIncidencia.abierta),
  conFoto: j['conFoto'] ?? false,
  resolucion: j['resolucion'] ?? '',
);

Map<String, dynamic> gastoAJson(Gasto g) => {
  'viaje': g.viaje,
  'categoria': g.categoria,
  'importe': g.importe,
  'fecha': g.fecha,
  'moneda': g.moneda,
  'descripcion': g.descripcion,
  'conComprobante': g.conComprobante,
};

Gasto gastoDeJson(Map<String, dynamic> j) => Gasto(
  viaje: j['viaje'] ?? '',
  categoria: j['categoria'] ?? '',
  importe: _num(j['importe']),
  fecha: j['fecha'] ?? '',
  moneda: j['moneda'] ?? 'USD',
  descripcion: j['descripcion'] ?? '',
  conComprobante: j['conComprobante'] ?? false,
);

List<T> listaDeJson<T>(Object? lista, T Function(Map<String, dynamic>) deJson) => [
  for (final e in (lista as List? ?? const [])) deJson(e as Map<String, dynamic>),
];

Map<String, dynamic> flotaAJson(DatosFlota f) => {
  'demo': f.demo,
  'fotoPropietario': f.fotoPropietario == null ? null : base64Encode(f.fotoPropietario!),
  'nombrePropietario': f.nombrePropietario,
  'apellidosPropietario': f.apellidosPropietario,
  'documentoPropietario': f.documentoPropietario,
  'clientes': [for (final c in f.clientes) clienteAJson(c)],
  'camiones': [for (final c in f.camiones) camionAJson(c)],
  'choferes': [for (final c in f.choferes) choferAJson(c)],
  'viajes': [for (final v in f.viajes) viajeAJson(v)],
  'incidencias': [for (final i in f.incidencias) incidenciaAJson(i)],
  'gastos': [for (final g in f.gastos) gastoAJson(g)],
};

DatosFlota flotaDeJson(Map<String, dynamic> j) => DatosFlota(
  demo: j['demo'] ?? false,
  fotoPropietario: j['fotoPropietario'] == null ? null : base64Decode(j['fotoPropietario']),
  nombrePropietario: j['nombrePropietario'] ?? '',
  apellidosPropietario: j['apellidosPropietario'] ?? '',
  documentoPropietario: j['documentoPropietario'] ?? '',
  clientes: listaDeJson(j['clientes'], clienteDeJson),
  camiones: listaDeJson(j['camiones'], camionDeJson),
  choferes: listaDeJson(j['choferes'], choferDeJson),
  viajes: listaDeJson(j['viajes'], viajeDeJson),
  incidencias: listaDeJson(j['incidencias'], incidenciaDeJson),
  gastos: listaDeJson(j['gastos'], gastoDeJson),
);
