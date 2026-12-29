// Pantallas del chofer: Inicio y Mis viajes.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/tarjeta_viaje.dart';
import 'reportes.dart';
import 'viaje.dart';

class ChInicio extends StatelessWidget {
  const ChInicio({super.key});

  /// "TRK-204 · Volvo FH · Martes 8 dic", o la empresa si no tiene camión habitual.
  String _subtitulo() {
    final matricula = almacen.choferActual.camionHabitual;
    final camion = almacen.camiones.where((c) => c.matricula == matricula).firstOrNull;
    final inicio = camion == null
        ? (cuentas.empresaActual?.nombre ?? '')
        : '${camion.matricula} · ${camion.marca} ${camion.modelo}';
    return '$inicio · ${tr('Martes 8 dic')}';
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: tr('Hola, {nombre}', {'nombre': almacen.choferActual.nombre}),
      subtitulo: _subtitulo(),
      accion: BotonRedondo(Icons.notifications_none, () {
        final nuevo = almacen.viajesDelChofer.where((v) => v.estado == EstadoViaje.asignado).firstOrNull;
        nuevo == null ? aviso(context, 'No tienes notificaciones nuevas') : abrir(context, ChAsignacion(nuevo.codigo));
      }, etiqueta: 'Notificaciones'),
      barra: const BarraChofer(0),
      contenido: (context) {
        final mios = almacen.viajesDelChofer.where((v) => !v.archivado).toList();
        final activo = almacen.viajeActivo;
        int cuantos(EstadoViaje e) => mios.where((v) => v.estado == e).length;
        Widget cifra(String titulo, int valor) => Expanded(
          child: Tarjeta(
            relleno: 12,
            child: Bloque(espacio: 2, [TextoGris(titulo), Text('$valor', style: estilo(24, FontWeight.w700))]),
          ),
        );
        return [
          const Tarjeta(
            child: Row(
              spacing: 10,
              children: [
                Etiqueta('En línea', C.verde),
                Expanded(child: TextoGris('GPS compartiendo cada 20 s')),
              ],
            ),
          ),
          Row(
            spacing: 10,
            children: [
              // Por hacer: asignados, aceptados y el que esté en marcha.
              cifra('Viajes hoy', mios.where((v) => v.estado.index <= EstadoViaje.llegada.index).length),
              cifra('En curso', activo == null ? 0 : 1),
              cifra('Completados', cuantos(EstadoViaje.entregado) + cuantos(EstadoViaje.completado)),
            ],
          ),
          for (final v in mios.where((v) => v.estado == EstadoViaje.asignado))
            Tarjeta(
              borde: C.naranja,
              alTocar: () => abrir(context, ChAsignacion(v.codigo)),
              child: Fila(
                icono: Icons.local_shipping_outlined,
                titulo: 'Nuevo viaje asignado',
                detalle: '${v.codigo} · ${v.salida} · ${tr('Por aceptar')}',
                fin: const Icon(Icons.chevron_right, color: C.gris),
              ),
            ),
          if (activo == null)
            const Tarjeta(
              child: TextoGris('No tienes ningún viaje activo. Entra en Viajes para iniciar uno aceptado.', tamano: 13),
            )
          else ...[
            Tarjeta(
              child: Bloque(espacio: 4, [
                const Seccion('Viaje activo'),
                Row(
                  spacing: 8,
                  children: [
                    Text(activo.codigo, style: estilo(14, FontWeight.w700, C.naranja)),
                    Etiqueta(activo.estado.nombre, activo.estado.color),
                  ],
                ),
                Text(activo.cliente, style: estilo(17, FontWeight.w700)),
                Text(activo.ruta, style: estilo(14)),
                TextoGris(
                  tr('Salida {salida} · llegada estimada {llegada}', {
                    'salida': activo.salida,
                    'llegada': activo.llegadaEstimada,
                  }),
                ),
              ]),
            ),
            BotonPrincipal(
              'Ver progreso y acciones',
              () => abrir(context, ChProgreso(activo.codigo)),
              icono: Icons.route_outlined,
            ),
            Par(
              BotonSecundario(
                'Incidencia',
                () => abrir(context, ChIncidencia(activo.codigo)),
                icono: Icons.warning_amber_rounded,
              ),
              BotonSecundario(
                'Gasto',
                () => abrir(context, ChGasto(activo.codigo)),
                icono: Icons.receipt_long_outlined,
              ),
            ),
          ],
        ];
      },
    );
  }
}

class ChViajes extends StatefulWidget {
  const ChViajes({super.key});

  @override
  State<ChViajes> createState() => _ChViajesState();
}

class _ChViajesState extends State<ChViajes> {
  String _filtro = 'Activos';

  static const _filtros = {
    'Activos': [EstadoViaje.asignado, EstadoViaje.aceptado, EstadoViaje.enCurso, EstadoViaje.llegada],
    'Por aceptar': [EstadoViaje.asignado],
    'Aceptados': [EstadoViaje.aceptado],
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Mis viajes',
      subtitulo: 'Solo los asignados a ti',
      barra: const BarraChofer(1),
      contenido: (context) => [
        Pastillas(_filtros.keys.toList(), elegida: _filtro, alElegir: (f) => setState(() => _filtro = f)),
        for (final v in almacen.viajesDelChofer.where((v) => _filtros[_filtro]!.contains(v.estado)))
          TarjetaViaje(
            v,
            alTocar: () =>
                abrir(context, v.estado == EstadoViaje.asignado ? ChAsignacion(v.codigo) : ChDetalle(v.codigo)),
            pie: v.estado == EstadoViaje.asignado ? '${v.salida} · ${tr('por aceptar')}' : v.salida,
          ),
      ],
    );
  }
}
