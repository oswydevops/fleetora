// Pantallas: Lista de viajes y Detalle del viaje.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/mapa.dart';
import '../../widgets/tarjeta_viaje.dart';
import 'operaciones.dart';
import 'viaje_formularios.dart';

class AdViajes extends StatefulWidget {
  const AdViajes({super.key, this.filtroInicial = 'Todos'});
  final String filtroInicial;

  @override
  State<AdViajes> createState() => _AdViajesState();
}

class _AdViajesState extends State<AdViajes> {
  late String _filtro = widget.filtroInicial;
  String _buscar = '';

  static const _filtros = <String, List<EstadoViaje>>{
    'Todos': EstadoViaje.values,
    'Pendientes': [EstadoViaje.pendiente],
    'Asignados': [EstadoViaje.asignado, EstadoViaje.aceptado],
    'En curso': [EstadoViaje.enCurso, EstadoViaje.llegada, EstadoViaje.entregado],
    'Completados': [EstadoViaje.completado],
    'Cancelados': [EstadoViaje.cancelado],
  };

  List<Viaje> get _visibles {
    final texto = _buscar.toLowerCase();
    return almacen.viajes.where((v) {
      return !v.archivado &&
          _filtros[_filtro]!.contains(v.estado) &&
          '${v.codigo} ${v.cliente} ${v.chofer ?? ''}'.toLowerCase().contains(texto);
    }).toList();
  }

  void _abrirViaje(Viaje v) {
    abrir(context, switch (v.estado) {
      EstadoViaje.pendiente => AdAsignar(v.codigo),
      EstadoViaje.entregado => AdRevisar(v.codigo),
      _ => AdDetalle(v.codigo),
    });
  }

  String _pie(Viaje v) {
    if (v.chofer == null) return 'Sin chofer ni camión';
    final base = '${v.chofer} · ${v.camion}';
    return v.estado == EstadoViaje.entregado ? '$base · ${tr('por revisar')}' : base;
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Viajes',
      subtitulo: tr('{n} de {total} · filtrados por estado', {'n': _visibles.length, 'total': almacen.totalViajes}),
      accion: BotonRedondo(Icons.add, () => abrir(context, const AdCrearViaje()), etiqueta: 'Crear viaje'),
      barra: const BarraAdmin(1),
      contenido: (context) => [
        TextField(
          onChanged: (t) => setState(() => _buscar = t),
          style: estilo(15),
          decoration: decoracionCampo(ayuda: 'Código, cliente o chofer', icono: Icons.search),
        ),
        Pastillas(_filtros.keys.toList(), elegida: _filtro, alElegir: (f) => setState(() => _filtro = f)),
        for (final v in _visibles) TarjetaViaje(v, alTocar: () => _abrirViaje(v), pie: _pie(v)),
        if (_visibles.isEmpty) const TextoGris('No hay viajes con este filtro.', centrado: true),
      ],
    );
  }
}

class AdDetalle extends StatelessWidget {
  const AdDetalle(this.codigo, {super.key});
  final String codigo;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: codigo,
      subtitulo: almacen.viaje(codigo).cliente,
      atras: true,
      accion: ListenableBuilder(
        listenable: almacen,
        builder: (_, _) => Etiqueta(almacen.viaje(codigo).estado.nombre, almacen.viaje(codigo).estado.color),
      ),
      barra: const BarraAdmin(1),
      contenido: (context) {
        final v = almacen.viaje(codigo);
        final incidencia = almacen.incidenciaActiva(codigo);
        final gastos = almacen.totalGastos(codigo);
        final telefono = almacen.clientePorNombre(v.cliente)?.telefono ?? '';
        final abiertoACambios = v.estado.index < EstadoViaje.entregado.index;
        return [
          if (incidencia != null)
            Tarjeta(
              borde: C.ambar.withValues(alpha: 0.4),
              alTocar: () => abrir(context, AdIncidenciaDetalle(incidencia)),
              child: Fila(
                icono: Icons.warning_amber_rounded,
                color: C.ambar,
                titulo: '${tr('Con incidencia')} · ${tr(incidencia.tipo)}',
                detalle: '${incidencia.estado.nombre} · ${tr('reportada {fecha}', {'fecha': incidencia.fecha})}',
                fin: const Icon(Icons.chevron_right, color: C.gris),
              ),
            ),
          MapaViaje(v),
          if (v.estado == EstadoViaje.enCurso)
            const Row(spacing: 8, children: [Etiqueta('En línea', C.verde), TextoGris('Última ubicación hace 20 s')]),
          TablaDatos({
            'Cliente': telefono.isEmpty ? v.cliente : '${v.cliente} · $telefono',
            'Origen': v.origen,
            'Destino': v.destino,
            'Salida / llegada est.': '${v.salida} / ${v.llegadaEstimada}',
            'Mercancía': v.carga,
            'Chofer / camión': v.chofer == null ? 'Sin asignar' : '${v.chofer} · ${v.camion}',
            'Precio': '${numero(v.precio)} ${v.moneda}',
            'Observaciones': v.observaciones.isEmpty ? '—' : v.observaciones,
          }),
          Tarjeta(
            alTocar: () => abrir(context, AdGastos(codigoInicial: codigo)),
            child: Bloque([
              Par(
                Bloque(espacio: 2, [
                  const TextoGris('Gastos registrados'),
                  Text('${numero(gastos)} ${v.moneda}', style: estilo(20, FontWeight.w700)),
                ]),
                Bloque(espacio: 2, [
                  const TextoGris('Rentabilidad estimada'),
                  Text('${numero(v.precio - gastos)} ${v.moneda}', style: estilo(20, FontWeight.w700, C.verde)),
                ]),
              ),
              const TextoGris('Precio − gastos. No incluye salarios, depreciación ni costos indirectos.'),
            ]),
          ),
          const Seccion('Historial de estados'),
          Tarjeta(
            child: Bloque(espacio: 12, [
              for (final e in v.historial)
                Fila(
                  icono: Icons.circle,
                  titulo: e.estado.nombre,
                  detalle: '${e.actor} · ${e.cuando}${e.nota.isEmpty ? '' : ' · ${e.nota}'}',
                ),
              if (v.estado == EstadoViaje.enCurso)
                const Fila(
                  icono: Icons.circle_outlined,
                  color: C.gris,
                  titulo: 'Llegada al destino',
                  detalle: 'Pendiente',
                ),
            ]),
          ),
          if (v.estado == EstadoViaje.entregado)
            BotonPrincipal('Revisar y cerrar', () => abrir(context, AdRevisar(codigo))),
          if (abiertoACambios && v.estado != EstadoViaje.cancelado)
            Par(
              BotonSecundario('Reasignar', () => abrir(context, AdAsignar(codigo))),
              BotonSecundario('Cancelar viaje', () => abrir(context, AdCancelar(codigo)), color: C.rojo),
            ),
        ];
      },
    );
  }
}
