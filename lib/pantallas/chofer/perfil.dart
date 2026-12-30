// Pantallas del chofer: Historial, Perfil y modo Sin conexión.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../datos/paises.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/perfil.dart';
import '../../widgets/tarjeta_viaje.dart';
import '../acceso.dart';
import '../avisos.dart';
import '../perfil_editar.dart';
import '../confirmar_correo.dart';
import 'viaje.dart';

class ChHistorial extends StatefulWidget {
  const ChHistorial({super.key});

  @override
  State<ChHistorial> createState() => _ChHistorialState();
}

class _ChHistorialState extends State<ChHistorial> {
  String _filtro = 'Todos';

  static const _filtros = {
    'Todos': [EstadoViaje.completado, EstadoViaje.cancelado],
    'Completados': [EstadoViaje.completado],
    'Cancelados': [EstadoViaje.cancelado],
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Historial',
      subtitulo: 'Tus viajes anteriores',
      barra: const BarraChofer(3),
      contenido: (context) => [
        Pastillas(_filtros.keys.toList(), elegida: _filtro, alElegir: (f) => setState(() => _filtro = f)),
        for (final v in almacen.viajesDelChofer.where((v) => _filtros[_filtro]!.contains(v.estado)))
          TarjetaViaje(
            v,
            alTocar: () => abrir(context, ChDetalle(v.id)),
            pie: v.estado == EstadoViaje.cancelado ? '${v.salida} · ${v.observaciones}' : v.salida,
          ),
      ],
    );
  }
}

class ChPerfil extends StatefulWidget {
  const ChPerfil({super.key});

  @override
  State<ChPerfil> createState() => _ChPerfilState();
}

class _ChPerfilState extends State<ChPerfil> {
  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Perfil',
      subtitulo: '${tr('Chofer')} · ${cuentas.empresaActual?.nombre ?? ''}',
      barra: const BarraChofer(4),
      contenido: (context) {
        final c = almacen.choferActual;
        return [
          Tarjeta(
            child: Fila(
              inicial: iniciales(c.completo),
              foto: c.foto,
              titulo: c.completo,
              detalle: c.usuario?.contacto ?? '',
            ),
          ),
          const AvisoCorreo(),
          BotonSecundario(
            'Editar perfil',
            () => abrir(context, EditarPerfil(c, barra: const BarraChofer(4))),
            icono: Icons.edit_outlined,
          ),
          TablaDatos({
            pais(c.sede.pais).documento.etiqueta: c.documento.isEmpty ? '—' : c.documento,
            'Domicilio': c.domicilioResumen.isEmpty ? '—' : c.domicilioResumen,
            'Licencia': tr('{licencia} · categoría {cat}', {
              'licencia': c.licencia.isEmpty ? '—' : c.licencia,
              'cat': c.categoria,
            }),
            'Vencimiento': c.vencimiento.isEmpty ? '—' : c.vencimiento,
            'Camión habitual': c.camionHabitual ?? '—',
          }),
          // La empresa: solo para leer (la cambia el Propietario).
          const Seccion('Tu empresa'),
          TablaDatos({'Empresa': cuentas.empresaActual?.nombre ?? '—', 'Dirección': c.sede.resumenSinPais}),
          Tarjeta(
            child: Bloque([
              const SelectorIdioma(),
              const InterruptorPush(),
              if (almacen.nube == null)
                Row(
                  children: [
                    Expanded(child: Text(tr('Permiso de ubicación'), style: estilo(14, FontWeight.w600))),
                    const Etiqueta('Siempre', C.verde),
                  ],
                ),
            ]),
          ),
          BotonSecundario('Sincronización', () => abrir(context, const ChSinConexion()), icono: Icons.sync),
          BotonSecundario('Cerrar sesión', () => cerrarSesion(context), icono: Icons.logout, color: C.rojo),
        ];
      },
    );
  }
}

/// Qué falta por enviar al servidor y desde cuándo.
class ChSinConexion extends StatelessWidget {
  const ChSinConexion({super.key, this.barra = const BarraChofer(4)});
  final Widget barra;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Sincronización',
      subtitulo: 'Tus cambios se guardan en el teléfono',
      atras: true,
      barra: barra,
      contenido: (context) {
        final nube = almacen.nube;
        final cola = nube?.cola ?? const [];
        final enLinea = nube?.enLinea ?? true;
        return [
          Tarjeta(
            borde: enLinea ? C.verde : C.rojo,
            child: Fila(
              icono: enLinea ? Icons.wifi : Icons.wifi_off,
              color: enLinea ? C.verde : C.rojo,
              titulo: enLinea ? 'En línea' : 'Sin conexión',
              detalle: enLinea
                  ? 'Los cambios se envían al momento.'
                  : 'Puedes seguir trabajando: los cambios se enviarán solos al recuperar la conexión.',
            ),
          ),
          Seccion(tr('Pendiente de enviar ({n})', {'n': cola.length})),
          if (cola.isEmpty) const TextoGris('No hay nada pendiente.'),
          if (cola.isNotEmpty)
            Tarjeta(
              child: Bloque(espacio: 12, [
                for (final op in cola)
                  Fila(
                    icono: op['op'] == 'subir' ? Icons.photo_camera_outlined : Icons.schedule,
                    titulo: '${op['texto']}',
                    detalle: fechaViaje(DateTime.parse('${op['hora']}')),
                  ),
              ]),
            ),
          const TextoGris('Cada dato conserva la hora de captura, no la de envío.', centrado: true),
          if (nube != null)
            BotonPrincipal('Sincronizar ahora', () async {
              await intentar(context, nube.sincronizar);
              if (context.mounted && !nube.enLinea) aviso(context, kErrorConexion);
            }, icono: Icons.sync),
        ];
      },
    );
  }
}
