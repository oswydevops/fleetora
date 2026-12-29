// Pantallas: Clientes (lista, registro y ficha).
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/tarjeta_viaje.dart';
import 'viajes.dart';

class AdClientes extends StatefulWidget {
  const AdClientes({super.key});

  @override
  State<AdClientes> createState() => _AdClientesState();
}

class _AdClientesState extends State<AdClientes> {
  String _buscar = '';

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Clientes',
      subtitulo: tr('{n} registrados', {'n': almacen.clientes.length}),
      atras: true,
      barra: const BarraAdmin(4),
      contenido: (context) => [
        TextField(
          onChanged: (t) => setState(() => _buscar = t.toLowerCase()),
          style: estilo(15),
          decoration: decoracionCampo(ayuda: 'Buscar cliente', icono: Icons.search),
        ),
        for (final c in almacen.clientes.where((c) => c.nombre.toLowerCase().contains(_buscar)))
          Tarjeta(
            alTocar: () => abrir(context, AdClienteFicha(c)),
            child: Fila(
              inicial: iniciales(c.nombre),
              titulo: c.nombre,
              detalle: '${c.tipo} · ${c.telefono}',
              fin: const Icon(Icons.chevron_right, color: C.gris),
            ),
          ),
        BotonPrincipal('Registrar cliente', () => abrir(context, const AdClienteForm()), icono: Icons.add),
      ],
    );
  }
}

class AdClienteForm extends StatefulWidget {
  const AdClienteForm({super.key, this.cliente});
  final Cliente? cliente;

  @override
  State<AdClienteForm> createState() => _AdClienteFormState();
}

class _AdClienteFormState extends State<AdClienteForm> {
  late final Cliente? c = widget.cliente;
  late final _nombre = TextEditingController(text: c?.nombre);
  late final _telefono = TextEditingController(text: c?.telefono);
  late final _correo = TextEditingController(text: c?.correo);
  late final _direccion = TextEditingController(text: c?.direccion);
  late bool _empresa = c?.esEmpresa ?? true;

  @override
  void dispose() {
    for (final t in [_nombre, _telefono, _correo, _direccion]) {
      t.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    final nombre = _nombre.text.trim();
    if (nombre.isEmpty) {
      aviso(context, 'Escribe el nombre del cliente');
      return;
    }
    if (almacen.clientes.any((x) => x != c && x.nombre == nombre)) {
      aviso(context, 'Ya existe un cliente con ese nombre');
      return;
    }
    almacen.guardar(() {
      final destino = c ?? Cliente(nombre: '');
      destino
        ..nombre = nombre
        ..telefono = _telefono.text.trim()
        ..correo = _correo.text.trim()
        ..direccion = _direccion.text.trim()
        ..esEmpresa = _empresa;
      if (c == null) almacen.clientes.add(destino);
    });
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: c == null ? 'Registrar cliente' : 'Editar cliente',
      subtitulo: 'Empresa o persona',
      atras: true,
      contenido: (context) => [
        Pastillas(
          const ['Empresa', 'Persona'],
          elegida: _empresa ? 'Empresa' : 'Persona',
          alElegir: (v) => setState(() => _empresa = v == 'Empresa'),
        ),
        // Al editar no se cambia el nombre porque los viajes lo usan como referencia.
        Campo('Nombre', control: _nombre, soloLectura: c != null),
        Campo('Teléfono', control: _telefono, teclado: TextInputType.phone),
        Campo('Correo', control: _correo, teclado: TextInputType.emailAddress),
        Campo('Dirección de contacto', control: _direccion, lineas: 2),
        BotonPrincipal('Guardar cliente', _guardar),
        BotonSecundario('Cancelar', () => volver(context)),
      ],
    );
  }
}

class AdClienteFicha extends StatelessWidget {
  const AdClienteFicha(this.cliente, {super.key});
  final Cliente cliente;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: cliente.nombre,
      subtitulo: cliente.tipo,
      atras: true,
      accion: BotonRedondo(
        Icons.edit_outlined,
        () => abrir(context, AdClienteForm(cliente: cliente)),
        etiqueta: 'Editar',
      ),
      barra: const BarraAdmin(4),
      contenido: (context) => [
        TablaDatos({
          'Teléfono': cliente.telefono.isEmpty ? '—' : cliente.telefono,
          'Correo': cliente.correo.isEmpty ? '—' : cliente.correo,
          'Dirección': cliente.direccion.isEmpty ? '—' : cliente.direccion,
        }),
        const Seccion('Viajes asociados'),
        for (final v in almacen.viajes.where((v) => v.cliente == cliente.nombre && !v.archivado))
          TarjetaViaje(
            v,
            alTocar: () => abrir(context, AdDetalle(v.codigo)),
            pie: v.chofer == null ? 'Sin asignar' : '${v.chofer} · ${v.camion}',
          ),
      ],
    );
  }
}
