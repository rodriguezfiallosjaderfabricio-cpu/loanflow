import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';
import 'login_screen.dart';

class PerfilScreen extends StatefulWidget {
  final String userRole;
  const PerfilScreen({super.key, required this.userRole});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  final _cartera = CarteraService();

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

  Future<void> _seleccionarHoraCierre() async {
    final seleccionada = await showTimePicker(
      context: context,
      initialTime: _cartera.horaCierreProgramada,
    );
    if (seleccionada != null) {
      _cartera.actualizarHoraCierre(seleccionada);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cierre automático programado a las ${seleccionada.format(context)}',
            ),
            backgroundColor: AppColors.primaryEmerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _confirmarCierreManual() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cerrar sistema de cobros hoy?'),
        content: const Text(
          'Se archivarán todos los cobros cobrados y pendientes de hoy en el Historial y se bloquearán nuevos cobros hasta reabrir jornada.',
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
            onPressed: () {
              Navigator.pop(ctx);
              _cartera.ejecutarCierreDelDia(
                motivo: 'Cierre manual por Administrador',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Jornada cerrada y enviada al Historial'),
                  backgroundColor: AppColors.darkNavy,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Cerrar Día Ahora'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esAdmin = widget.userRole == 'Administrador';
    final colaboradores = _cartera.colaboradores;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Perfil y Control de Jornada',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.darkNavy,
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppColors.primaryEmerald,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                           _cartera.nombreUsuario.isNotEmpty
    ? _cartera.nombreUsuario
    : (esAdmin ? 'Cuenta Principal' : 'Cuenta de Cobrador'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Rol activo: ${widget.userRole}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.primaryEmerald,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Text(
                            'Moneda base: Córdoba Nicaragüense (C\$)',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (esAdmin) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Cierre Diario del Sistema',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _cartera.sistemaCerrado
                                  ? AppColors.statusDanger.withValues(alpha: 0.12)
                                  : AppColors.statusSuccess
                                      .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _cartera.sistemaCerrado
                                  ? 'Cerrado (${_cartera.horaCierreReal ?? ""})'
                                  : 'Jornada Abierta',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _cartera.sistemaCerrado
                                    ? AppColors.statusDanger
                                    : AppColors.primaryEmerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule_rounded,
                            color: AppColors.darkNavy),
                        title: const Text('Hora límite de cierre automático'),
                        subtitle: Text(
                          'Programado: ${_cartera.horaCierreProgramada.format(context)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: OutlinedButton(
                          onPressed: _seleccionarHoraCierre,
                          child: const Text('Cambiar Hora'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (!_cartera.sistemaCerrado)
                        FilledButton.icon(
                          onPressed: _confirmarCierreManual,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.darkNavy,
                            minimumSize: const Size(double.infinity, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.lock_clock_rounded),
                          label: const Text('Cerrar Sistema de Cobros Hoy'),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: () => _cartera.reabrirJornada(),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.lock_open_rounded),
                          label: const Text('Reabrir Jornada de Cobros'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Colaboradores Registrados',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Los cobradores que se registren en la app aparecerán aquí automáticamente para que apruebes o bloquees su acceso.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (colaboradores.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 24, horizontal: 16),
                    child: Column(
                      children: [
                        Icon(
                          Icons.group_outlined,
                          size: 36,
                          color: AppColors.textSecondary.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Aún no hay colaboradores registrados',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Cuando un cobrador cree su cuenta desde la pantalla de inicio, aparecerá aquí automáticamente.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: colaboradores.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final colab = colaboradores[index];
                    final bool activo = colab['activo'] == true;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: activo
                              ? AppColors.primaryEmerald.withValues(alpha: 0.12)
                              : Colors.grey.withValues(alpha: 0.15),
                          child: Icon(
                            Icons.badge_outlined,
                            color: activo
                                ? AppColors.primaryEmerald
                                : AppColors.textSecondary,
                          ),
                        ),
                        title: Text(
                          colab['nombre'] ?? 'Colaborador',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${colab['usuario']} • ${activo ? "Acceso habilitado" : "Pendiente / Bloqueado"}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Switch(
                          value: activo,
                          activeThumbColor: AppColors.primaryEmerald,
                          onChanged: (val) =>
                              _cartera.cambiarEstadoColaborador(colab['id'], val),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 24),
            ],
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.statusDanger,
                side: const BorderSide(color: AppColors.statusDanger),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Cerrar Sesión'),
            ),
          ],
        ),
      ),
    );
  }
}