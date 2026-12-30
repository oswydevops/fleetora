// Pantalla 3: Panel operativo (dashboard).
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../chofer/perfil.dart';
import '../avisos.dart';
import '../confirmar_correo.dart';
import 'flota.dart';
import 'mapa.dart';
import 'operaciones.dart';
import 'viaje_formularios.dart';
import 'viajes.dart';

class AdDashboard extends StatelessWidget {
  const AdDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Panel operativo',
      subtitulo: '${fechaHoy(context)} · ${cuentas.empresaActual?.nombre ?? ''}',
      accion: const Campana(),
      barra: const BarraAdmin(0),
      contenido: (context) => [
        if (almacen.nube case final n? when !n.enLinea || n.cola.isNotEmpty)
          EstadoConexion(alTocar: () => abrir(context, const ChSinConexion(barra: BarraAdmin(0)))),
        const AvisoCorreo(),
        _camiones(),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(
                child: _cifra(
                  'Choferes activos',
                  '${almacen.choferesActivos}',
                  tr('de {n} registrados', {'n': almacen.totalChoferes}),
                ),
              ),
              Expanded(
                child: _cifra(
                  'Incidencias activas',
                  '${almacen.incidenciasActivas}',
                  tr('{abiertas} abierta · {revisadas} revisada', {
                    'abiertas': almacen.incidencias.where((i) => i.estado == EstadoIncidencia.abierta).length,
                    'revisadas': almacen.incidencias.where((i) => i.estado == EstadoIncidencia.revisada).length,
                  }),
                  alTocar: () => abrir(context, const AdIncidencias()),
                ),
              ),
            ],
          ),
        ),
        _viajes(),
        const Seccion('Accesos rápidos'),
        _accesos(context),
      ],
    );
  }

  Widget _camiones() {
    return Tarjeta(
      child: Bloque(espacio: 10, [
        Row(
          children: [
            Expanded(child: Text(tr('Camiones'), style: estilo(15, FontWeight.w700))),
            TextoGris(tr('{n} registrados', {'n': almacen.totalCamiones}), tamano: 13),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                for (final e in EstadoCamion.values)
                  if (almacen.camionesEn(e) > 0)
                    Expanded(
                      flex: almacen.camionesEn(e),
                      child: ColoredBox(color: e.color),
                    ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (final e in EstadoCamion.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  CircleAvatar(radius: 5, backgroundColor: e.color),
                  Text('${e.nombre} ${almacen.camionesEn(e)}', style: estilo(13)),
                ],
              ),
          ],
        ),
      ]),
    );
  }

  Widget _cifra(String titulo, String valor, String detalle, {VoidCallback? alTocar}) {
    return Tarjeta(
      alTocar: alTocar,
      relleno: 14,
      child: Bloque(espacio: 2, [
        TextoGris(titulo),
        Text(valor, style: estilo(24, FontWeight.w700)),
        TextoGris(detalle),
      ]),
    );
  }

  Widget _viajes() {
    const resumen = {
      EstadoViaje.pendiente: 'Pendientes de asignación',
      EstadoViaje.asignado: 'Asignados',
      EstadoViaje.enCurso: 'En curso',
      EstadoViaje.completado: 'Completados',
    };
    Widget celda(MapEntry<EstadoViaje, String> r) => Row(
      spacing: 8,
      children: [
        Text('${almacen.viajesEn(r.key)}', style: estilo(26, FontWeight.w700, C.naranja)),
        Expanded(child: TextoGris(r.value, tamano: 13)),
      ],
    );
    final celdas = resumen.entries.map(celda).toList();
    return Tarjeta(
      child: Bloque(espacio: 12, [
        Text(tr('Viajes'), style: estilo(15, FontWeight.w700)),
        Par(celdas[0], celdas[1]),
        Par(celdas[2], celdas[3]),
      ]),
    );
  }

  Widget _accesos(BuildContext context) {
    final accesos = <(IconData, String, Widget)>[
      (Icons.add, 'Crear viaje', const AdCrearViaje()),
      (Icons.group_outlined, 'Asignar viaje', const AdViajes(filtroInicial: 'Pendientes')),
      (Icons.place_outlined, 'Abrir mapa', const AdMapa()),
      (Icons.local_shipping_outlined, 'Camiones', const AdCamiones()),
      (Icons.person_outline, 'Choferes', const AdChoferes()),
    ];
    Widget celda((IconData, String, Widget) a) => Expanded(
      child: Tarjeta(
        relleno: 12,
        alTocar: () => abrir(context, a.$3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(a.$1, color: C.naranja),
            Text(tr(a.$2), maxLines: 1, overflow: TextOverflow.ellipsis, style: estilo(13, FontWeight.w600)),
          ],
        ),
      ),
    );
    return Bloque(espacio: 10, [
      Row(spacing: 10, children: accesos.take(3).map(celda).toList()),
      Row(spacing: 10, children: [...accesos.skip(3).map(celda), const Spacer()]),
    ]);
  }
}
