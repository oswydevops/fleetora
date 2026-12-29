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
import '../perfil_editar.dart';
import 'inicio.dart';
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
            alTocar: () => abrir(context, ChDetalle(v.codigo)),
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
            'Vencimiento': c.vencimiento,
            'Camión habitual': c.camionHabitual ?? '—',
          }),
          // La empresa: solo para leer (la cambia el Propietario).
          const Seccion('Tu empresa'),
          TablaDatos({'Empresa': cuentas.empresaActual?.nombre ?? '—', 'Dirección': c.sede.resumenSinPais}),
          Tarjeta(
            child: Bloque([
              const SelectorIdioma(),
              Interruptor(
                'Notificaciones push',
                valor: almacen.ajustes['notificaciones'] == 'si',
                alCambiar: (v) => almacen.guardar(() => almacen.ajustes['notificaciones'] = v ? 'si' : 'no'),
              ),
              Row(
                children: [
                  Expanded(child: Text(tr('Permiso de ubicación'), style: estilo(14, FontWeight.w600))),
                  const Etiqueta('Siempre', C.verde),
                ],
              ),
            ]),
          ),
          BotonSecundario('Ver modo sin conexión', () => abrir(context, const ChSinConexion()), icono: Icons.wifi_off),
          BotonSecundario('Cerrar sesión', () => cerrarSesion(context), icono: Icons.logout, color: C.rojo),
        ];
      },
    );
  }
}

class ChSinConexion extends StatelessWidget {
  const ChSinConexion({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Sin conexión',
      subtitulo: 'Trabajando sin Internet',
      accion: const Etiqueta('Sin conexión', C.rojo),
      barra: const BarraChofer(4),
      contenido: (context) => [
        const Tarjeta(
          borde: C.rojo,
          child: Fila(
            icono: Icons.wifi_off,
            color: C.rojo,
            titulo: 'Se perdió la conexión a las 10:31.',
            detalle: 'Tus datos se guardan en el teléfono y se enviarán al reconectar.',
          ),
        ),
        const Seccion('Pendiente de sincronizar (4)'),
        const Tarjeta(
          child: Bloque(espacio: 12, [
            Fila(icono: Icons.gps_fixed, titulo: '42 puntos GPS', detalle: 'Capturados 10:31 – 10:52'),
            Fila(icono: Icons.place_outlined, titulo: 'Llegada al destino', detalle: 'Registrada 10:50'),
            Fila(icono: Icons.receipt_long_outlined, titulo: '1 gasto', detalle: 'Peaje Sur · 45 USD · 10:05'),
            Fila(icono: Icons.warning_amber_rounded, titulo: '1 incidencia', detalle: 'Avería · Con foto · 10:15'),
          ]),
        ),
        const TextoGris('Cada dato conserva la hora de captura, no la de envío.', centrado: true),
        BotonPrincipal('Reintentar sincronización', () {
          aviso(context, 'Sincronización simulada: todo enviado');
          irA(context, const ChInicio());
        }, icono: Icons.sync),
      ],
    );
  }
}
