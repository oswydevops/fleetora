// Pantallas del chofer: Asignación, Detalle, Ruta, Progreso y Entrega.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../servicios/mapas.dart';
import '../../datos/lugares.dart';
import '../../widgets/dibujos.dart';
import '../../widgets/mapa.dart';
import 'inicio.dart';
import 'reportes.dart';

class ChAsignacion extends StatefulWidget {
  const ChAsignacion(this.codigo, {super.key});
  final String codigo;

  @override
  State<ChAsignacion> createState() => _ChAsignacionState();
}

class _ChAsignacionState extends State<ChAsignacion> {
  String _motivo = '—';

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(widget.codigo);
    return Pantalla(
      titulo: 'Nuevo viaje',
      subtitulo: '${v.codigo} · ${tr('Asignado')}',
      atras: true,
      accion: const Etiqueta('Asignado', C.azul),
      contenido: (context) => [
        TablaDatos({
          'Cliente': v.cliente,
          'Origen': v.origen,
          'Destino': v.destino,
          'Salida': v.salida,
          'Llegada estimada': v.llegadaEstimada,
          'Carga': v.carga,
          'Camión': v.camion ?? '—',
        }),
        if (v.observaciones.isNotEmpty)
          Tarjeta(child: Bloque([const TextoGris('Instrucciones'), Text(v.observaciones, style: estilo(14))])),
        Selector(
          'Motivo (solo si rechazas)',
          valor: _motivo,
          opciones: const ['—', 'No disponible ese día', 'Problema con el camión', 'Otro'],
          alCambiar: (m) => setState(() => _motivo = m),
        ),
        BotonPrincipal('Aceptar viaje', () {
          almacen.aceptar(v);
          Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ChDetalle(v.codigo)));
        }, icono: Icons.check),
        BotonSecundario(
          'Rechazar viaje',
          () {
            if (_motivo == '—') {
              aviso(context, 'Elige un motivo para rechazar');
              return;
            }
            almacen.rechazar(v, _motivo);
            irA(context, const ChViajes());
          },
          icono: Icons.close,
          color: C.rojo,
        ),
      ],
    );
  }
}

class ChDetalle extends StatelessWidget {
  const ChDetalle(this.codigo, {super.key});
  final String codigo;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Detalle del viaje',
      subtitulo: codigo,
      atras: true,
      accion: ListenableBuilder(
        listenable: almacen,
        builder: (_, _) => Etiqueta(almacen.viaje(codigo).estado.nombre, almacen.viaje(codigo).estado.color),
      ),
      barra: const BarraChofer(1),
      contenido: (context) {
        final v = almacen.viaje(codigo);
        final telefono = almacen.clientePorNombre(v.cliente)?.telefono ?? '';
        final cerrado = v.estado == EstadoViaje.completado || v.estado == EstadoViaje.cancelado;
        return [
          MapaViaje(v),
          TablaDatos({
            'Cliente': telefono.isEmpty ? v.cliente : '${v.cliente} · $telefono',
            'Origen': v.origen,
            'Destino': v.destino,
            'Carga': v.carga,
            'Salida / llegada est.': '${v.salida} / ${v.llegadaEstimada}',
            'Instrucciones': v.observaciones.isEmpty ? '—' : v.observaciones,
          }),
          if (!cerrado) ...[
            Par(
              BotonSecundario('Navegar', () => abrir(context, const ChRuta()), icono: Icons.navigation_outlined),
              BotonSecundario(
                'Llamar',
                () => aviso(context, tr('Llamada simulada a {tel}', {'tel': telefono})),
                icono: Icons.call_outlined,
              ),
            ),
            Par(
              BotonSecundario(
                'Incidencia',
                () => abrir(context, ChIncidencia(codigo)),
                icono: Icons.warning_amber_rounded,
              ),
              BotonSecundario('Gasto', () => abrir(context, ChGasto(codigo)), icono: Icons.receipt_long_outlined),
            ),
            BotonPrincipal(
              'Progreso y acciones',
              () => abrir(context, ChProgreso(codigo)),
              icono: Icons.route_outlined,
            ),
          ],
        ];
      },
    );
  }
}

class ChRuta extends StatelessWidget {
  const ChRuta({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      barra: const BarraChofer(2),
      contenido: (context) {
        final v = almacen.viajeActivo;
        if (v == null) {
          return const [
            MapaFleetora(alto: 360, interactivo: true),
            Tarjeta(child: TextoGris('No hay un viaje en curso para navegar.', tamano: 13)),
          ];
        }
        return [
          MapaViaje(v, alto: MediaQuery.sizeOf(context).height * 0.42, interactivo: true, conMiUbicacion: true),
          const Tarjeta(
            child: Fila(
              icono: Icons.gps_fixed,
              titulo: 'Compartiendo ubicación',
              detalle: 'Cada 20 s · segundo plano activo',
              fin: Etiqueta('En línea', C.verde),
            ),
          ),
          Tarjeta(
            child: Fila(
              titulo: v.destino,
              detalle: '${v.codigo} · ${v.cliente}',
              fin: FutureBuilder<Ruta>(
                future: rutaDeViaje(v),
                builder: (context, s) {
                  final r = s.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(r?.duracionTexto ?? '…', style: estilo(18, FontWeight.w700, C.naranja)),
                      TextoGris(r == null ? tr('Calculando') : '${r.aproximada ? '≈ ' : ''}${r.distanciaTexto}'),
                    ],
                  );
                },
              ),
            ),
          ),
          BotonSecundario('Navegar con app de mapas', () async {
            final destino = ubicacionDe(v.destino);
            if (destino == null) {
              aviso(context, tr('No conozco la ubicación de "{lugar}"', {'lugar': v.destino}));
            } else if (!await abrirNavegacion(destino, etiqueta: v.destino) && context.mounted) {
              aviso(context, 'No hay ninguna app de mapas instalada');
            }
          }, icono: Icons.navigation_outlined),
          if (v.estado == EstadoViaje.enCurso)
            BotonPrincipal('Llegué al destino', () {
              almacen.registrarLlegada(v);
              abrir(context, ChEntrega(v.codigo));
            }, icono: Icons.place_outlined)
          else
            BotonPrincipal('Confirmar entrega', () => abrir(context, ChEntrega(v.codigo)), icono: Icons.check),
        ];
      },
    );
  }
}

class ChProgreso extends StatelessWidget {
  const ChProgreso(this.codigo, {super.key});
  final String codigo;

  static const _pasos = [
    (EstadoViaje.asignado, 'Asignado', ''),
    (EstadoViaje.aceptado, 'Aceptado', ''),
    (EstadoViaje.enCurso, 'En curso', 'GPS activo al iniciar'),
    (EstadoViaje.llegada, 'Llegada al destino', ''),
    (EstadoViaje.entregado, 'Entrega confirmada', 'Con foto o firma opcional'),
    (EstadoViaje.completado, 'Finalizar viaje', 'El administrador lo revisa y lo cierra'),
  ];

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Progreso',
      subtitulo: '$codigo · ${tr('solo transiciones válidas')}',
      atras: true,
      contenido: (context) {
        final v = almacen.viaje(codigo);
        String detalle(EstadoViaje e, String fijo) {
          final hecho = v.historial.where((h) => h.estado == e).lastOrNull;
          if (hecho != null) return hecho.cuando;
          return e.index == v.estado.index + 1 ? 'Siguiente paso' : fijo;
        }

        return [
          Tarjeta(
            child: Bloque(espacio: 14, [
              for (final p in _pasos)
                Fila(
                  icono: p.$1.index <= v.estado.index ? Icons.circle : Icons.circle_outlined,
                  color: p.$1.index <= v.estado.index ? C.naranja : C.gris,
                  titulo: p.$2,
                  detalle: detalle(p.$1, p.$3),
                ),
            ]),
          ),
          ..._accion(context, v),
        ];
      },
    );
  }

  List<Widget> _accion(BuildContext context, Viaje v) {
    switch (v.estado) {
      case EstadoViaje.aceptado:
        return [
          BotonPrincipal('Iniciar viaje', () {
            if (!almacen.iniciar(v)) aviso(context, 'Ya tienes otro viaje activo. Termínalo primero.');
          }, icono: Icons.navigation_outlined),
        ];
      case EstadoViaje.enCurso:
        return [
          BotonPrincipal(
            'Registrar llegada al destino',
            () => almacen.registrarLlegada(v),
            icono: Icons.place_outlined,
          ),
          const TextoGris('Después de la llegada podrás confirmar la entrega.', centrado: true),
        ];
      case EstadoViaje.llegada:
        return [BotonPrincipal('Confirmar entrega', () => abrir(context, ChEntrega(v.codigo)), icono: Icons.check)];
      default:
        return [
          TextoGris(tr('Estado actual: {estado}', {'estado': v.estado.nombre}), centrado: true),
        ];
    }
  }
}

class ChEntrega extends StatefulWidget {
  const ChEntrega(this.codigo, {super.key});
  final String codigo;

  @override
  State<ChEntrega> createState() => _ChEntregaState();
}

class _ChEntregaState extends State<ChEntrega> {
  final _receptor = TextEditingController();
  final _notas = TextEditingController();
  bool _foto = false;

  @override
  void dispose() {
    _receptor.dispose();
    _notas.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (_receptor.text.trim().isEmpty) {
      aviso(context, 'Escribe el nombre de quien recibe');
      return;
    }
    almacen.confirmarEntrega(almacen.viaje(widget.codigo), _receptor.text.trim());
    irA(context, const ChInicio());
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(widget.codigo);
    return Pantalla(
      titulo: 'Confirmar entrega',
      subtitulo: '${v.codigo} · ${v.destino.split(',').first}',
      atras: true,
      contenido: (context) => [
        TablaDatos({'Carga': v.carga, 'Fecha y hora': almacen.ahora, 'Ubicación': '22.4061, -79.9647 · capturada'}),
        Campo('Nombre del receptor', control: _receptor, ayuda: 'Quién recibe la carga'),
        BotonAdjunto('Foto de entrega (opcional)', adjunto: _foto, alTocar: () => setState(() => _foto = !_foto)),
        const TextoGris('Firma del receptor (opcional)', tamano: 13),
        const PanelFirma(),
        Campo('Observaciones', control: _notas, lineas: 2),
        BotonPrincipal('Confirmar entrega', _confirmar, icono: Icons.check),
      ],
    );
  }
}
