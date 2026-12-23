import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';

class ClientePerfilScreen extends StatefulWidget {
  final Map cliente;
  const ClientePerfilScreen({super.key, required this.cliente});

  @override
  State<ClientePerfilScreen> createState() => _ClientePerfilScreenState();
}

class _ClientePerfilScreenState extends State<ClientePerfilScreen> {
  final _currencyFormat = NumberFormat.currency(symbol: 'C\$ ', decimalDigits: 2);
  final _cartera = CarteraService();
  final _picker = ImagePicker();
  late List _historialPagos;

  Map get _clienteActual {
    final id = widget.cliente['id'];
    if (id != null && _cartera.clientes.isNotEmpty) {
      return _cartera.clientes.firstWhere(
        (c) => c['id'] == id,
        orElse: () => widget.cliente,
      );
    }
    return widget.cliente;
  }

  @override
  void initState() {
    super.initState();
    _cartera.addListener(_onUpdate);
    _construirHistorialInicial();
  }

  @override
  void dispose() {
    _cartera.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  String _formatearFechaBonita(dynamic raw) {
    if (raw == null || raw.toString().trim().isEmpty) return 'N/D';
    final dt = DateTime.tryParse(raw.toString());
    if (dt == null) return raw.toString();
    return DateFormat('dd/MM/yyyy').format(dt);
  }

  int _intervaloDiasFrecuencia(String frecuencia) {
    final f = frecuencia.toLowerCase();
    if (f.contains('diario')) return 1;
    if (f.contains('semanal')) return 7;
    if (f.contains('quincenal')) return 15;
    if (f.contains('mensual')) return 30;
    return 7;
  }

  DateTime _normalizarFecha(DateTime fecha) {
    return DateTime(fecha.year, fecha.month, fecha.day);
  }

  double _obtenerTotalAbonadoReal(Map c) {
    final double montoActivo = ((c['montoActivo'] ?? 0) as num).toDouble();
    final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
    final int cuotasTotales = ((c['cuotasTotales'] ?? 12) as num).toInt();
    final int cuotasPagadas = ((c['cuotasPagadas'] ?? 0) as num).toInt();
    final double totalConInteres = montoActivo * (1 + interes / 100);
    final double cuotaMonto =
        (montoActivo > 0 && cuotasTotales > 0) ? totalConInteres / cuotasTotales : 0.0;

    final double abonadoServidor = ((c['totalAbonado'] ?? 0) as num).toDouble();
    if (abonadoServidor > 0) {
      return abonadoServidor.clamp(0.0, totalConInteres);
    }
    return (cuotasPagadas * cuotaMonto).clamp(0.0, totalConInteres);
  }

  List<Map<String, dynamic>> _generarPlanPagos(Map c) {
    final double montoActivo = ((c['montoActivo'] ?? 0) as num).toDouble();
    final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
    final int cuotasTotales = ((c['cuotasTotales'] ?? 12) as num).toInt();
    final int cuotasPagadas = ((c['cuotasPagadas'] ?? 0) as num).toInt();
    final String frecuencia = (c['frecuencia'] ?? 'Semanal').toString();

    if (montoActivo <= 0 || cuotasTotales <= 0) return [];

    final double totalConInteres = montoActivo * (1 + interes / 100);
    final double cuotaMonto = totalConInteres / cuotasTotales;
    final int intervalo = _intervaloDiasFrecuencia(frecuencia);
    final hoy = _normalizarFecha(DateTime.now());

    DateTime? fechaBase;
    final dynamic rawFecha = c['fechaInicio'] ??
        c['fechaDesembolso'] ??
        c['fecha_inicio'] ??
        c['created_at'];
    if (rawFecha != null) {
      fechaBase = DateTime.tryParse(rawFecha.toString());
    }
    final DateTime baseNormalizada = _normalizarFecha(fechaBase ?? hoy);

    double restantePorAplicar = _obtenerTotalAbonadoReal(c);

    final List<Map<String, dynamic>> plan = [];
    for (int i = 1; i <= cuotasTotales; i++) {
      final DateTime fechaCuota;
      if (fechaBase != null) {
        fechaCuota = baseNormalizada.add(Duration(days: intervalo * i));
      } else {
        final int offsetPasos = i - cuotasPagadas;
        fechaCuota = baseNormalizada.add(Duration(days: intervalo * offsetPasos));
      }

      String estadoCuota;
      double abonadoEnCuota;
      if (restantePorAplicar >= cuotaMonto - 0.01) {
        estadoCuota = 'pagada';
        abonadoEnCuota = cuotaMonto;
        restantePorAplicar = (restantePorAplicar - cuotaMonto).clamp(0.0, totalConInteres);
      } else if (restantePorAplicar > 0.01) {
        estadoCuota = 'parcial';
        abonadoEnCuota = restantePorAplicar;
        restantePorAplicar = 0.0;
      } else {
        estadoCuota = 'pendiente';
        abonadoEnCuota = 0.0;
      }

      plan.add({
        'numero': i,
        'fechaTexto': DateFormat('dd/MM/yyyy').format(fechaCuota),
        'monto': cuotaMonto,
        'abonado': abonadoEnCuota,
        'restante': (cuotaMonto - abonadoEnCuota).clamp(0.0, cuotaMonto),
        'estado': estadoCuota,
      });
    }
    return plan;
  }

  void _construirHistorialInicial() {
    final c = _clienteActual;
    final int cuotasPagadas = (c['cuotasPagadas'] ?? 0) as int;
    final int cuotasTotales = (c['cuotasTotales'] ?? 12) as int;
    final double montoActivo = (c['montoActivo'] as num).toDouble();
    final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
    final double totalConInteres = montoActivo * (1 + interes / 100);
    final double cuotaEstimada =
        (montoActivo > 0 && cuotasTotales > 0) ? totalConInteres / cuotasTotales : 0.0;
    _historialPagos = montoActivo > 0
        ? [
            if (cuotasPagadas > 0)
              {
                'titulo': 'Abono de Cuota #$cuotasPagadas',
                'fecha': 'Último pago registrado',
                'monto': cuotaEstimada,
                'metodo': 'Efectivo en ruta',
              },
            {
              'titulo': 'Desembolso de Préstamo (${c['frecuencia']})',
              'fecha': c['fechaInicio'] != null
                  ? 'Inicio: ${_formatearFechaBonita(c['fechaInicio'])}'
                  : 'Inicio de ciclo',
              'monto': montoActivo,
              'metodo': 'Capital entregado',
              'esDesembolso': true,
            },
          ]
        : [];
  }

  Future<void> _cambiarFotoPerfil() async {
    final c = _clienteActual;
    final XFile? archivo = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (archivo != null) {
      final Uint8List bytes = await archivo.readAsBytes();
      setState(() {
        c['fotoBytes'] = bytes;
        widget.cliente['fotoBytes'] = bytes;
      });
      await _cartera.editarClienteCompleto(
        cliente: c,
        nombre: c['nombre'] as String,
        cedula: c['cedula'] as String,
        telefono: c['telefono'] as String,
        direccion: (c['direccion'] ?? '') as String,
        estado: c['estado'] as String,
        frecuencia: c['frecuencia'] as String,
        montoActivo: (c['montoActivo'] as num).toDouble(),
        interes: ((c['interes'] ?? 20.0) as num).toDouble(),
        cuotasTotales: (c['cuotasTotales'] ?? 12) as int,
        cuotasPagadas: (c['cuotasPagadas'] ?? 0) as int,
        fotoBytes: bytes,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto de perfil actualizada'),
            backgroundColor: AppColors.primaryEmerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _registrarAbonoRapido() {
    if (_cartera.sistemaCerrado) return;
    final c = _clienteActual;
    final double montoActivo = (c['montoActivo'] as num).toDouble();
    final int pagadas = (c['cuotasPagadas'] ?? 0) as int;
    final int totales = (c['cuotasTotales'] ?? 12) as int;
    if (montoActivo <= 0 || pagadas >= totales) return;
    final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
    final double cuotaEstimada = (montoActivo * (1 + interes / 100)) / totales;
    _cartera.registrarAbonoCliente(c);
    setState(() {
      _historialPagos.insert(0, {
        'titulo': 'Abono de Cuota #${pagadas + 1}',
        'fecha': 'Hoy • Justo ahora',
        'monto': cuotaEstimada,
        'metodo': 'Efectivo registrado',
      });
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pagadas + 1 >= totales
              ? '¡Última cuota pagada! Préstamo saldado y movido al historial.'
              : 'Abono registrado para ${c['nombre']}',
        ),
        backgroundColor: AppColors.primaryEmerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _mostrarModalEditarTodo() {
    final c = _clienteActual;
    final nombreCtrl = TextEditingController(text: c['nombre'] as String);
    final cedulaCtrl = TextEditingController(text: c['cedula'] as String);
    final telefonoCtrl = TextEditingController(text: c['telefono'] as String);
    final direccionCtrl =
        TextEditingController(text: (c['direccion'] ?? '') as String);
    final montoCtrl = TextEditingController(
        text: (c['montoActivo'] as num).toStringAsFixed(0));
    final interesCtrl = TextEditingController(
        text: ((c['interes'] ?? 20.0) as num).toStringAsFixed(0));
    final cuotasTotalesCtrl =
        TextEditingController(text: '${c['cuotasTotales'] ?? 12}');
    final cuotasPagadasCtrl =
        TextEditingController(text: '${c['cuotasPagadas'] ?? 0}');
    String estadoEdit = c['estado'] as String;
    String frecuenciaEdit = c['frecuencia'] as String;
    Uint8List? fotoTemp = c['fotoBytes'] as Uint8List?;
    final String? fotoUrlActual = c['fotoUrl'] as String?;

    final List opcionesFrecuencia = [
      'Diario',
      'Semanal',
      'Quincenal',
      'Mensual',
      'Sin préstamo',
    ];
    if (!opcionesFrecuencia.contains(frecuenciaEdit)) {
      opcionesFrecuencia.add(frecuenciaEdit);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Editar Perfil Completo del Cliente',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: AppColors.darkNavy,
                        backgroundImage: fotoTemp != null
                            ? MemoryImage(fotoTemp!)
                            : (fotoUrlActual != null && fotoUrlActual.isNotEmpty
                                ? NetworkImage(fotoUrlActual) as ImageProvider
                                : null),
                        child: (fotoTemp == null &&
                                (fotoUrlActual == null || fotoUrlActual.isEmpty))
                            ? const Icon(Icons.person,
                                size: 38, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () async {
                          final XFile? archivo = await _picker.pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 600,
                            imageQuality: 85,
                          );
                          if (archivo != null) {
                            final bytes = await archivo.readAsBytes();
                            setModalState(() => fotoTemp = bytes);
                          }
                        },
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Cambiar / Subir Foto de Perfil'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: cedulaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Número de cédula',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: telefonoCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Teléfono',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: direccionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Dirección exacta de cobro',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: estadoEdit,
                        decoration: const InputDecoration(labelText: 'Estado'),
                        items: ['Al día', 'En mora']
                            .map((e) =>
                                DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => estadoEdit = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: frecuenciaEdit,
                        decoration:
                            const InputDecoration(labelText: 'Modalidad'),
                        items: opcionesFrecuencia
                            .map((f) => DropdownMenuItem<String>(
                                value: f as String, child: Text(f)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => frecuenciaEdit = val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: montoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Capital Prestado (C\$)',
                          prefixText: 'C\$ ',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: interesCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Interés',
                          suffixText: '%',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cuotasPagadasCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cuotas pagadas',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: cuotasTotalesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total cuotas',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () {
                    if (nombreCtrl.text.trim().isEmpty) return;
                    final nuevoMonto =
                        double.tryParse(montoCtrl.text.trim()) ?? 0.0;
                    final nuevoInteres =
                        double.tryParse(interesCtrl.text.trim()) ?? 20.0;
                    final nuevasTotales =
                        int.tryParse(cuotasTotalesCtrl.text.trim()) ?? 12;
                    final nuevasPagadas =
                        int.tryParse(cuotasPagadasCtrl.text.trim()) ?? 0;
                    _cartera.editarClienteCompleto(
                      cliente: c,
                      nombre: nombreCtrl.text.trim(),
                      cedula: cedulaCtrl.text.trim(),
                      telefono: telefonoCtrl.text.trim(),
                      direccion: direccionCtrl.text.trim(),
                      estado: estadoEdit,
                      frecuencia: frecuenciaEdit,
                      montoActivo: nuevoMonto,
                      interes: nuevoInteres,
                      cuotasTotales: nuevasTotales,
                      cuotasPagadas: nuevasPagadas.clamp(0, nuevasTotales),
                      fotoBytes: fotoTemp,
                    );
                    setState(() {
                      _construirHistorialInicial();
                    });
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Datos del cliente actualizados'),
                        backgroundColor: AppColors.primaryEmerald,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Guardar Todos los Cambios'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _clienteActual;
    final nombre = c['nombre'] as String;
    final cedula = c['cedula'] as String;
    final telefono = c['telefono'] as String;
    final direccion =
        (c['direccion'] ?? 'Sin dirección registrada') as String;
    final frecuencia = c['frecuencia'] as String;
    final estado = c['estado'] as String;
    final bool esMora = estado == 'En mora';
    final Uint8List? fotoBytes = c['fotoBytes'] as Uint8List?;
    final String? fotoUrl = c['fotoUrl'] as String?;

    final double montoActivo = (c['montoActivo'] as num).toDouble();
    final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
    final int cuotasTotales = (c['cuotasTotales'] ?? 12) as int;
    final int cuotasPagadas = (c['cuotasPagadas'] ?? 0) as int;
    final double totalConInteres = montoActivo * (1 + interes / 100);
    final double cuotaMonto = (montoActivo > 0 && cuotasTotales > 0)
        ? totalConInteres / cuotasTotales
        : 0.0;
    final double totalAbonadoReal = _obtenerTotalAbonadoReal(c);
    final double saldoPendiente = montoActivo > 0
        ? (totalConInteres - totalAbonadoReal).clamp(0.0, totalConInteres)
        : 0.0;
    final double progreso = (montoActivo > 0 && totalConInteres > 0)
        ? (totalAbonadoReal / totalConInteres).clamp(0.0, 1.0)
        : 0.0;
    final iniciales = nombre
        .split(' ')
        .take(2)
        .map((e) => e.isNotEmpty ? e[0] : '')
        .join();
    final planPagos = _generarPlanPagos(c);
    final int cuotasCompletas =
        planPagos.where((item) => item['estado'] == 'pagada').length;
    final int cuotasParciales =
        planPagos.where((item) => item['estado'] == 'parcial').length;
    final int cuotasPendientes =
        planPagos.where((item) => item['estado'] == 'pendiente').length;
    final List historialPrestamos =
        (c['historialPrestamos'] as List?) ?? [];

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text(
          'Perfil del Cliente',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _mostrarModalEditarTodo,
        backgroundColor: AppColors.primaryEmerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Editar Perfil'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 90),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 145,
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.darkNavy,
                            AppColors.navySlate,
                            AppColors.primaryEmerald
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -48,
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: CircleAvatar(
                              radius: 46,
                              backgroundColor: AppColors.darkNavy,
                              backgroundImage: fotoBytes != null
                                  ? MemoryImage(fotoBytes)
                                  : (fotoUrl != null && fotoUrl.isNotEmpty
                                      ? NetworkImage(fotoUrl) as ImageProvider
                                      : null),
                              child: (fotoBytes == null &&
                                      (fotoUrl == null || fotoUrl.isEmpty))
                                  ? Text(
                                      iniciales,
                                      style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: InkWell(
                              onTap: _cambiarFotoPerfil,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryEmerald,
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 56),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Text(
                        nombre,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: esMora
                                  ? AppColors.statusDanger.withValues(alpha: 0.12)
                                  : AppColors.statusSuccess
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              estado,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: esMora
                                    ? AppColors.statusDanger
                                    : AppColors.primaryEmerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '• Modalidad $frecuencia',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed:
                                  (montoActivo > 0 && !_cartera.sistemaCerrado)
                                      ? _registrarAbonoRapido
                                      : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primaryEmerald,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.payments_outlined, size: 18),
                              label: Text(_cartera.sistemaCerrado
                                  ? 'Jornada Cerrada'
                                  : 'Registrar Abono'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Llamando al $telefono...'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.phone_outlined, size: 18),
                              label: const Text('Llamar'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Información del Cliente',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _InfoRow(
                            icon: Icons.badge_outlined,
                            label: 'Cédula de Identidad',
                            value: cedula,
                          ),
                          const SizedBox(height: 12),
                          _InfoRow(
                            icon: Icons.phone_android_outlined,
                            label: 'Teléfono de Contacto',
                            value: telefono,
                          ),
                          const SizedBox(height: 12),
                          _InfoRow(
                            icon: Icons.location_on_outlined,
                            label: 'Dirección de Cobro',
                            value: direccion,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Estado del Préstamo Activo',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                montoActivo > 0
                                    ? '$cuotasPagadas/$cuotasTotales cuotas'
                                    : 'Sin crédito',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryEmerald,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _MiniMetric(
                                  label: 'Capital Prestado',
                                  value: _currencyFormat.format(montoActivo),
                                ),
                              ),
                              Expanded(
                                child: _MiniMetric(
                                  label: 'Saldo Pendiente',
                                  value: _currencyFormat.format(saldoPendiente),
                                  highlight: true,
                                ),
                              ),
                              Expanded(
                                child: _MiniMetric(
                                  label: 'Cuota $frecuencia',
                                  value: _currencyFormat.format(cuotaMonto),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progreso,
                              minHeight: 8,
                              backgroundColor: AppColors.backgroundLight,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                esMora
                                    ? AppColors.statusDanger
                                    : AppColors.primaryEmerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (planPagos.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          dividerColor: Colors.transparent,
                        ),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          tilePadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          childrenPadding: const EdgeInsets.only(
                              left: 16, right: 16, bottom: 16),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.calendar_month_rounded,
                              color: Color(0xFF2563EB),
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Plan de Pagos Proyectado',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            cuotasParciales > 0
                                ? '$cuotasCompletas pagadas • $cuotasParciales parcial • $cuotasPendientes pendientes ($frecuencia)'
                                : '$cuotasCompletas pagadas • $cuotasPendientes pendientes ($frecuencia)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          children: [
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: planPagos.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 14),
                              itemBuilder: (context, index) {
                                final item = planPagos[index];
                                final String estadoItem =
                                    item['estado'].toString();
                                final bool pagada = estadoItem == 'pagada';
                                final bool parcial = estadoItem == 'parcial';

                                final Color colorEstado = pagada
                                    ? AppColors.primaryEmerald
                                    : (parcial
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFF2563EB));
                                final IconData iconoEstado = pagada
                                    ? Icons.check_circle_rounded
                                    : (parcial
                                        ? Icons.timelapse_rounded
                                        : Icons.schedule_rounded);
                                final String textoEstado = pagada
                                    ? 'Pagada'
                                    : (parcial ? 'Parcial' : 'Pendiente');

                                return Row(
                                  children: [
                                    Icon(
                                      iconoEstado,
                                      size: 20,
                                      color: colorEstado,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Cuota #${item['numero']} de $cuotasTotales',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            parcial
                                                ? 'Abonado ${_currencyFormat.format(item['abonado'])} • Resta ${_currencyFormat.format(item['restante'])}'
                                                : 'Fecha estimada: ${item['fechaTexto']}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: parcial
                                                  ? const Color(0xFFB45309)
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _currencyFormat.format(item['monto']),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          textoEstado,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: colorEstado,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Historial de Movimientos',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_historialPagos.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'Este cliente aún no tiene préstamos ni abonos registrados.',
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13),
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _historialPagos.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 20),
                              itemBuilder: (context, index) {
                                final mov = _historialPagos[index];
                                final bool esDesembolso =
                                    mov['esDesembolso'] == true;
                                return Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: esDesembolso
                                          ? AppColors.darkNavy
                                              .withValues(alpha: 0.1)
                                          : AppColors.statusSuccess
                                              .withValues(alpha: 0.14),
                                      child: Icon(
                                        esDesembolso
                                            ? Icons.outbox_rounded
                                            : Icons.check_circle_outline_rounded,
                                        size: 18,
                                        color: esDesembolso
                                            ? AppColors.darkNavy
                                            : AppColors.primaryEmerald,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            mov['titulo'],
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${mov['fecha']} • ${mov['metodo']}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      _currencyFormat.format(mov['monto']),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: esDesembolso
                                            ? AppColors.textPrimary
                                            : AppColors.primaryEmerald,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Historial de Préstamos',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (historialPrestamos.isNotEmpty)
                                Text(
                                  '${historialPrestamos.length} ${historialPrestamos.length == 1 ? 'saldado' : 'saldados'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryEmerald,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (historialPrestamos.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                child: Text(
                                  'Aún no hay préstamos finalizados para este cliente.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: historialPrestamos.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 20),
                              itemBuilder: (context, index) {
                                final p = historialPrestamos[index];
                                final double monto =
                                    ((p['monto'] ?? 0) as num).toDouble();
                                final double totalPagado =
                                    ((p['totalPagado'] ?? monto) as num)
                                        .toDouble();
                                final int cuotas =
                                    ((p['cuotasTotales'] ?? 0) as num).toInt();
                                final String freq =
                                    (p['frecuencia'] ?? 'Semanal').toString();
                                final String inicio =
                                    _formatearFechaBonita(p['fechaInicio']);
                                final String fin =
                                    _formatearFechaBonita(p['fechaFin']);

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AppColors.statusSuccess
                                          .withValues(alpha: 0.14),
                                      child: const Icon(
                                        Icons.verified_rounded,
                                        size: 18,
                                        color: AppColors.primaryEmerald,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Préstamo de ${_currencyFormat.format(monto)}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AppColors.statusSuccess
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Text(
                                                  'Saldado',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors
                                                        .primaryEmerald,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '$cuotas cuotas ($freq) • Total pagado: ${_currencyFormat.format(totalPagado)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Inicio: $inicio  •  Finalizado: $fin',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style:
                    const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  const _MiniMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: highlight ? AppColors.primaryEmerald : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}