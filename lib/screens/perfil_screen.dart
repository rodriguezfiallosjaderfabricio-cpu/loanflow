import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../services/cartera_service.dart';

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
              _cartera.ejecutarCierreDelDia(motivo: 'Cierre manual');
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

  Widget _tarjetaPerfil() {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(18),
        leading: const CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.darkNavy,
          child: Icon(Icons.account_balance_wallet_rounded,
              color: AppColors.primaryEmerald, size: 28),
        ),
        title: Text(
          _cartera.nombreUsuario.isNotEmpty
              ? _cartera.nombreUsuario
              : 'Mi cuenta',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(
          'Rol activo: ${widget.userRole}\nMoneda base: Córdoba Nicaragüense (C\$)',
          style:
              const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ),
    );
  }

  Widget _tarjetaCierre() {
    final cerrado = _cartera.sistemaCerrado;
    final color = cerrado ? AppColors.statusDanger : AppColors.primaryEmerald;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Mi Cierre Diario',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              cerrado
                  ? 'Cerrado (${_cartera.horaCierreReal ?? ""})'
                  : 'Jornada Abierta',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 8),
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
            if (!cerrado)
              FilledButton.icon(
                onPressed: _confirmarCierreManual,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.darkNavy,
                  minimumSize: const Size(double.infinity, 46),
                ),
                icon: const Icon(Icons.lock_clock_rounded),
                label: const Text('Cerrar Sistema de Cobros Hoy'),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _cartera.reabrirJornada(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Reabrir Jornada de Cobros'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _selectorSoporte() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Revisar cartera (solo lectura)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Elige un perfil y luego abre Inicio, Clientes o Historial.',
              style:
                  TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            if (_cartera.colaboradores.isEmpty)
              const Text('No hay perfiles para mostrar')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final perfil in _cartera.colaboradores)
                    ChoiceChip(
                      label: Text('${perfil['nombre']}'),
                      selected: _cartera.carteraObservada == perfil['id'],
                      onSelected: (_) => _cartera.verCartera(perfil['id']),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _seccionColaboradores() {
    final colaboradores = _cartera.colaboradores;
    return [
      const Text(
        'Colaboradores Registrados',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      const Text(
        'Aquí apruebas o bloqueas el acceso. Sus clientes y préstamos son privados.',
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      const SizedBox(height: 12),
      if (colaboradores.isEmpty)
        const Card(
          child: ListTile(
            leading: Icon(Icons.group_outlined),
            title: Text('Aún no hay colaboradores registrados'),
          ),
        ),
      for (final colab in colaboradores)
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.badge_outlined),
            title: Text(
              colab['nombre'] ?? 'Colaborador',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${colab['usuario']} • ${colab['activo'] == true ? "Acceso habilitado" : "Pendiente / Bloqueado"}',
              style: const TextStyle(fontSize: 12),
            ),
            value: colab['activo'] == true,
            activeThumbColor: AppColors.primaryEmerald,
            onChanged: (val) =>
                _cartera.cambiarEstadoColaborador(colab['id'], val),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final esAdmin = widget.userRole == 'Administrador';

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
            _tarjetaPerfil(),
            const SizedBox(height: 16),
            if (_cartera.esSoporte) _selectorSoporte() else _tarjetaCierre(),
            const SizedBox(height: 20),
            if (esAdmin || _cartera.esSoporte) ..._seccionColaboradores(),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              // main.dart regresa al login al detectar que no hay sesión
              onPressed: () => _cartera.cerrarSesion(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.statusDanger,
                side: const BorderSide(color: AppColors.statusDanger),
                minimumSize: const Size(double.infinity, 48),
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