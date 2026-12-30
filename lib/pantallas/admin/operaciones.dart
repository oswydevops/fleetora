// Pantallas: Incidencias (lista y detalle) y Gastos.
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/mapa.dart';
import '../../widgets/perfil.dart';
import 'viajes.dart';

class AdIncidencias extends StatefulWidget {
  const AdIncidencias({super.key});

  @override
  State<AdIncidencias> createState() => _AdIncidenciasState();
}

class _AdIncidenciasState extends State<AdIncidencias> {
  String _filtro = 'Todas';

  static const _filtros = {
    'Todas': null,
    'Abiertas': EstadoIncidencia.abierta,
    'Revisadas': EstadoIncidencia.revisada,
    'Resueltas': EstadoIncidencia.resuelta,
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Incidencias',
      subtitulo: tr('{n} activas', {'n': almacen.incidenciasActivas}),
      atras: true,
      barra: const BarraAdmin(4),
      contenido: (context) => [
        Pastillas(_filtros.keys.toList(), elegida: _filtro, alElegir: (f) => setState(() => _filtro = f)),
        if (almacen.incidencias.isEmpty) const TextoGris('No hay incidencias reportadas.', centrado: true),
        for (final i in almacen.incidencias.where((i) => _filtros[_filtro] == null || i.estado == _filtros[_filtro]))
          Tarjeta(
            alTocar: () => abrir(context, AdIncidenciaDetalle(i)),
            child: Fila(
              icono: Icons.warning_amber_rounded,
              color: i.estado.color,
              titulo: i.tipo,
              detalle:
                  '${almacen.viaje(i.viaje).codigo} · ${almacen.viaje(i.viaje).camion ?? '—'}\n${i.fecha} · ${almacen.viaje(i.viaje).chofer ?? '—'}',
              fin: Etiqueta(i.estado.nombre, i.estado.color),
            ),
          ),
      ],
    );
  }
}

class AdIncidenciaDetalle extends StatefulWidget {
  const AdIncidenciaDetalle(this.incidencia, {super.key});
  final Incidencia incidencia;

  @override
  State<AdIncidenciaDetalle> createState() => _AdIncidenciaDetalleState();
}

class _AdIncidenciaDetalleState extends State<AdIncidenciaDetalle> {
  /// Punto donde se reportó, si el teléfono del chofer lo pudo dar.
  LatLng? get _lugar {
    final i = widget.incidencia;
    return i.latitud == null || i.longitud == null ? null : LatLng(i.latitud!, i.longitud!);
  }

  late final _resolucion = TextEditingController(text: widget.incidencia.resolucion);

  @override
  void dispose() {
    _resolucion.dispose();
    super.dispose();
  }

  void _marcar(EstadoIncidencia estado) {
    if (estado == EstadoIncidencia.resuelta && _resolucion.text.trim().isEmpty) {
      aviso(context, 'Escribe qué se hizo antes de resolver');
      return;
    }
    almacen.marcarIncidencia(widget.incidencia, estado, _resolucion.text.trim());
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final i = widget.incidencia;
    final v = almacen.viaje(i.viaje), lugar = _lugar;
    return Pantalla(
      titulo: i.tipo,
      subtitulo: '${v.codigo} · ${v.camion ?? '—'}',
      atras: true,
      accion: Etiqueta(i.estado.nombre, i.estado.color),
      contenido: (context) => [
        TablaDatos({
          'Reportada': i.fecha,
          'Chofer': v.chofer ?? '—',
          'Ubicación GPS': lugar == null
              ? '—'
              : '${lugar.latitude.toStringAsFixed(4)}, ${lugar.longitude.toStringAsFixed(4)}',
        }),
        MapaViaje(v, alto: 190, camiones: [if (lugar != null) PuntoMapa(lugar, '!', C.ambar)]),
        Tarjeta(child: Bloque([const TextoGris('Descripción'), Text(i.descripcion, style: estilo(14))])),
        if (i.fotoRuta != null) FotoGuardada('Foto adjunta', i.fotoRuta, vacia: 'No se pudo cargar la foto'),
        TextButton(
          onPressed: () => abrir(context, AdDetalle(i.viaje)),
          child: Text(tr('Ver viaje {codigo} →', {'codigo': v.codigo}), style: estilo(14, FontWeight.w700, C.naranja)),
        ),
        Campo('Documentar resolución', control: _resolucion, ayuda: 'Qué se hizo y cuándo', lineas: 3),
        Par(
          BotonSecundario('Marcar revisada', () => _marcar(EstadoIncidencia.revisada)),
          BotonPrincipal('Resuelta', () => _marcar(EstadoIncidencia.resuelta)),
        ),
      ],
    );
  }
}

class AdGastos extends StatefulWidget {
  const AdGastos({super.key, this.viajeId});

  /// null = el viaje más reciente.
  final String? viajeId;

  @override
  State<AdGastos> createState() => _AdGastosState();
}

class _AdGastosState extends State<AdGastos> {
  late String? _id = widget.viajeId ?? almacen.viajes.where((v) => !v.archivado).firstOrNull?.id;

  static const iconos = {
    'Combustible': Icons.local_gas_station_outlined,
    'Peajes': Icons.toll_outlined,
    'Reparación': Icons.build_outlined,
    'Alimentación/dietas': Icons.restaurant_outlined,
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    String nombre(Viaje v) => '${v.codigo} · ${v.ruta}';
    return Pantalla(
      titulo: 'Gastos',
      subtitulo: 'Resumen básico por viaje',
      atras: true,
      barra: const BarraAdmin(4),
      contenido: (context) {
        final id = _id;
        if (id == null) return const [TextoGris('Todavía no hay viajes.', centrado: true)];
        final v = almacen.viaje(id);
        final total = almacen.totalGastos(v);
        final lista = almacen.gastosDe(v);
        final viajes = {v, ...almacen.viajes.where((x) => !x.archivado)};
        return [
          Selector(
            'Viaje',
            key: ValueKey(nombre(v)),
            valor: nombre(v),
            opciones: [for (final x in viajes) nombre(x)],
            alCambiar: (n) => setState(() => _id = viajes.firstWhere((x) => nombre(x) == n).id),
          ),
          Tarjeta(
            child: Bloque([
              Par(
                Bloque(espacio: 2, [
                  const TextoGris('Total acumulado'),
                  Text('${numero(total)} ${v.moneda}', style: estilo(22, FontWeight.w700)),
                ]),
                Bloque(espacio: 2, [
                  const TextoGris('Rentabilidad estimada'),
                  Text('${numero(v.precio - total)} ${v.moneda}', style: estilo(22, FontWeight.w700, C.verde)),
                ]),
              ),
              TextoGris(
                tr(
                  'Precio {precio} − gastos {gastos}. Estimación simple: no incluye salarios, depreciación ni otros costos.',
                  {'precio': '${numero(v.precio)} ${v.moneda}', 'gastos': '${numero(total)} ${v.moneda}'},
                ),
              ),
            ]),
          ),
          const Seccion('Gastos del viaje'),
          if (lista.isEmpty) const TextoGris('Sin gastos registrados.'),
          if (lista.isNotEmpty)
            Tarjeta(
              child: Bloque(espacio: 12, [
                for (final g in lista)
                  Fila(
                    icono: iconos[g.categoria] ?? Icons.receipt_long_outlined,
                    titulo: g.categoria,
                    detalle: [g.fecha, g.descripcion].where((t) => t.isNotEmpty).join(' · '),
                    fin: Text('${numero(g.importe)} ${g.moneda}', style: estilo(14, FontWeight.w700)),
                  ),
              ]),
            ),
          for (final g in lista.where((g) => g.comprobanteRuta != null))
            FotoGuardada(
              '${tr('Comprobante')} · ${tr(g.categoria)}',
              g.comprobanteRuta,
              vacia: 'No se pudo cargar la foto',
            ),
        ];
      },
    );
  }
}
