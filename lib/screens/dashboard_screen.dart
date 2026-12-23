import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  final String userRole;
  const DashboardScreen({super.key, required this.userRole});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _currencyFormat = NumberFormat.currency(symbol: 'C\$ ', decimalDigits: 2);
  final _cartera = CarteraService();
  bool _mostrarConInteres = false;

  @override
  void initState() {
    super.initState();
    _cartera.addListener(_onCarteraChanged);
  }

  @override
  void dispose() {
    _cartera.removeListener(_onCarteraChanged);
    super.dispose();
  }

  void _onCarteraChanged() {
    if (mounted) setState(() {});
  }

  void _mostrarMenuPerfil() {
    final nombreMostrar = _cartera.nombreUsuario.isNotEmpty
        ? _cartera.nombreUsuario
        : 'Administrador';
    final correoMostrar = _cartera.correoUsuario;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Row(
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.darkNavy,
                  child: Icon(Icons.person, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombreMostrar,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.userRole,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryEmerald,
                        ),
                      ),
                      if (correoMostrar.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          correoMostrar,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.statusDanger,
                  side: const BorderSide(color: AppColors.statusDanger),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _cartera.cerrarSesion();
                  if (!mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (_) => false,
                  );
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text(
                  'Cerrar Sesión',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map? _buscarClientePorCobro(Map cobro) {
    final dynamic cid = cobro['clienteId'] ?? cobro['cliente_id'];
    final String nombre =
        (cobro['cliente'] ?? cobro['nombre'] ?? '').toString().trim().toLowerCase();

    for (final c in _cartera.clientes) {
      if (cid != null && c['id'] == cid) return c;
    }
    for (final c in _cartera.clientes) {
      if ((c['nombre'] ?? '').toString().trim().toLowerCase() == nombre) {
        return c;
      }
    }
    return null;
  }

  double _calcularSaldoRestanteCliente(Map? cliente) {
    if (cliente == null) return 0.0;
    final double montoActivo = ((cliente['montoActivo'] ?? 0) as num).toDouble();
    final double interes = ((cliente['interes'] ?? 20.0) as num).toDouble();
    final int cuotasTotales = ((cliente['cuotasTotales'] ?? 12) as num).toInt();
    final int cuotasPagadas = ((cliente['cuotasPagadas'] ?? 0) as num).toInt();
    final double totalConInteres = montoActivo * (1 + interes / 100);
    if (montoActivo <= 0 || totalConInteres <= 0) return 0.0;

    final double abonadoServidor = ((cliente['totalAbonado'] ?? 0) as num).toDouble();
    final double cuotaMonto =
        cuotasTotales > 0 ? totalConInteres / cuotasTotales : 0.0;
    final double totalAbonado = abonadoServidor > 0
        ? abonadoServidor.clamp(0.0, totalConInteres)
        : (cuotasPagadas * cuotaMonto).clamp(0.0, totalConInteres);

    return (totalConInteres - totalAbonado).clamp(0.0, totalConInteres);
  }

  double? _obtenerSaldoActualCobro(Map cobro, Map? cliente) {
    final double saldoCliente = _calcularSaldoRestanteCliente(cliente);
    if (saldoCliente > 0) return saldoCliente;

    final dynamic saldoDirecto =
        cobro['saldoActual'] ?? cobro['saldo_actual'] ?? cobro['saldoRestante'] ?? cobro['saldo_restante'];
    if (saldoDirecto is num && saldoDirecto.toDouble() > 0) {
      return saldoDirecto.toDouble();
    }

    final double cuotaNormal = ((cobro['monto'] ?? 0) as num).toDouble();
    final String cuotaTexto = (cobro['cuota'] ?? cobro['cuotaNum'] ?? '').toString();
    final match = RegExp(r'(\d+)\s*/\s*(\d+)').firstMatch(cuotaTexto);
    if (match != null && cuotaNormal > 0) {
      final int actual = int.tryParse(match.group(1) ?? '') ?? 0;
      final int total = int.tryParse(match.group(2) ?? '') ?? 0;
      if (total > 0 && actual >= 1 && actual <= total) {
        final int cuotasRestantes = (total - actual + 1).clamp(1, total);
        return cuotaNormal * cuotasRestantes;
      }
    }
    return null;
  }

  void _mostrarReciboCobro({
    required String nombre,
    required String cedula,
    required String cuotaTexto,
    required double saldoAnterior,
    required double montoCobradoHoy,
    required double saldoRestante,
  }) {
    final ahora = DateTime.now();
    final fechaStr = DateFormat('dd/MM/yyyy').format(ahora);
    final horaStr = DateFormat('hh:mm a').format(ahora);

    final textoRecibo = [
      'RECIBO DE COBRO - LOANFLOW',
      'Fecha: $fechaStr  Hora: $horaStr',
      'Cliente: $nombre',
      if (cedula.isNotEmpty) 'Cédula: $cedula',
      if (cuotaTexto.isNotEmpty) 'Referencia: $cuotaTexto',
      '----------------------------',
      'Saldo anterior: ${_currencyFormat.format(saldoAnterior)}',
      'Cobrado hoy: ${_currencyFormat.format(montoCobradoHoy)}',
      'Saldo restante: ${_currencyFormat.format(saldoRestante)}',
    ].join('\n');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryEmerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: AppColors.primaryEmerald,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recibo de Cobro',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Datos para recibo físico',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.normal,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.backgroundLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ReciboFila(label: 'Fecha', value: '$fechaStr • $horaStr'),
              const SizedBox(height: 8),
              _ReciboFila(label: 'Cliente', value: nombre),
              if (cedula.isNotEmpty) ...[
                const SizedBox(height: 8),
                _ReciboFila(label: 'Cédula', value: cedula),
              ],
              if (cuotaTexto.isNotEmpty) ...[
                const SizedBox(height: 8),
                _ReciboFila(label: 'Referencia', value: cuotaTexto),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              _ReciboFila(
                label: 'Saldo anterior',
                value: _currencyFormat.format(saldoAnterior),
              ),
              const SizedBox(height: 8),
              _ReciboFila(
                label: 'Cobrado hoy',
                value: _currencyFormat.format(montoCobradoHoy),
                valueColor: AppColors.primaryEmerald,
                bold: true,
                fontSize: 15,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.darkNavy,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Saldo restante',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      _currencyFormat.format(saldoRestante),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: textoRecibo));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Datos del recibo copiados'),
                  behavior: SnackBarBehavior.floating,
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryEmerald,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  void _registrarCobro(int index) {
    if (_cartera.sistemaCerrado) return;
    final cobro = _cartera.cobrosHoy[index];
    final String nombre =
        (cobro['cliente'] ?? cobro['nombre'] ?? 'Cliente').toString();
    final String cuotaTexto =
        (cobro['cuota'] ?? cobro['cuotaNum'] ?? '').toString();
    final double cuotaNormal = ((cobro['monto'] ?? 0) as num).toDouble();
    final clienteAntes = _buscarClientePorCobro(cobro);
    final double? saldoEstimadoAntes = _obtenerSaldoActualCobro(cobro, clienteAntes);
    final double saldoAntes = saldoEstimadoAntes ?? 0.0;
    final String cedula = (clienteAntes?['cedula'] ?? '').toString().trim();

    final montoCtrl = TextEditingController();
    bool usarPersonalizado = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final double? montoIngresado =
              double.tryParse(montoCtrl.text.replaceAll(',', '').trim());
          final double montoFinal = usarPersonalizado
              ? (montoIngresado ?? 0)
              : cuotaNormal;
          final int cuotasEquiv = (cuotaNormal > 0 && montoFinal > 0)
              ? (montoFinal / cuotaNormal).round().clamp(1, 999)
              : 1;
          final double saldoRestanteEstimado = saldoAntes > 0
              ? (saldoAntes - montoFinal).clamp(0.0, saldoAntes)
              : 0.0;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Registrar cobro — $nombre',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cuota normal: ${_currencyFormat.format(cuotaNormal)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Saldo actual',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              saldoEstimadoAntes != null
                                  ? _currencyFormat.format(saldoAntes)
                                  : 'No disponible',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: const Color(0xFFE2E8F0),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Saldo restante (est.)',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              saldoEstimadoAntes != null
                                  ? _currencyFormat.format(saldoRestanteEstimado)
                                  : 'No disponible',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryEmerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Cuota normal')),
                        selected: !usarPersonalizado,
                        selectedColor: AppColors.darkNavy,
                        labelStyle: TextStyle(
                          color: !usarPersonalizado
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) =>
                            setModalState(() => usarPersonalizado = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Personalizado')),
                        selected: usarPersonalizado,
                        selectedColor: AppColors.darkNavy,
                        labelStyle: TextStyle(
                          color: usarPersonalizado
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) =>
                            setModalState(() => usarPersonalizado = true),
                      ),
                    ),
                  ],
                ),
                if (usarPersonalizado) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: montoCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monto recibido (C\$)',
                      hintText: 'Ej. 2437.50',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  if (montoFinal > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.statusSuccess.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Equivale aprox. a $cuotasEquiv ${cuotasEquiv == 1 ? 'cuota' : 'cuotas'} • Total a registrar: ${_currencyFormat.format(montoFinal)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryEmerald,
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: (usarPersonalizado && montoFinal <= 0)
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          await _cartera.registrarCobroHoy(
                            index,
                            montoPersonalizado:
                                usarPersonalizado ? montoFinal : null,
                          );
                          if (!mounted) return;
                          final clienteDespues = _buscarClientePorCobro(cobro);
                          final double saldoDespues =
                              _calcularSaldoRestanteCliente(clienteDespues);
                          final double saldoRestanteFinal =
                              clienteDespues != null && saldoDespues > 0
                                  ? saldoDespues
                                  : (saldoAntes - montoFinal)
                                      .clamp(0.0, double.infinity);

                          _mostrarReciboCobro(
                            nombre: nombre,
                            cedula: cedula,
                            cuotaTexto: cuotaTexto,
                            saldoAnterior: saldoAntes > 0
                                ? saldoAntes
                                : saldoRestanteFinal + montoFinal,
                            montoCobradoHoy: montoFinal,
                            saldoRestante: saldoRestanteFinal,
                          );
                        },
                  child: const Text('Confirmar Cobro'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _confirmarRevertirCobro(int index, String nombre) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Anular cobro'),
        content: Text(
          '¿Deseas deshacer el cobro de $nombre y regresarlo a pendiente?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _cartera.revertirCobroHoy(index);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cobro anulado: $nombre'),
                    backgroundColor: AppColors.statusDanger,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Sí, anular'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double capitalEnCalle = _cartera.capitalEnCalle;
    double totalConInteres = 0.0;
    double interesTotal = 0.0;

    for (final c in _cartera.clientes) {
      final double montoActivo = ((c['montoActivo'] ?? 0) as num).toDouble();
      if (montoActivo <= 0) continue;
      final double interes = ((c['interes'] ?? 20.0) as num).toDouble();
      final double totalCliente = montoActivo * (1 + interes / 100);
      totalConInteres += totalCliente;
      interesTotal += (totalCliente - montoActivo);
    }

    if (totalConInteres <= 0 && capitalEnCalle > 0) {
      totalConInteres = capitalEnCalle * 1.20;
      interesTotal = totalConInteres - capitalEnCalle;
    }

    final double porcentajeInteres =
        capitalEnCalle > 0 ? (interesTotal / capitalEnCalle) * 100 : 0.0;

    double cobradoHoy = 0.0;
    double totalHoy = 0.0;
    int pendientesCount = 0;

    for (final c in _cartera.cobrosHoy) {
      final double monto = ((c['monto'] ?? 0) as num).toDouble();
      final bool esPagado = c['pagado'] == true || c['estado'] == 'pagado';
      totalHoy += monto;
      if (esPagado) {
        cobradoHoy += monto;
      } else {
        pendientesCount++;
      }
    }

    final double porCobrarHoy = totalHoy - cobradoHoy;
    final double progresoHoy = totalHoy > 0 ? cobradoHoy / totalHoy : 0.0;
    final int pctAlDia = _cartera.totalClientes > 0
        ? ((_cartera.clientesAlDia / _cartera.totalClientes) * 100).round()
        : 100;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryEmerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: AppColors.primaryEmerald,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'LoanFlow',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Perfil: ${widget.userRole}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _mostrarMenuPerfil,
              child: const CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.darkNavy,
                child: Icon(Icons.person, color: Colors.white, size: 18),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_cartera.sistemaCerrado) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.statusDanger.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.statusDanger.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_clock_rounded,
                      color: AppColors.statusDanger,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Sistema de cobros cerrado por hoy (${_cartera.horaCierreReal ?? ""}). Reporte archivado en Historial.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.statusDanger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.darkNavy, AppColors.navySlate],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _mostrarConInteres
                              ? 'TOTAL EN CALLE CON INTERÉS'
                              : 'CAPITAL ACTIVO EN LA CALLE',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => setState(
                              () => _mostrarConInteres = !_mostrarConInteres,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _mostrarConInteres
                                        ? Icons.account_balance_wallet_outlined
                                        : Icons.percent_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _mostrarConInteres
                                        ? 'Ver capital'
                                        : 'Ver con interés',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: (_cartera.sistemaCerrado
                                      ? AppColors.statusDanger
                                      : AppColors.primaryEmerald)
                                  .withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _cartera.sistemaCerrado
                                  ? 'Jornada Cerrada'
                                  : 'Cartera Activa',
                              style: TextStyle(
                                color: _cartera.sistemaCerrado
                                    ? const Color(0xFFFCA5A5)
                                    : AppColors.statusSuccess,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currencyFormat.format(
                      _mostrarConInteres ? totalConInteres : capitalEnCalle,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_mostrarConInteres)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Capital: ${_currencyFormat.format(capitalEnCalle)}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Interés: ${_currencyFormat.format(interesTotal)} (${porcentajeInteres.toStringAsFixed(1)}%)',
                            style: const TextStyle(
                              color: AppColors.statusSuccess,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const Text(
                      'Total prestado activo en toda la cartera',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primaryEmerald.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.today_rounded,
                                size: 16,
                                color: AppColors.primaryEmerald,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Meta de Cobro del Día',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Total: ${_currencyFormat.format(totalHoy)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Por cobrar hoy',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _currencyFormat.format(porCobrarHoy),
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 32,
                          color: const Color(0xFFE2E8F0),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Cobrado hoy',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _currencyFormat.format(cobradoHoy),
                                style: const TextStyle(
                                  color: AppColors.primaryEmerald,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progresoHoy,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: const AlwaysStoppedAnimation(AppColors.statusSuccess),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Estado de Cartera',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Clientes',
                    value: '${_cartera.totalClientes}',
                    subtitle: 'Registrados',
                    icon: Icons.people_alt_rounded,
                    color: AppColors.darkNavy,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'Al Día',
                    value: '${_cartera.clientesAlDia}',
                    subtitle: '$pctAlDia% cartera',
                    icon: Icons.check_circle_rounded,
                    color: AppColors.statusSuccess,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'En Mora',
                    value: '${_cartera.clientesEnMora}',
                    subtitle: 'Por gestionar',
                    icon: Icons.warning_amber_rounded,
                    color: AppColors.statusDanger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Cobros de Hoy',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '$pendientesCount pendientes',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_cartera.cobrosHoy.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'No hay cobros programados para hoy.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _cartera.cobrosHoy.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final cobro = _cartera.cobrosHoy[index];
                  final bool esPagado =
                      cobro['pagado'] == true || cobro['estado'] == 'pagado';
                  final bool esMora = cobro['estado'] == 'mora';
                  final String nombre =
                      (cobro['cliente'] ?? cobro['nombre'] ?? 'Cliente')
                          .toString();
                  final String frecuencia =
                      (cobro['frecuencia'] ?? 'Cuota').toString();
                  final String cuotaTexto =
                      (cobro['cuota'] ?? cobro['cuotaNum'] ?? '').toString();
                  final double monto =
                      ((cobro['monto'] ?? 0) as num).toDouble();
                  final cliente = _buscarClientePorCobro(cobro);
                  final double? saldoActual =
                      _obtenerSaldoActualCobro(cobro, cliente);

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: esMora
                                ? AppColors.statusDanger.withValues(alpha: 0.12)
                                : AppColors.primaryEmerald
                                    .withValues(alpha: 0.12),
                            child: Text(
                              nombre.isNotEmpty
                                  ? nombre.substring(0, 1).toUpperCase()
                                  : 'C',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: esMora
                                    ? AppColors.statusDanger
                                    : AppColors.primaryEmerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nombre,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.backgroundLight,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                            color: const Color(0xFFCBD5E1)),
                                      ),
                                      child: Text(
                                        frecuencia,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      cuotaTexto,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: esMora
                                            ? AppColors.statusDanger
                                            : AppColors.textSecondary,
                                        fontWeight: esMora
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  saldoActual != null
                                      ? 'Saldo actual: ${_currencyFormat.format(saldoActual)}'
                                      : 'Saldo actual: No disponible',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _currencyFormat.format(monto),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (esPagado)
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: _cartera.sistemaCerrado
                                      ? null
                                      : () => _confirmarRevertirCobro(index, nombre),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusSuccess
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.check,
                                            size: 14,
                                            color: AppColors.primaryEmerald),
                                        SizedBox(width: 4),
                                        Text(
                                          'Cobrado',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryEmerald,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                FilledButton(
                                  onPressed: _cartera.sistemaCerrado
                                      ? null
                                      : () => _registrarCobro(index),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: esMora
                                        ? AppColors.statusDanger
                                        : AppColors.primaryEmerald,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 0),
                                    minimumSize: const Size(0, 32),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    _cartera.sistemaCerrado
                                        ? 'Cerrado'
                                        : 'Cobrar',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ReciboFila extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;
  final double fontSize;

  const _ReciboFila({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}