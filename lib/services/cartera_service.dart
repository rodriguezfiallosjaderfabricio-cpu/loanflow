import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CarteraService extends ChangeNotifier {
  static final CarteraService _instance = CarteraService._internal();
  factory CarteraService() => _instance;

  static const String baseUrl =
      'https://2ml73fguse1phikzujrrlcv6.5.222.119.202.sslip.io';
  static const int maxUsuariosRegistro = 2;

  CarteraService._internal() {
    cargarSesion().then((_) => cargarTodoDesdeServidor());
    _iniciarVigilanciaCierre();
  }

  // Sesión persistente
  int? usuarioId;
  String nombreUsuario = '';
  String correoUsuario = '';
  String rolUsuario = '';
  bool get tieneSesionActiva => rolUsuario.isNotEmpty;

  // Control de registro
  bool registroHabilitado = false;
  int totalUsuariosRegistrados = 0;

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (usuarioId != null) {
      headers['X-User-Id'] = usuarioId.toString();
    }
    return headers;
  }

  Future<void> cargarSesion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      usuarioId = prefs.getInt('lf_user_id');
      nombreUsuario = prefs.getString('lf_nombre') ?? '';
      correoUsuario = prefs.getString('lf_correo') ?? '';
      rolUsuario = prefs.getString('lf_rol') ?? '';
      notifyListeners();
    } catch (_) {}
  }

  Future<void> guardarSesion({
    int? id,
    required String nombre,
    required String rol,
    required String correo,
  }) async {
    if (id != null) {
      usuarioId = id;
    }
    nombreUsuario = nombre;
    rolUsuario = rol;
    correoUsuario = correo;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (usuarioId != null) {
        await prefs.setInt('lf_user_id', usuarioId!);
      }
      await prefs.setString('lf_nombre', nombre);
      await prefs.setString('lf_rol', rol);
      await prefs.setString('lf_correo', correo);
    } catch (_) {}
  }

  Future<void> cerrarSesion() async {
    usuarioId = null;
    nombreUsuario = '';
    rolUsuario = '';
    correoUsuario = '';
    sistemaCerrado = false;
    horaCierreReal = null;
    clientes = [];
    cobrosHoy = [];
    historialCierres = [];
    colaboradores = [];
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('lf_user_id');
      await prefs.remove('lf_nombre');
      await prefs.remove('lf_rol');
      await prefs.remove('lf_correo');
    } catch (_) {}
  }

  bool sistemaCerrado = false;
  TimeOfDay horaCierreProgramada = const TimeOfDay(hour: 21, minute: 30);
  String? horaCierreReal;
  Timer? _timerCierre;

  List<dynamic> clientes = [];
  List<dynamic> cobrosHoy = [];
  List<dynamic> historialCierres = [];
  List<dynamic> colaboradores = [];

  Uri _uriEstadoCompleto() {
    if (usuarioId != null) {
      return Uri.parse('$baseUrl/estado-completo?usuario_id=$usuarioId');
    }
    return Uri.parse('$baseUrl/estado-completo');
  }

  Future<void> cargarTodoDesdeServidor() async {
    try {
      final resp = await http.get(
        _uriEstadoCompleto(),
        headers: _headers(jsonBody: false),
      );
      if (resp.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;

        final config = (data['config'] as Map<String, dynamic>?) ?? {};
        sistemaCerrado = config['sistemaCerrado'] == true;
        horaCierreReal = config['horaCierreReal']?.toString();

        final horaStr = (config['horaCierre'] ?? '21:30').toString();
        final partes = horaStr.split(':');
        if (partes.length == 2) {
          horaCierreProgramada = TimeOfDay(
            hour: int.tryParse(partes[0]) ?? 21,
            minute: int.tryParse(partes[1]) ?? 30,
          );
        }

        clientes = List<dynamic>.from((data['clientes'] as List?) ?? []);
        cobrosHoy = List<dynamic>.from((data['cobrosHoy'] as List?) ?? []);
        historialCierres =
            List<dynamic>.from((data['historialCierres'] as List?) ?? []);
        colaboradores =
            List<dynamic>.from((data['colaboradores'] as List?) ?? []);

        if (data.containsKey('totalUsuarios')) {
          totalUsuariosRegistrados =
              ((data['totalUsuarios'] ?? 0) as num).toInt();
        } else {
          totalUsuariosRegistrados = colaboradores.length;
        }

        if (data.containsKey('registroHabilitado')) {
          registroHabilitado = data['registroHabilitado'] == true;
        } else {
          registroHabilitado = totalUsuariosRegistrados < maxUsuariosRegistro;
        }

        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error conectando con LoanFlow API: $e');
    }
  }

  Future<bool> verificarRegistroHabilitado() async {
    try {
      final resp = await http.get(
        _uriEstadoCompleto(),
        headers: _headers(jsonBody: false),
      );
      if (resp.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        final List<dynamic> cols =
            List<dynamic>.from((data['colaboradores'] as List?) ?? []);
        final int total = data.containsKey('totalUsuarios')
            ? ((data['totalUsuarios'] ?? 0) as num).toInt()
            : cols.length;
        totalUsuariosRegistrados = total;

        final bool habilitado = data.containsKey('registroHabilitado')
            ? data['registroHabilitado'] == true
            : total < maxUsuariosRegistro;

        registroHabilitado = habilitado;
        notifyListeners();
        return habilitado;
      }
    } catch (_) {}
    registroHabilitado = false;
    notifyListeners();
    return false;
  }

  Future<Map<String, dynamic>> registrarUsuario({
    required String nombre,
    required String correo,
    required String password,
  }) async {
    try {
      final resp = await http.post(
        Uri.parse('$baseUrl/auth/registro'),
        headers: _headers(),
        body: jsonEncode({
          'nombre': nombre,
          'correo': correo,
          'password': password,
        }),
      );
      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      if (resp.statusCode == 200) {
        await cargarTodoDesdeServidor();
        return {'ok': true, ...data};
      }
      return {
        'ok': false,
        'mensaje': data['detail'] ?? 'Error al registrar cuenta',
      };
    } catch (_) {
      return {'ok': false, 'mensaje': 'No se pudo conectar con el servidor'};
    }
  }

  Future<Map<String, dynamic>> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    try {
      final resp = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: _headers(),
        body: jsonEncode({
          'correo': correo,
          'password': password,
        }),
      );
      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      if (resp.statusCode == 200) {
        final dynamic rawId = data['id'];
        final int? parsedId = rawId is int
            ? rawId
            : (rawId != null ? int.tryParse(rawId.toString()) : null);
        await guardarSesion(
          id: parsedId,
          nombre: (data['nombre'] ?? '').toString(),
          rol: (data['rol'] ?? '').toString(),
          correo: (data['correo'] ?? correo).toString(),
        );
        await cargarTodoDesdeServidor();
        return {'ok': true, ...data};
      }
      return {
        'ok': false,
        'mensaje': data['detail'] ?? 'Credenciales incorrectas',
      };
    } catch (_) {
      return {'ok': false, 'mensaje': 'No se pudo conectar con el servidor'};
    }
  }

  Future<void> cambiarEstadoColaborador(int id, bool activo) async {
    try {
      await http.put(
        Uri.parse('$baseUrl/colaboradores/$id/estado'),
        headers: _headers(),
        body: jsonEncode({'activo': activo}),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  void _iniciarVigilanciaCierre() {
    _timerCierre?.cancel();
    _timerCierre = Timer.periodic(const Duration(seconds: 20), (_) {
      if (sistemaCerrado || !tieneSesionActiva) return;
      final ahora = DateTime.now();
      final limiteHoy = DateTime(
        ahora.year,
        ahora.month,
        ahora.day,
        horaCierreProgramada.hour,
        horaCierreProgramada.minute,
      );
      if (ahora.isAfter(limiteHoy) || ahora.isAtSameMomentAs(limiteHoy)) {
        ejecutarCierreDelDia(motivo: 'Cierre automático programado');
      }
    });
  }

  Future<void> actualizarHoraCierre(TimeOfDay nuevaHora) async {
    horaCierreProgramada = nuevaHora;
    notifyListeners();
    final horaFormateada =
        '${nuevaHora.hour.toString().padLeft(2, '0')}:${nuevaHora.minute.toString().padLeft(2, '0')}';
    try {
      await http.put(
        Uri.parse('$baseUrl/configuracion'),
        headers: _headers(),
        body: jsonEncode({'horaCierre': horaFormateada}),
      );
    } catch (_) {}
  }

  Future<void> reabrirJornada() async {
    sistemaCerrado = false;
    horaCierreReal = null;
    notifyListeners();
    try {
      await http.put(
        Uri.parse('$baseUrl/configuracion'),
        headers: _headers(),
        body: jsonEncode({'sistemaCerrado': false}),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> ejecutarCierreDelDia(
      {String motivo = 'Cierre manual por Administrador'}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/cierres'),
        headers: _headers(),
        body: jsonEncode({
          'motivo': motivo,
          if (usuarioId != null) 'usuarioId': usuarioId,
        }),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Map<String, dynamic>? obtenerCierrePorFecha(DateTime fecha) {
    final clave = DateFormat('yyyy-MM-dd').format(fecha);
    for (final item in historialCierres) {
      if (item is Map && item['fechaClave'] == clave) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  int _intervaloDiasFrecuencia(String frecuencia) {
    final f = frecuencia.toLowerCase();
    if (f.contains('diario')) return 1;
    if (f.contains('semanal')) return 7;
    if (f.contains('quincenal')) return 15;
    if (f.contains('mensual')) return 30;
    final match = RegExp(r'(\d+)').firstMatch(f);
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 7;
    }
    return 7;
  }

  DateTime _normalizarFecha(DateTime fecha) {
    return DateTime(fecha.year, fecha.month, fecha.day);
  }

  List<Map<String, dynamic>> obtenerCobrosProgramadosPorFecha(DateTime fecha) {
    final fechaObjetivo = _normalizarFecha(fecha);
    final List<Map<String, dynamic>> resultado = [];

    for (final rawCliente in clientes) {
      if (rawCliente is! Map) continue;
      final c = Map<String, dynamic>.from(rawCliente);

      final double montoActivo = ((c['montoActivo'] ?? 0) as num).toDouble();
      final double interes = ((c['interes'] ?? 0) as num).toDouble();
      final int cuotasTotales = ((c['cuotasTotales'] ?? 0) as num).toInt();
      final int cuotasPagadas = ((c['cuotasPagadas'] ?? 0) as num).toInt();

      if (montoActivo <= 0 ||
          cuotasTotales <= 0 ||
          cuotasPagadas >= cuotasTotales) {
        continue;
      }

      final String frecuencia = (c['frecuencia'] ?? 'Semanal').toString();
      final int intervalo = _intervaloDiasFrecuencia(frecuencia);
      final double totalPagar = montoActivo * (1 + (interes / 100));
      final double valorCuota = totalPagar / cuotasTotales;

      final dynamic rawProximo = c['fechaProximoCobro'] ??
          c['fecha_proximo_cobro'] ??
          c['proximaFechaPago'] ??
          c['proxima_fecha_pago'];
      final DateTime? fechaProximo =
          rawProximo != null ? DateTime.tryParse(rawProximo.toString()) : null;

      if (fechaProximo != null) {
        final DateTime proximoNormalizado = _normalizarFecha(fechaProximo);
        for (int numCuota = cuotasPagadas + 1;
            numCuota <= cuotasTotales;
            numCuota++) {
          final int pasos = numCuota - (cuotasPagadas + 1);
          final DateTime fechaCuota =
              proximoNormalizado.add(Duration(days: intervalo * pasos));
          if (_normalizarFecha(fechaCuota) == fechaObjetivo) {
            resultado.add({
              'nombre': (c['nombre'] ?? 'Cliente').toString(),
              'frecuencia': frecuencia,
              'cuotaTexto': 'Cuota #\$numCuota/\$cuotasTotales',
              'monto': valorCuota,
            });
          }
        }
        continue;
      }

      final dynamic rawFecha = c['fechaInicio'] ??
          c['fechaDesembolso'] ??
          c['fecha_inicio'] ??
          c['created_at'];
      final DateTime? fechaBase =
          rawFecha != null ? DateTime.tryParse(rawFecha.toString()) : null;
      if (fechaBase == null) continue;

      final DateTime baseNormalizada = _normalizarFecha(fechaBase);
      for (int numCuota = cuotasPagadas + 1;
          numCuota <= cuotasTotales;
          numCuota++) {
        final DateTime fechaCuota =
            baseNormalizada.add(Duration(days: intervalo * numCuota));
        if (_normalizarFecha(fechaCuota) == fechaObjetivo) {
          resultado.add({
            'nombre': (c['nombre'] ?? 'Cliente').toString(),
            'frecuencia': frecuencia,
            'cuotaTexto': 'Cuota #\$numCuota/\$cuotasTotales',
            'monto': valorCuota,
          });
        }
      }
    }

    return resultado;
  }

  double get capitalEnCalle {
    double total = 0.0;
    for (final c in clientes) {
      if (c is Map && c['montoActivo'] != null) {
        total += (c['montoActivo'] as num).toDouble();
      }
    }
    return total;
  }

  int get totalClientes => clientes.length;
  int get clientesAlDia =>
      clientes.where((c) => c is Map && c['estado'] == 'Al día').length;
  int get clientesEnMora =>
      clientes.where((c) => c is Map && c['estado'] == 'En mora').length;

  Future<void> agregarCliente({
    required String nombre,
    required String cedula,
    required String telefono,
    required String direccion,
  }) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/clientes'),
        headers: _headers(),
        body: jsonEncode({
          'nombre': nombre,
          'cedula': cedula,
          'telefono': telefono,
          'direccion': direccion,
          if (usuarioId != null) 'usuarioId': usuarioId,
        }),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> registrarNuevoPrestamo({
    required String nombreCliente,
    required double monto,
    required double interes,
    required String frecuencia,
    required int numeroCuotas,
    int cuotasPagadas = 0,
    DateTime? fechaProximoCobro,
  }) async {
    final cliente = clientes.firstWhere(
      (c) => c is Map && c['nombre'] == nombreCliente,
      orElse: () => {'id': 0},
    );
    final DateTime fechaCobro = _normalizarFecha(
      fechaProximoCobro ?? DateTime.now(),
    );
    final String fechaIso = DateFormat('yyyy-MM-dd').format(fechaCobro);

    try {
      await http.post(
        Uri.parse('$baseUrl/prestamos'),
        headers: _headers(),
        body: jsonEncode({
          'clienteId': cliente['id'] ?? 0,
          'nombreCliente': nombreCliente,
          'monto': monto,
          'interes': interes,
          'frecuencia': frecuencia,
          'numeroCuotas': numeroCuotas,
          'cuotasPagadas': cuotasPagadas,
          'fechaProximoCobro': fechaIso,
          'fecha_proximo_cobro': fechaIso,
          if (usuarioId != null) 'usuarioId': usuarioId,
        }),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> registrarCobroHoy(
    int index, {
    double? montoPersonalizado,
  }) async {
    if (sistemaCerrado || index < 0 || index >= cobrosHoy.length) return;
    final cobroId = cobrosHoy[index]['id'];
    if (cobroId == null) return;
    try {
      await http.post(
        Uri.parse('$baseUrl/cobros/$cobroId/pagar'),
        headers: _headers(),
        body: jsonEncode(
          montoPersonalizado != null && montoPersonalizado > 0
              ? {'monto': montoPersonalizado}
              : {},
        ),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> revertirCobroHoy(int index) async {
    if (sistemaCerrado || index < 0 || index >= cobrosHoy.length) return;
    final cobroId = cobrosHoy[index]['id'];
    if (cobroId == null) return;
    try {
      await http.post(
        Uri.parse('$baseUrl/cobros/$cobroId/revertir'),
        headers: _headers(jsonBody: false),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> registrarAbonoCliente(Map cliente) async {
    if (sistemaCerrado) return;
    final clienteId = cliente['id'];
    if (clienteId == null) return;
    try {
      await http.post(
        Uri.parse('$baseUrl/clientes/$clienteId/abonar'),
        headers: _headers(jsonBody: false),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> editarClienteCompleto({
    required Map cliente,
    required String nombre,
    required String cedula,
    required String telefono,
    required String direccion,
    required String estado,
    required String frecuencia,
    required double montoActivo,
    required double interes,
    required int cuotasTotales,
    required int cuotasPagadas,
    dynamic fotoBytes,
  }) async {
    final clienteId = cliente['id'];
    if (clienteId == null) return;

    try {
      await http.put(
        Uri.parse('$baseUrl/clientes/$clienteId'),
        headers: _headers(),
        body: jsonEncode({
          'nombre': nombre,
          'cedula': cedula,
          'telefono': telefono,
          'direccion': direccion,
          'estado': estado,
          'frecuencia': frecuencia,
          'montoActivo': montoActivo,
          'interes': interes,
          'cuotasTotales': cuotasTotales,
          'cuotasPagadas': cuotasPagadas,
        }),
      );

      if (fotoBytes != null && fotoBytes is Uint8List) {
        cliente['fotoBytes'] = fotoBytes;
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/clientes/$clienteId/foto'),
        );
        if (usuarioId != null) {
          request.headers['X-User-Id'] = usuarioId.toString();
        }
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            fotoBytes,
            filename: 'perfil_\$clienteId.jpg',
          ),
        );
        await request.send();
      }

      await cargarTodoDesdeServidor();
    } catch (_) {}
  }

  Future<void> eliminarCliente(int clienteId) async {
    try {
      await http.delete(
        Uri.parse('$baseUrl/clientes/$clienteId'),
        headers: _headers(jsonBody: false),
      );
      await cargarTodoDesdeServidor();
    } catch (_) {}
  }
}