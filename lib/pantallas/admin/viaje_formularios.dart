// Pantallas: Crear viaje, Asignar viaje, Cancelar viaje y Revisar y cerrar.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../datos/paises.dart';
import '../../tema.dart';
import '../../widgets/comunes.dart';
import 'clientes.dart';
import 'viajes.dart';

class AdCrearViaje extends StatefulWidget {
  const AdCrearViaje({super.key});

  @override
  State<AdCrearViaje> createState() => _AdCrearViajeState();
}

class _AdCrearViajeState extends State<AdCrearViaje> {
  final _origen = TextEditingController();
  final _destino = TextEditingController();
  final _mercancia = TextEditingController();
  final _peso = TextEditingController();
  final _precio = TextEditingController();
  final _notas = TextEditingController();

  /// null mientras la empresa no tenga clientes (una empresa recién creada).
  String? _cliente = almacen.clientes.firstOrNull?.nombre;
  String _tipo = 'Carga general';

  /// Toneladas, o libras si la empresa trabaja en millas y libras.
  String _unidad = almacen.ajustes['unidades'] == 'mi · lb' ? 'lb' : 't';

  /// La moneda de la empresa (CUP, USD, MXN, CAD…), que se puede cambiar.
  String _moneda = cuentas.empresaActual?.moneda ?? 'USD';

  /// Salida por defecto: mañana a las 08:00; llegada, 4 horas después.
  late DateTime _salida = () {
    final m = DateTime.now().add(const Duration(days: 1));
    return DateTime(m.year, m.month, m.day, 8);
  }();
  late DateTime _llegada = _salida.add(const Duration(hours: 4));

  @override
  void dispose() {
    for (final c in [_origen, _destino, _mercancia, _peso, _precio, _notas]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _numero(TextEditingController c) => double.tryParse(c.text.replaceAll(' ', '').replaceAll(',', '.'));

  /// Abre el formulario de cliente y, si se registra uno, lo deja elegido.
  Future<void> _nuevoCliente() async {
    final antes = almacen.clientes.length;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdClienteForm()));
    if (!mounted || almacen.clientes.length <= antes) return;
    setState(() => _cliente = almacen.clientes.last.nombre);
  }

  /// Elige día y hora con los selectores del sistema.
  Future<DateTime?> _elegirFechaHora(DateTime actual) async {
    final hoy = DateTime.now();
    final dia = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(hoy.year, hoy.month, hoy.day),
      lastDate: hoy.add(const Duration(days: 365)),
    );
    if (dia == null || !mounted) return null;
    final hora = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(actual));
    if (hora == null) return null;
    return DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
  }

  Future<void> _cambiarSalida() async {
    final nueva = await _elegirFechaHora(_salida);
    if (nueva == null) return;
    setState(() {
      // La llegada se mueve con la salida para conservar la duración del viaje.
      _llegada = nueva.add(_llegada.difference(_salida));
      _salida = nueva;
    });
  }

  Future<void> _cambiarLlegada() async {
    final nueva = await _elegirFechaHora(_llegada);
    if (nueva != null) setState(() => _llegada = nueva);
  }

  void _guardar({required bool asignar}) {
    final peso = _numero(_peso), precio = _numero(_precio);
    final cliente = _cliente;
    if (cliente == null) return aviso(context, 'Registra primero un cliente');
    if (_origen.text.trim().isEmpty ||
        _destino.text.trim().isEmpty ||
        _mercancia.text.trim().isEmpty ||
        peso == null ||
        precio == null) {
      return aviso(context, 'Completa origen, destino, mercancía, peso y precio');
    }
    if (peso <= 0) return aviso(context, 'El peso debe ser mayor que 0');
    if (precio < 0) return aviso(context, 'El precio no puede ser negativo');
    if (!_llegada.isAfter(_salida)) return aviso(context, 'La llegada estimada debe ser después de la salida');

    final codigo = almacen.siguienteCodigo;
    almacen.crearViaje(
      Viaje(
        codigo: codigo,
        cliente: cliente,
        tipo: _tipo,
        origen: _origen.text.trim(),
        destino: _destino.text.trim(),
        salida: fechaViaje(_salida),
        llegadaEstimada: fechaViaje(_llegada),
        mercancia: _mercancia.text.trim(),
        peso: peso,
        unidad: _unidad,
        precio: precio,
        moneda: _moneda,
        observaciones: _notas.text.trim(),
      ),
    );
    aviso(context, tr('Viaje {codigo} creado', {'codigo': codigo}));
    if (asignar) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AdAsignar(codigo)));
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AdDetalle(codigo)));
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final clientes = [for (final c in almacen.clientes) c.nombre];
    final monedas = {...kMonedas, _moneda}.toList();
    return Pantalla(
      titulo: 'Crear viaje',
      subtitulo: 'Se puede editar hasta que inicie',
      atras: true,
      contenido: (context) => [
        _Dato('Código del viaje', tr('{codigo} (automático)', {'codigo': almacen.siguienteCodigo})),
        if (_cliente == null)
          Tarjeta(
            borde: C.ambar,
            child: Fila(
              icono: Icons.person_add_alt,
              color: C.ambar,
              titulo: 'Aún no tienes clientes',
              detalle: 'Registra el cliente que contrata el viaje para poder crearlo.',
            ),
          )
        else
          Selector(
            'Cliente',
            key: ValueKey('cliente-$_cliente-${clientes.length}'),
            valor: _cliente!,
            opciones: clientes,
            alCambiar: (v) => setState(() => _cliente = v),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _nuevoCliente,
            child: Text(tr('+ Registrar cliente nuevo'), style: estilo(14, FontWeight.w600, C.naranja)),
          ),
        ),
        Selector(
          'Tipo de viaje',
          valor: _tipo,
          opciones: const ['Carga general', 'Refrigerado', 'Granel', 'Otro'],
          alCambiar: (v) => setState(() => _tipo = v),
        ),
        Campo('Origen', control: _origen, ayuda: 'Ciudad, almacén o punto de carga'),
        Campo('Destino', control: _destino, ayuda: 'Ciudad, almacén o punto de entrega'),
        Par(_CampoFecha('Salida', _salida, _cambiarSalida), _CampoFecha('Llegada estimada', _llegada, _cambiarLlegada)),
        Campo('Mercancía', control: _mercancia, ayuda: 'Sacos de arroz'),
        Par(
          Campo(
            'Peso de carga',
            control: _peso,
            ayuda: '12',
            teclado: const TextInputType.numberWithOptions(decimal: true),
          ),
          Selector(
            'Unidad',
            valor: _unidad,
            opciones: const ['t', 'kg', 'lb'],
            alCambiar: (v) => setState(() => _unidad = v),
          ),
        ),
        Par(
          Campo(
            'Precio del servicio',
            control: _precio,
            ayuda: '1 800',
            teclado: const TextInputType.numberWithOptions(decimal: true),
          ),
          Selector('Moneda', valor: _moneda, opciones: monedas, alCambiar: (v) => setState(() => _moneda = v)),
        ),
        Campo('Observaciones', control: _notas, ayuda: 'Instrucciones para el chofer', lineas: 3),
        BotonPrincipal('Guardar y asignar', () => _guardar(asignar: true)),
        BotonSecundario('Guardar sin asignar', () => _guardar(asignar: false)),
      ],
    );
  }
}

/// "09/12 06:00": el mismo formato que el resto de viajes de la app.
String fechaViaje(DateTime d) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(d.day)}/${dos(d.month)} ${dos(d.hour)}:${dos(d.minute)}';
}

/// Dato fijo con el mismo aspecto que un campo apagado.
class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta, valor;

  @override
  Widget build(BuildContext context) => Bloque(espacio: 6, [
    Text(tr(etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
    Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: C.campo.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.borde.withValues(alpha: .5)),
      ),
      child: Text(valor, style: estilo(15, FontWeight.w600, C.gris)),
    ),
  ]);
}

/// Campo que muestra día y hora y abre el calendario al tocarlo.
class _CampoFecha extends StatelessWidget {
  const _CampoFecha(this.etiqueta, this.valor, this.alTocar);
  final String etiqueta;
  final DateTime valor;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    String dos(int n) => n.toString().padLeft(2, '0');
    return Bloque(espacio: 6, [
      Text(tr(etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
      Semantics(
        button: true,
        label: tr(etiqueta),
        child: InkWell(
          onTap: alTocar,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: C.campo,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.borde),
            ),
            child: Row(
              spacing: 8,
              children: [
                const Icon(Icons.event, size: 18, color: C.naranja),
                Expanded(
                  child: Text(
                    '${dos(valor.day)}/${dos(valor.month)}/${valor.year}\n${dos(valor.hour)}:${dos(valor.minute)}',
                    style: estilo(14, FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.elegida,
    required this.titulo,
    required this.detalle,
    required this.etiqueta,
    this.alTocar,
  });
  final bool elegida;
  final String titulo;
  final String detalle;
  final Widget etiqueta;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Opacity(
      opacity: alTocar == null ? 0.55 : 1,
      child: Tarjeta(
        borde: elegida ? C.naranja : C.borde,
        alTocar: alTocar,
        relleno: 12,
        child: Fila(
          icono: elegida ? Icons.radio_button_checked : Icons.radio_button_off,
          color: elegida ? C.naranja : C.gris,
          titulo: titulo,
          detalle: detalle,
          fin: etiqueta,
        ),
      ),
    );
  }
}

class AdAsignar extends StatefulWidget {
  const AdAsignar(this.codigo, {super.key});
  final String codigo;

  @override
  State<AdAsignar> createState() => _AdAsignarState();
}

class _AdAsignarState extends State<AdAsignar> {
  String? _chofer;
  String? _camion;

  void _confirmar() {
    if (_chofer == null || _camion == null) {
      aviso(context, 'Elige un chofer y un camión disponibles');
      return;
    }
    almacen.asignar(almacen.viaje(widget.codigo), _chofer!, _camion!);
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AdDetalle(widget.codigo)));
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(widget.codigo);
    return Pantalla(
      titulo: 'Asignar viaje',
      subtitulo: '${v.codigo} · ${v.cliente}',
      atras: true,
      contenido: (context) => [
        TablaDatos({'Ruta': v.ruta, 'Salida': v.salida, 'Llegada estimada': v.llegadaEstimada, 'Carga': v.carga}),
        const Seccion('Chofer'),
        if (almacen.choferes.isEmpty)
          const TextoGris('Aún no tienes choferes. Créalos en Flota → Choferes; el viaje queda pendiente de asignar.'),
        for (final c in almacen.choferes) _chof(c),
        const Seccion('Camión'),
        if (almacen.camiones.isEmpty)
          const TextoGris(
            'Aún no tienes camiones. Regístralos en Flota → Camiones; el viaje queda pendiente de asignar.',
          ),
        for (final c in almacen.camiones) _cam(c),
        const TextoGris('El sistema valida horario, estado del camión y chofer activo antes de guardar.'),
        BotonPrincipal('Confirmar asignación', _confirmar),
      ],
    );
  }

  Widget _chof(Chofer c) {
    final ocupado = almacen.choferOcupado(c.completo);
    final libre = c.activo && !ocupado;
    return _Opcion(
      elegida: _chofer == c.completo,
      titulo: c.completo,
      detalle: switch (c.estado) {
        EstadoCuenta.pendiente => 'Aún no ha activado su cuenta',
        EstadoCuenta.inactiva => 'Cuenta desactivada',
        EstadoCuenta.activa => ocupado ? 'Tiene un viaje activo' : 'Libre en ese horario',
      },
      etiqueta: switch (c.estado) {
        EstadoCuenta.pendiente => const Etiqueta('Pendiente de activar', C.ambar),
        EstadoCuenta.inactiva => const Etiqueta('Inactivo', C.plata),
        EstadoCuenta.activa => ocupado ? const Etiqueta('En viaje', C.durazno) : const Etiqueta('Disponible', C.verde),
      },
      alTocar: libre ? () => setState(() => _chofer = c.completo) : null,
    );
  }

  Widget _cam(Camion c) {
    final libre = c.estado == EstadoCamion.disponible;
    return _Opcion(
      elegida: _camion == c.matricula,
      titulo: c.matricula,
      detalle:
          '${c.marca} ${c.modelo} · ${numero(c.capacidad)} ${c.unidad} · ${tr(libre ? 'Disponible para asignar' : 'No se puede asignar')}',
      etiqueta: Etiqueta(c.estado.nombre, c.estado.color),
      alTocar: libre ? () => setState(() => _camion = c.matricula) : null,
    );
  }
}

class AdCancelar extends StatefulWidget {
  const AdCancelar(this.codigo, {super.key});
  final String codigo;

  @override
  State<AdCancelar> createState() => _AdCancelarState();
}

class _AdCancelarState extends State<AdCancelar> {
  final _detalle = TextEditingController();
  String _motivo = 'Cliente canceló el servicio';

  @override
  void dispose() {
    _detalle.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (_detalle.text.trim().isEmpty) {
      aviso(context, 'El detalle del motivo es obligatorio');
      return;
    }
    almacen.cancelar(almacen.viaje(widget.codigo), '$_motivo: ${_detalle.text.trim()}');
    irA(context, const AdViajes());
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Cancelar viaje',
      subtitulo: '${widget.codigo} · ${almacen.viaje(widget.codigo).cliente}',
      atras: true,
      contenido: (context) => [
        const Tarjeta(
          borde: C.rojo,
          child: Fila(
            icono: Icons.warning_amber_rounded,
            color: C.rojo,
            titulo: 'El viaje pasará a Cancelado',
            detalle: 'Se liberarán el chofer y el camión asignados.',
          ),
        ),
        Selector(
          'Motivo',
          valor: _motivo,
          opciones: const ['Cliente canceló el servicio', 'Sin recursos disponibles', 'Datos incorrectos', 'Otro'],
          alCambiar: (v) => setState(() => _motivo = v),
        ),
        Campo('Detalle del motivo', control: _detalle, ayuda: 'Obligatorio: queda en el historial', lineas: 3),
        const TextoGris('Se registrarán usuario, fecha y motivo en el historial del viaje.'),
        BotonSecundario('Confirmar cancelación', _confirmar, color: C.rojo),
        BotonSecundario('Volver', () => volver(context)),
      ],
    );
  }
}

class AdRevisar extends StatelessWidget {
  const AdRevisar(this.codigo, {super.key});
  final String codigo;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(codigo);
    final gastos = almacen.totalGastos(codigo);
    final entrega = v.historial.where((e) => e.estado == EstadoViaje.entregado).lastOrNull;
    return Pantalla(
      titulo: 'Revisar y cerrar',
      subtitulo: '$codigo · ${v.cliente}',
      atras: true,
      accion: const Etiqueta('Entrega confirmada', C.morado),
      contenido: (context) => [
        const Tarjeta(
          child: Fila(
            icono: Icons.photo_camera_outlined,
            titulo: 'Foto de la entrega',
            detalle: 'Evidencia (simulada)',
          ),
        ),
        Tarjeta(
          child: Fila(icono: Icons.draw_outlined, titulo: 'Firma del receptor', detalle: v.cliente),
        ),
        TablaDatos({
          'Entregado': entrega?.cuando ?? '—',
          'Ubicación': '${v.destino.split(',').first} · 23.1360, -81.2860',
          'Chofer': v.chofer ?? '—',
        }),
        const Seccion('Resumen económico'),
        TablaDatos({
          'Precio del servicio': '${numero(v.precio)} ${v.moneda}',
          tr('Gastos registrados ({n})', {'n': almacen.gastosDe(codigo).length}): '${numero(gastos)} ${v.moneda}',
          'Rentabilidad estimada': '${numero(v.precio - gastos)} ${v.moneda}',
        }),
        const TextoGris('Estimación simple: no incluye salarios, depreciación ni costos indirectos.'),
        BotonPrincipal('Cerrar viaje (Completado)', () {
          almacen.cerrar(v);
          irA(context, const AdViajes());
        }, icono: Icons.check),
        BotonSecundario('Volver a la lista', () => volver(context)),
      ],
    );
  }
}
