import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../main.dart';
import '../services/cartera_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _cartera = CarteraService();
  final _nombreController = TextEditingController();
  final _userController = TextEditingController();
  final _passController = TextEditingController();

  bool _esRegistro = false;
  bool _registroHabilitado = false;
  bool _cargando = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _esRegistro = false;
    _cartera.verificarRegistroHabilitado().then((habilitado) {
      if (!mounted) return;
      setState(() {
        _registroHabilitado = habilitado;
        if (!habilitado) {
          _esRegistro = false;
        }
      });
    });
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _enviarFormulario() async {
    final usuarioOCorreo = _userController.text.trim();
    final pass = _passController.text.trim();
    final nombre = _nombreController.text.trim();
    final bool modoRegistro = _registroHabilitado && _esRegistro;

    if (usuarioOCorreo.isEmpty || pass.isEmpty || (modoRegistro && nombre.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor completa todos los campos'),
          backgroundColor: AppColors.statusDanger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _cargando = true);

    if (modoRegistro) {
      final res = await _cartera.registrarUsuario(
        nombre: nombre,
        correo: usuarioOCorreo,
        password: pass,
      );
      if (!mounted) return;
      setState(() => _cargando = false);

      if (res['ok'] == true) {
        final String rol = (res['rol'] ?? 'Administrador').toString();
        final bool activo = res['activo'] == true;

        if (activo) {
          await _cartera.guardarSesion(
            nombre: (res['nombre'] ?? nombre).toString(),
            rol: rol,
            correo: (res['correo'] ?? usuarioOCorreo).toString(),
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cuenta creada como $rol'),
              backgroundColor: AppColors.primaryEmerald,
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => MainLayout(userRole: rol)),
          );
        } else {
          final habilitado = await _cartera.verificarRegistroHabilitado();
          if (!mounted) return;
          setState(() {
            _registroHabilitado = habilitado;
            _esRegistro = false;
            _passController.clear();
          });
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Registro Enviado'),
              content: const Text(
                'Tu cuenta fue creada. El Administrador debe aprobar tu acceso desde su perfil antes de que puedas iniciar sesión.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Entendido'),
                ),
              ],
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((res['mensaje'] ?? 'Error al registrar').toString()),
            backgroundColor: AppColors.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      final res = await _cartera.iniciarSesion(
        correo: usuarioOCorreo,
        password: pass,
      );
      if (!mounted) return;
      setState(() => _cargando = false);

      if (res['ok'] == true) {
        final String rol = (res['rol'] ?? 'Administrador').toString();
        final String nombreUsuario = (res['nombre'] ?? usuarioOCorreo).toString();
        final String correoUsuario = (res['correo'] ?? '').toString();

        await _cartera.guardarSesion(
          nombre: nombreUsuario,
          rol: rol,
          correo: correoUsuario,
        );
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => MainLayout(userRole: rol)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((res['mensaje'] ?? 'No se pudo iniciar sesión').toString()),
            backgroundColor: AppColors.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool mostrarRegistro = _registroHabilitado && _esRegistro;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.darkNavy,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: AppColors.primaryEmerald,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'LoanFlow',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Gestión de Microfinanzas y Cartera de Crédito',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_registroHabilitado) ...[
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                  value: false,
                                  label: Text('Iniciar Sesión'),
                                  icon: Icon(Icons.login_rounded, size: 18),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text('Registrarse'),
                                  icon: Icon(Icons.person_add_outlined, size: 18),
                                ),
                              ],
                              selected: {_esRegistro},
                              onSelectionChanged: (val) {
                                setState(() => _esRegistro = val.first);
                              },
                              style: ButtonStyle(
                                backgroundColor:
                                    WidgetStateProperty.resolveWith((states) {
                                  if (states.contains(WidgetState.selected)) {
                                    return AppColors.primaryEmerald
                                        .withValues(alpha: 0.15);
                                  }
                                  return Colors.transparent;
                                }),
                                foregroundColor:
                                    WidgetStateProperty.resolveWith((states) {
                                  if (states.contains(WidgetState.selected)) {
                                    return AppColors.primaryEmerald;
                                  }
                                  return AppColors.textSecondary;
                                }),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          if (mostrarRegistro) ...[
                            const Text(
                              'Nombre Completo',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _nombreController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Ej. Carlos Méndez',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            mostrarRegistro
                                ? 'Correo Electrónico'
                                : 'Correo o Nombre de Usuario',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _userController,
                            keyboardType: mostrarRegistro
                                ? TextInputType.emailAddress
                                : TextInputType.text,
                            decoration: InputDecoration(
                              hintText: mostrarRegistro
                                  ? 'ejemplo@loanflow.com'
                                  : 'Ej. Carlos Méndez o correo',
                              prefixIcon: Icon(
                                mostrarRegistro
                                    ? Icons.email_outlined
                                    : Icons.person_outline,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Contraseña',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _passController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () {
                                  setState(() =>
                                      _obscurePassword = !_obscurePassword);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: _cargando ? null : _enviarFormulario,
                            icon: _cargando
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(mostrarRegistro
                                    ? Icons.how_to_reg_rounded
                                    : Icons.login_rounded),
                            label: Text(mostrarRegistro
                                ? 'Crear Cuenta'
                                : 'Iniciar Sesión'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Control de acceso por roles • Administrador y Colaborador',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}