import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  final _cartera = CarteraService();
  final _currencyFormat = NumberFormat.currency(symbol: 'C\$ ', decimalDigits: 2);
  DateTime _mesVisible = DateTime(DateTime.now().year, DateTime.now().month, 1);

  final List _nombresMeses = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  @override
  void initState() {
    super.initState();
    _cartera.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _cartera.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  void _abrirDetalleDia(Map registroCierre) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetalleDiaHistorialScreen(cierre: registroCierre),
      ),
    );
  }

  void _mostrarCobrosFuturos(DateTime fecha, List<Map<String, dynamic>> cobros) {
    final String fechaStr = DateFormat('dd/MM/yyyy').format(fecha);
    final double total = cobros.fold(
      0.0,
      (sum, item) => sum + ((item['monto'] ?? 0) as num).toDouble(),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Cobros proyectados • $fechaStr',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${cobros.length} ${cobros.length == 1 ? 'cliente' : 'clientes'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: cobros.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final item = cobros[idx];
                  return Card(
                    elevation: 0,
                    color: AppColors.backgroundLight,
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF2563EB),
                        child: Icon(Icons.event_note_rounded,
                            color: Colors.white, size: 18),
                      ),
                      title: Text(
                        item['nombre'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${item['frecuencia']} • ${item['cuotaTexto']}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Text(
                        _currencyFormat.format(item['monto'] ?? 0),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TOTAL A COBRAR ESE DÍA',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  _currencyFormat.format(total),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int diasEnMes =
        DateTime(_mesVisible.year, _mesVisible.month + 1, 0).day;
    final int primerDiaSemana = _mesVisible.weekday % 7;
    final bool esPantallaAncha = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Calendario e Historial',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Consulta cierres pasados y cobros futuros programados',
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _mesVisible = DateTime(_mesVisible.year,
                                      _mesVisible.month - 1, 1);
                                });
                              },
                              icon: const Icon(Icons.chevron_left_rounded),
                            ),
                            Text(
                              '${_nombresMeses[_mesVisible.month - 1]} ${_mesVisible.year}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _mesVisible = DateTime(_mesVisible.year,
                                      _mesVisible.month + 1, 1);
                                });
                              },
                              icon: const Icon(Icons.chevron_right_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Text('Dom', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Lun', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Mar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Mié', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Jue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Vie', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            Text('Sáb', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: primerDiaSemana + diasEnMes,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            childAspectRatio: esPantallaAncha ? 1.85 : 1.15,
                          ),
                          itemBuilder: (context, index) {
                            if (index < primerDiaSemana) {
                              return const SizedBox.shrink();
                            }
                            final int dia = index - primerDiaSemana + 1;
                            final fechaActual = DateTime(
                                _mesVisible.year, _mesVisible.month, dia);
                            final cierre =
                                _cartera.obtenerCierrePorFecha(fechaActual);
                            final bool tieneCierre = cierre != null;

                            final hoy = DateTime.now();
                            final bool esHoy = hoy.year == fechaActual.year &&
                                hoy.month == fechaActual.month &&
                                hoy.day == fechaActual.day;

                            final cobrosFuturos = tieneCierre
                                ? <Map<String, dynamic>>[]
                                : _cartera
                                    .obtenerCobrosProgramadosPorFecha(fechaActual);
                            final bool tieneFuturos = cobrosFuturos.isNotEmpty;

                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                if (tieneCierre) {
                                  _abrirDetalleDia(cierre);
                                } else if (tieneFuturos) {
                                  _mostrarCobrosFuturos(
                                      fechaActual, cobrosFuturos);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Sin cierres ni cobros programados el ${DateFormat('dd/MM/yyyy').format(fechaActual)}',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: tieneCierre
                                      ? AppColors.primaryEmerald
                                      : (tieneFuturos
                                          ? const Color(0xFF2563EB)
                                              .withValues(alpha: 0.12)
                                          : (esHoy
                                              ? AppColors.darkNavy
                                                  .withValues(alpha: 0.08)
                                              : AppColors.backgroundLight
                                                  .withValues(alpha: 0.6))),
                                  borderRadius: BorderRadius.circular(10),
                                  border: tieneFuturos && !tieneCierre
                                      ? Border.all(
                                          color: const Color(0xFF2563EB),
                                          width: 1.2)
                                      : (esHoy && !tieneCierre
                                          ? Border.all(
                                              color: AppColors.darkNavy,
                                              width: 1.5)
                                          : null),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$dia',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: tieneCierre
                                            ? Colors.white
                                            : (tieneFuturos
                                                ? const Color(0xFF1D4ED8)
                                                : AppColors.textPrimary),
                                      ),
                                    ),
                                    if (tieneCierre)
                                      Container(
                                        margin: const EdgeInsets.only(top: 2),
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    else if (tieneFuturos)
                                      Container(
                                        margin: const EdgeInsets.only(top: 2),
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF2563EB),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryEmerald,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'Día cerrado (archivado)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.15),
                                    border: Border.all(
                                        color: const Color(0xFF2563EB)),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'Cobros futuros proyectados',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Cierres Diarios Archivados',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _cartera.historialCierres.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final cierre = _cartera.historialCierres[index];
                    final String fechaTexto = (cierre['fechaLegible'] ??
                            cierre['fechaClave'] ??
                            'Sin fecha')
                        .toString();
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => _abrirDetalleDia(cierre),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.darkNavy,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.event_available_rounded,
                            color: AppColors.primaryEmerald,
                          ),
                        ),
                        title: Text(
                          'Cierre del $fechaTexto',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Cerrado a las ${cierre['horaCierre'] ?? ''} • ${cierre['motivo'] ?? ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _currencyFormat
                                  .format(cierre['totalCobrado'] ?? 0),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.primaryEmerald,
                              ),
                            ),
                            const Text(
                              'Ver detalle >',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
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
        ),
      ),
    );
  }
}

class DetalleDiaHistorialScreen extends StatelessWidget {
  final Map cierre;
  const DetalleDiaHistorialScreen({super.key, required this.cierre});

  @override
  Widget build(BuildContext context) {
    final currencyFormat =
        NumberFormat.currency(symbol: 'C\$ ', decimalDigits: 2);

    final List movimientos = (cierre['movimientos'] as List?) ??
        (cierre['cobros'] as List?) ??
        (cierre['detalles'] as List?) ??
        [];

    final String fechaTitulo = (cierre['fechaLegible'] ??
            cierre['fechaClave'] ??
            'Cierre Diario')
        .toString();

    double sumaMovimientosCobrados = 0.0;
    for (final m in movimientos) {
      final bool pagado = m['pagado'] == true || m['estado'] == 'pagado';
      if (pagado) {
        final double monto =
            ((m['monto'] ?? 0) as num).toDouble();
        sumaMovimientosCobrados += monto;
      }
    }

    final double totalMostrado = movimientos.isNotEmpty
        ? sumaMovimientosCobrados
        : ((cierre['totalCobrado'] ?? 0) as num).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Reporte del $fechaTitulo',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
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
                                Text(
                                  'JORNADA CERRADA • ${cierre['horaCierre'] ?? ''}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryEmerald
                                        .withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'Archivado',
                                    style: TextStyle(
                                      color: AppColors.statusSuccess,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Total Recaudado en el Día',
                              style: TextStyle(
                                  color: Colors.white60, fontSize: 12),
                            ),
                            Text(
                              currencyFormat.format(totalMostrado),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Divider(color: Colors.white12, height: 1),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'No cobrado / Pendiente',
                                      style: TextStyle(
                                          color: Colors.white60, fontSize: 12),
                                    ),
                                    Text(
                                      currencyFormat.format(
                                          cierre['totalPendiente'] ?? 0),
                                      style: const TextStyle(
                                        color: Color(0xFFFCA5A5),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text(
                                      'Capital en la calle ese día',
                                      style: TextStyle(
                                          color: Colors.white60, fontSize: 12),
                                    ),
                                    Text(
                                      currencyFormat.format(
                                          cierre['capitalActivo'] ?? 0),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Detalle de Cobros (${movimientos.length} registros)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (movimientos.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Center(
                              child: Text(
                                'No hay registros detallados guardados para este cierre.',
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
                          itemCount: movimientos.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final mov = movimientos[index];
                            final bool pagado = mov['pagado'] == true ||
                                mov['estado'] == 'pagado';
                            final String nombre = (mov['nombre'] ??
                                    mov['cliente'] ??
                                    'Cliente')
                                .toString();
                            final String frecuencia =
                                (mov['frecuencia'] ?? 'Cuota').toString();
                            final String cuotaNum =
                                (mov['cuotaNum'] ?? mov['cuota'] ?? '')
                                    .toString();
                            final double monto =
                                ((mov['monto'] ?? 0) as num).toDouble();

                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: pagado
                                      ? AppColors.statusSuccess
                                          .withValues(alpha: 0.14)
                                      : AppColors.statusDanger
                                          .withValues(alpha: 0.12),
                                  child: Icon(
                                    pagado
                                        ? Icons.check_circle_rounded
                                        : Icons.cancel_rounded,
                                    color: pagado
                                        ? AppColors.primaryEmerald
                                        : AppColors.statusDanger,
                                  ),
                                ),
                                title: Text(
                                  nombre,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  '$frecuencia • $cuotaNum',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      currencyFormat.format(monto),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      pagado ? 'Cobrado' : 'Sin cobro',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: pagado
                                            ? AppColors.primaryEmerald
                                            : AppColors.statusDanger,
                                      ),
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
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL SUMADO DEL DÍA',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        currencyFormat.format(totalMostrado),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryEmerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}