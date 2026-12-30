// Pantallas: Más y Perfil/configuración del administrador.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../datos/paises.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/perfil.dart';
import '../acceso.dart';
import '../avisos.dart';
import '../perfil_editar.dart';
import '../confirmar_correo.dart';
import 'clientes.dart';
import 'flota.dart';
import 'operaciones.dart';

class AdMas extends StatelessWidget {
  const AdMas({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final opciones = <(IconData, String, Widget)>[
      (Icons.person_outline, 'Choferes', const AdChoferes()),
      (Icons.business_outlined, 'Clientes', const AdClientes()),
      (Icons.warning_amber_rounded, 'Incidencias', const AdIncidencias()),
      (Icons.receipt_long_outlined, 'Gastos y resumen', const AdGastos()),
      (Icons.settings_outlined, 'Perfil y configuración', const AdPerfil()),
    ];
    return Pantalla(
      titulo: 'Más',
      subtitulo: 'Gestión y ajustes',
      barra: const BarraAdmin(4),
      contenido: (context) => [
        for (final o in opciones)
          Tarjeta(
            alTocar: () => abrir(context, o.$3),
            child: Fila(
              icono: o.$1,
              titulo: o.$2,
              fin: const Icon(Icons.chevron_right, color: C.gris),
            ),
          ),
      ],
    );
  }
}

class AdPerfil extends StatefulWidget {
  const AdPerfil({super.key});

  @override
  State<AdPerfil> createState() => _AdPerfilState();
}

class _AdPerfilState extends State<AdPerfil> {
  /// Etiqueta -> (clave en almacen.ajustes, opciones). Se guardan en el teléfono.
  static const _opciones = {
    'Frecuencia de GPS': ('gps', ['Cada 15 s', 'Cada 20 s', 'Cada 30 s']),
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Perfil',
      subtitulo: 'Propietario',
      atras: true,
      barra: const BarraAdmin(4),
      contenido: (context) {
        final a = almacen.admin;
        return [
          Tarjeta(
            child: Fila(inicial: iniciales(a.nombre), foto: a.foto, titulo: a.nombre, detalle: a.usuario.contacto),
          ),
          const AvisoCorreo(),
          TablaDatos({
            'Nombre': a.nombrePila,
            'Apellidos': a.apellidos.isEmpty ? '—' : a.apellidos,
            pais(a.sede.pais).documento.etiqueta: a.documento.isEmpty ? '—' : a.documento,
          }),
          const Seccion('Empresa'),
          TablaDatos({
            'Nombre': a.empresa.nombre,
            'País': a.empresa.pais,
            '${pais(a.sede.pais).etiquetaProvincia}@division': a.sede.provincia,
            pais(a.sede.pais).etiquetaMunicipio: a.sede.municipio,
            'Dirección': a.sede.direccion.isEmpty ? '—' : a.sede.direccion,
            'Moneda': a.empresa.moneda,
            'Unidades': almacen.ajustes['unidades'] ?? 'km · kg',
            'Zona horaria': nombreZona(a.empresa.zonaHoraria),
          }),
          BotonSecundario(
            'Editar perfil',
            () => abrir(context, EditarPerfil(a, barra: const BarraAdmin(4))),
            icono: Icons.edit_outlined,
          ),
          const Seccion('Configuración de la empresa'),
          const SelectorIdioma(),
          const InterruptorPush(),
          // La ubicación en vivo aún no existe: su ajuste solo se ve en la demostración.
          if (almacen.nube == null)
            for (final e in _opciones.entries)
              Selector(
                e.key,
                valor: almacen.ajustes[e.value.$1]!,
                opciones: e.value.$2,
                alCambiar: (v) => almacen.guardar(() => almacen.ajustes[e.value.$1] = v),
              ),
          BotonSecundario('Cerrar sesión', () => cerrarSesion(context), icono: Icons.logout, color: C.rojo),
        ];
      },
    );
  }
}
