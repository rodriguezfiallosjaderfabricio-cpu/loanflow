import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';

class NuevoPrestamoScreen extends StatefulWidget {
  const NuevoPrestamoScreen({super.key});

  @override
  State<NuevoPrestamoScreen> createState() => _NuevoPrestamoScreenState();
}

class _NuevoPrestamoScreenState extends State<NuevoPrestamoScreen> {
  final _currencyFormat = NumberFormat.currency(symbol: 'C\$ ', decimalDigits: 2);
  final _dateFormat = DateFormat('dd/MM/yyyy');
  final _cartera = CarteraService();
  final _montoCtrl = TextEditingController(text: '15000');
  final _interesCtrl = TextEditingController(text: '20');
  final _diasPersonalizadoCtrl = TextEditingController(text: '10');

  late String _clienteSeleccionado;
  String _frecuenciaSeleccionada = 'Semanal';
  int _numeroCuotas = 12;
  int _cuotasPagadas = 0;
  DateTime _fechaProximoCobro = DateTime.now();

  final List<String> _frecuencias = [
    'Diario',
    'Semanal',
    'Quincenal',
    'Mensual',
    'Personalizado',
  ];

  @override
  void initState() {
    super.initState();
    _clienteSeleccionado = _cartera.clientes.isNotEmpty
        ? _cartera.clientes.first['nombre'] as String
        : '';
    _cartera.addListener(_onCarteraChanged);
  }

  @override
  void dispose() {
    _cartera.removeListener(_onCarteraChanged);
    _montoCtrl.dispose();
    _interesCtrl.dispose();
    _diasPersonalizadoCtrl.dispose();
    super.dispose();
  }

  void _onCarteraChanged() {
    if (mounted) {
      setState(() {
        final existe = _cartera.clientes
            .any((c) => c['nombre'] == _clienteSeleccionado);
        if (!existe && _cartera.clientes.isNotEmpty) {
          _clienteSeleccionado = _cartera.clientes.first['nombre'] as String;
        }
      });
    }
  }

  double get _monto => double.tryParse(_montoCtrl.text) ?? 0.0;
  double get _tasaInteres => double.tryParse(_interesCtrl.text) ?? 0.0;
  double get _interesTotal => _monto * (_tasaInteres / 100);
  double get _totalAPagar => _monto + _interesTotal;
  double get _montoPorCuota =>
      _numeroCuotas > 0 ? _totalAPagar / _numeroCuotas : 0.0;
  double get _totalYaAbonado => _cuotasPagadas * _montoPorCuota;
  double get _saldoPendiente =>
      (_totalAPagar - _totalYaAbonado).clamp(0.0, _totalAPagar);

  Future<void> _seleccionarFechaCobro() async {
    final hoy = DateTime.now();
    final inicial = DateTime(
      _fechaProximoCobro.year,
      _fechaProximoCobro.month,
      _fechaProximoCobro.day,
    );
    final seleccionada = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(hoy.year - 2, 1, 1),
      lastDate: DateTime(hoy.year + 5, 12, 31),
      helpText: 'Fecha del próximo cobro (cuaderno o acuerdo)',
    );
    if (seleccionada != null && mounted) {
      setState(() => _fechaProximoCobro = seleccionada);
    }
  }

  void _registrarPrestamo() {
    if (_monto <= 0 || _clienteSeleccionado.isEmpty) return;

    final modalidad = _frecuenciaSeleccionada == 'Personalizado'
        ? 'Cada ${_diasPersonalizadoCtrl.text} días'
        : _frecuenciaSeleccionada;

    final fechaNormalizada = DateTime(
      _fechaProximoCobro.year,
      _fechaProximoCobro.month,
      _fechaProximoCobro.day,
    );

    _cartera.registrarNuevoPrestamo(
      nombreCliente: _clienteSeleccionado,
      monto: _monto,
      interes: _tasaInteres,
      frecuencia: modalidad,
      numeroCuotas: _numeroCuotas,
      cuotasPagadas: _cuotasPagadas,
      fechaProximoCobro: fechaNormalizada,
    );

    final extraMsg = _cuotasPagadas > 0
        ? ' ($_cuotasPagadas/$_numeroCuotas ya pagadas)'
        : '';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Préstamo de ${_currencyFormat.format(_monto)} ($modalidad)$extraMsg asignado a $_clienteSeleccionado · Próx. cobro: ${_dateFormat.format(fechaNormalizada)}',
        ),
        backgroundColor: AppColors.primaryEmerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nombresClientes =
        _cartera.clientes.map((c) => c['nombre'] as String).toList();
    final hoy = DateTime.now();
    final esCobroHoy = _fechaProximoCobro.year == hoy.year &&
        _fechaProximoCobro.month == hoy.month &&
        _fechaProximoCobro.day == hoy.day;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Registrar Nuevo Préstamo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Configura monto, interés, frecuencia y fecha de cobro',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Prestatario / Cliente',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue:
                  nombresClientes.contains(_clienteSeleccionado)
                      ? _clienteSeleccionado
                      : (nombresClientes.isNotEmpty ? nombresClientes.first : null),
              items: nombresClientes
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _clienteSeleccionado = val);
              },
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_search_outlined),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Monto Prestado (C\$)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _montoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixText: 'C\$ ',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Interés (%)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _interesCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          suffixText: '%',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [5000, 10000, 15000, 25000].map((montoRapido) {
                return ActionChip(
                  label: Text('+C\$ $montoRapido'),
                  onPressed: () {
                    setState(() {
                      _montoCtrl.text = montoRapido.toString();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            const Text(
              'Frecuencia de Pago Acordada',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _frecuencias.map((freq) {
                final seleccionada = _frecuenciaSeleccionada == freq;
                return ChoiceChip(
                  label: Text(freq),
                  selected: seleccionada,
                  onSelected: (_) =>
                      setState(() => _frecuenciaSeleccionada = freq),
                  selectedColor: AppColors.primaryEmerald,
                  labelStyle: TextStyle(
                    color: seleccionada ? Colors.white : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  checkmarkColor: Colors.white,
                );
              }).toList(),
            ),
            if (_frecuenciaSeleccionada == 'Personalizado') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _diasPersonalizadoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cada cuántos días se cobra',
                  prefixIcon: Icon(Icons.event_repeat_outlined),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const Text(
              'Fecha del Próximo Cobro',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 4),
            const Text(
              'Indica la fecha real en que toca cobrar (evita meter préstamos de libreta en Cobros de Hoy).',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_today_outlined,
                  color: AppColors.primaryEmerald,
                ),
                title: Text(
                  _dateFormat.format(_fechaProximoCobro),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  esCobroHoy
                      ? 'Programado para hoy'
                      : 'Programado para fecha específica',
                ),
                trailing: TextButton(
                  onPressed: _seleccionarFechaCobro,
                  child: const Text('Cambiar'),
                ),
                onTap: _seleccionarFechaCobro,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Número de Cuotas',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: _numeroCuotas > 1
                          ? () => setState(() {
                                _numeroCuotas--;
                                if (_cuotasPagadas > _numeroCuotas) {
                                  _cuotasPagadas = _numeroCuotas;
                                }
                              })
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$_numeroCuotas cuotas (${_frecuenciaSeleccionada.toLowerCase()})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _numeroCuotas++),
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: AppColors.primaryEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Cuotas ya pagadas en cuaderno (Opcional)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 4),
            const Text(
              'Déjalo en 0 si es un préstamo nuevo.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: _cuotasPagadas > 0
                          ? () => setState(() => _cuotasPagadas--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$_cuotasPagadas de $_numeroCuotas pagadas',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _cuotasPagadas > 0
                            ? AppColors.primaryEmerald
                            : AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: _cuotasPagadas < _numeroCuotas
                          ? () => setState(() => _cuotasPagadas++)
                          : null,
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: AppColors.primaryEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.darkNavy,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'RESUMEN FINANCIERO CALCULADO',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Capital solicitado:',
                          style: TextStyle(color: Colors.white70)),
                      Text(_currencyFormat.format(_monto),
                          style: const TextStyle(color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Interés (${_tasaInteres.toStringAsFixed(0)}%):',
                          style: const TextStyle(color: Colors.white70)),
                      Text(_currencyFormat.format(_interesTotal),
                          style: const TextStyle(
                              color: AppColors.statusSuccess)),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total a Pagar:',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
                      Text(
                        _currencyFormat.format(_totalAPagar),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18),
                      ),
                    ],
                  ),
                  if (_cuotasPagadas > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Ya abonado ($_cuotasPagadas cuotas):',
                            style: const TextStyle(color: Colors.white70)),
                        Text(
                          '- ${_currencyFormat.format(_totalYaAbonado)}',
                          style: const TextStyle(
                              color: AppColors.statusSuccess,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Saldo pendiente:',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _currencyFormat.format(_saldoPendiente),
                          style: const TextStyle(
                              color: Colors.amberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cuota $_frecuenciaSeleccionada:',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      Text(
                        _currencyFormat.format(_montoPorCuota),
                        style: const TextStyle(
                          color: AppColors.statusSuccess,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Próximo cobro:',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        _dateFormat.format(_fechaProximoCobro),
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _registrarPrestamo,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Registrar Préstamo'),
            ),
          ],
        ),
      ),
    );
  }
}