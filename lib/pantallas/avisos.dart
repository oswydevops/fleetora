// Lista de avisos: todo lo que llega como push, por si no llegó. La usan los dos roles.
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import '../widgets/barras.dart';
import '../widgets/comunes.dart';
import 'admin/operaciones.dart';
import 'admin/viajes.dart';
import 'chofer/viaje.dart';

/// Botón de la cabecera con el número de avisos sin leer.
class Campana extends StatelessWidget {
  const Campana({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final n = almacen.avisosSinLeer;
        return Badge(
          isLabelVisible: n > 0,
          label: Text(n > 9 ? '9+' : '$n', style: estilo(11, FontWeight.w700, C.sobreNaranja)),
          backgroundColor: C.naranja,
          child: BotonRedondo(
            Icons.notifications_none,
            () => abrir(context, const PantallaAvisos()),
            etiqueta: 'Notificaciones',
          ),
        );
      },
    );
  }
}

/// Encender o apagar los push de esta cuenta. La lista de avisos no cambia.
class InterruptorPush extends StatelessWidget {
  const InterruptorPush({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) => Interruptor(
      'Notificaciones push',
      valor: almacen.ajustes['notificaciones'] == 'si',
      alCambiar: (v) async {
        almacen.cambiarNotificaciones(v);
        final permitido = !v || (await almacen.nube?.push?.pedirPermiso() ?? true);
        if (!permitido && context.mounted) {
          aviso(context, 'Permite las notificaciones de Fleetora en los ajustes del teléfono');
        }
      },
    ),
  );
}

/// Lo que se abre al tocar un aviso. Null si ya no hay nada que ver.
Widget? destinoDe(Aviso a) {
  final chofer = cuentas.usuarioActual?.rol == Rol.chofer;
  if (!chofer) {
    final i = almacen.incidencias.where((i) => i.id == a.datos['incidencia']).firstOrNull;
    if (i != null) return AdIncidenciaDetalle(i);
  }
  final v = almacen.viajes.where((v) => v.id == a.viajeId).firstOrNull;
  if (v == null) return null;
  if (!chofer) return AdDetalle(v.id);
  return v.estado == EstadoViaje.asignado ? ChAsignacion(v.id) : ChDetalle(v.id);
}

class PantallaAvisos extends StatefulWidget {
  const PantallaAvisos({super.key});

  @override
  State<PantallaAvisos> createState() => _PantallaAvisosState();
}

class _PantallaAvisosState extends State<PantallaAvisos> {
  /// Los que estaban sin leer al verlos aquí: siguen resaltados hasta salir.
  final _nuevos = <String>{};

  static const _aspecto = <String, (IconData, Color)>{
    'viajeAsignado': (Icons.local_shipping_outlined, C.naranja),
    'viajeCambiado': (Icons.edit_outlined, C.ambar),
    'viajeRetirado': (Icons.remove_circle_outline, C.gris),
    'viajeCancelado': (Icons.cancel_outlined, C.rojo),
    'viajeAceptado': (Icons.check_circle_outline, C.verde),
    'viajeRechazado': (Icons.cancel_outlined, C.rojo),
    'viajeIniciado': (Icons.route_outlined, C.azul),
    'viajeLlegada': (Icons.place_outlined, C.cian),
    'viajeEntregado': (Icons.inventory_2_outlined, C.verde),
    'incidencia': (Icons.warning_amber_rounded, C.rojo),
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Notificaciones',
      subtitulo: 'Tus avisos más recientes',
      atras: true,
      barra: cuentas.usuarioActual?.rol == Rol.chofer ? const BarraChofer(0) : const BarraAdmin(0),
      contenido: (context) {
        final avisos = almacen.avisos;
        final sinLeer = [
          for (final a in avisos)
            if (!a.leido) a.id,
        ];
        if (sinLeer.isNotEmpty) {
          _nuevos.addAll(sinLeer);
          WidgetsBinding.instance.addPostFrameCallback((_) => almacen.leerAvisos());
        }
        return [
          if (avisos.isEmpty) const TextoGris('No tienes avisos.', centrado: true),
          for (final a in avisos) _tarjeta(context, a),
        ];
      },
    );
  }

  Widget _tarjeta(BuildContext context, Aviso a) {
    final destino = destinoDe(a);
    final (icono, color) = _aspecto[a.tipo] ?? (Icons.notifications_none, C.naranja);
    return Tarjeta(
      borde: _nuevos.contains(a.id) ? C.naranja : C.borde,
      alTocar: destino == null ? null : () => abrir(context, destino),
      child: Fila(
        icono: icono,
        color: color,
        titulo: a.titulo,
        detalle: '${a.detalle}\n${fechaViaje(a.fecha)}',
        fin: destino == null ? null : const Icon(Icons.chevron_right, color: C.gris),
      ),
    );
  }
}
