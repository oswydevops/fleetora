// Guarda los datos de la app en el teléfono (SharedPreferences) para que no se
// pierdan al cerrarla. Todo se serializa como un único JSON con número de versión.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'almacen.dart' show DatosFlota;
import 'modelos.dart';

/// Los datos de la nube y los de la demostración local se guardan por separado.
String get _clave => cuentas is ServicioCuentasLocal ? 'fleetora.datos' : 'fleetora.nube';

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

// Fotos que aún no se han podido subir, cada una con su ruta en el servidor.
const _claveArchivo = 'fleetora.archivo.';

Future<void> guardarArchivo(String ruta, Uint8List bytes) async =>
    (await SharedPreferences.getInstance()).setString('$_claveArchivo$ruta', base64Encode(bytes));

Future<Uint8List?> leerArchivo(String ruta) async {
  final t = (await SharedPreferences.getInstance()).getString('$_claveArchivo$ruta');
  return t == null ? null : base64Decode(t);
}

Future<void> borrarArchivo(String ruta) async => (await SharedPreferences.getInstance()).remove('$_claveArchivo$ruta');

Future<void> borrarArchivos() async {
  final prefs = await SharedPreferences.getInstance();
  for (final k in prefs.getKeys().where((k) => k.startsWith(_claveArchivo)).toList()) {
    await prefs.remove(k);
  }
}

// ---------------------------------------------------------------- Modelos <-> JSON

T _enum<T extends Enum>(List<T> valores, Object? nombre, T porDefecto) =>
    valores.firstWhere((v) => v.name == nombre, orElse: () => porDefecto);

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

Map<String, dynamic> sedeAJson(Sede s) => sedeAMapa(s);
Sede sedeDeJson(Map<String, dynamic>? j) => sedeDeMapa(j);

Map<String, dynamic> choferAJson(Chofer c) => {
  'usuarioId': c.usuarioId,
  'foto': c.foto == null ? null : base64Encode(c.foto!),
  'fotoRuta': c.fotoRuta,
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
  fotoRuta: j['fotoRuta'],
  documento: j['documento'] ?? '',
  domicilio: j['domicilio'] == null ? null : sedeDeJson(j['domicilio']),
  licencia: j['licencia'] ?? '',
  categoria: j['categoria'] ?? 'C',
  vencimiento: j['vencimiento'] ?? '',
  camionHabitual: j['camionHabitual'],
);

Map<String, dynamic> clienteAJson(Cliente c) => {
  'id': c.id,
  'nombre': c.nombre,
  'esEmpresa': c.esEmpresa,
  'telefono': c.telefono,
  'correo': c.correo,
  'direccion': c.direccion,
};

Cliente clienteDeJson(Map<String, dynamic> j) => Cliente(
  id: j['id'],
  nombre: j['nombre'] ?? '',
  esEmpresa: j['esEmpresa'] ?? true,
  telefono: j['telefono'] ?? '',
  correo: j['correo'] ?? '',
  direccion: j['direccion'] ?? '',
);

Map<String, dynamic> camionAJson(Camion c) => {
  'id': c.id,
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
  id: j['id'],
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
  'id': v.id,
  'clienteId': v.clienteId,
  'choferId': v.choferId,
  'camionId': v.camionId,
  'salidaEn': v.salidaEn?.toIso8601String(),
  'llegadaEn': v.llegadaEn?.toIso8601String(),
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
  id: j['id'],
  clienteId: j['clienteId'],
  choferId: j['choferId'],
  camionId: j['camionId'],
  salidaEn: DateTime.tryParse(j['salidaEn'] ?? ''),
  llegadaEn: DateTime.tryParse(j['llegadaEn'] ?? ''),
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
  'id': i.id,
  'tipo': i.tipo,
  'viaje': i.viaje,
  'descripcion': i.descripcion,
  'fecha': i.fecha,
  'estado': i.estado.name,
  'fotoRuta': i.fotoRuta,
  'latitud': i.latitud,
  'longitud': i.longitud,
  'resolucion': i.resolucion,
};

Incidencia incidenciaDeJson(Map<String, dynamic> j) => Incidencia(
  id: j['id'],
  tipo: j['tipo'] ?? '',
  viaje: j['viaje'] ?? '',
  descripcion: j['descripcion'] ?? '',
  fecha: j['fecha'] ?? '',
  estado: _enum(EstadoIncidencia.values, j['estado'], EstadoIncidencia.abierta),
  fotoRuta: j['fotoRuta'],
  latitud: j['latitud'],
  longitud: j['longitud'],
  resolucion: j['resolucion'] ?? '',
);

Map<String, dynamic> gastoAJson(Gasto g) => {
  'id': g.id,
  'viaje': g.viaje,
  'categoria': g.categoria,
  'importe': g.importe,
  'fecha': g.fecha,
  'moneda': g.moneda,
  'descripcion': g.descripcion,
  'comprobanteRuta': g.comprobanteRuta,
};

Gasto gastoDeJson(Map<String, dynamic> j) => Gasto(
  id: j['id'],
  viaje: j['viaje'] ?? '',
  categoria: j['categoria'] ?? '',
  importe: _num(j['importe']),
  fecha: j['fecha'] ?? '',
  moneda: j['moneda'] ?? 'USD',
  descripcion: j['descripcion'] ?? '',
  comprobanteRuta: j['comprobanteRuta'],
);

Map<String, dynamic> avisoAJson(Aviso a) => {
  'id': a.id,
  'tipo': a.tipo,
  'creadoEn': a.creadoEn,
  'datos': a.datos,
  'viajeId': a.viajeId,
  'leido': a.leido,
};

Aviso avisoDeJson(Map<String, dynamic> j) => Aviso(
  id: j['id'],
  tipo: j['tipo'] ?? '',
  creadoEn: j['creadoEn'],
  datos: j['datos'] ?? const {},
  viajeId: j['viajeId'],
  leido: j['leido'] ?? false,
);

List<T> listaDeJson<T>(Object? lista, T Function(Map<String, dynamic>) deJson) => [
  for (final e in (lista as List? ?? const [])) deJson(e as Map<String, dynamic>),
];

Map<String, dynamic> flotaAJson(DatosFlota f) => {
  'demo': f.demo,
  'fotoPropietario': f.fotoPropietario == null ? null : base64Encode(f.fotoPropietario!),
  'fotoRutaPropietario': f.fotoRutaPropietario,
  'nombrePropietario': f.nombrePropietario,
  'apellidosPropietario': f.apellidosPropietario,
  'documentoPropietario': f.documentoPropietario,
  'clientes': [for (final c in f.clientes) clienteAJson(c)],
  'camiones': [for (final c in f.camiones) camionAJson(c)],
  'choferes': [for (final c in f.choferes) choferAJson(c)],
  'viajes': [for (final v in f.viajes) viajeAJson(v)],
  'incidencias': [for (final i in f.incidencias) incidenciaAJson(i)],
  'gastos': [for (final g in f.gastos) gastoAJson(g)],
  'avisos': [for (final a in f.avisos) avisoAJson(a)],
};

DatosFlota flotaDeJson(Map<String, dynamic> j) => DatosFlota(
  demo: j['demo'] ?? false,
  fotoPropietario: j['fotoPropietario'] == null ? null : base64Decode(j['fotoPropietario']),
  fotoRutaPropietario: j['fotoRutaPropietario'],
  nombrePropietario: j['nombrePropietario'] ?? '',
  apellidosPropietario: j['apellidosPropietario'] ?? '',
  documentoPropietario: j['documentoPropietario'] ?? '',
  clientes: listaDeJson(j['clientes'], clienteDeJson),
  camiones: listaDeJson(j['camiones'], camionDeJson),
  choferes: listaDeJson(j['choferes'], choferDeJson),
  viajes: listaDeJson(j['viajes'], viajeDeJson),
  incidencias: listaDeJson(j['incidencias'], incidenciaDeJson),
  gastos: listaDeJson(j['gastos'], gastoDeJson),
  avisos: listaDeJson(j['avisos'], avisoDeJson),
);
