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

  /// Asignar en MaterialApp para mostrar los errores en pantalla:
  /// scaffoldMessengerKey: CarteraService.messengerKey
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  // Se conservan por si alguna pantalla los usa
  static const int maxUsuariosRegistro = 2;
  int totalUsuariosRegistrados = 0;

  CarteraService._internal() {
    cargarSesion().then((_) => cargarTodoDesdeServidor());
    _iniciarVigilanciaCierre();
  }

  // Sesión persistente
  String? _token;
  int? usuarioId;
  String nombreUsuario = '';
  String correoUsuario = '';
  String rolUsuario = '';
  bool get tieneSesionActiva => _token != null && rolUsuario.isNotEmpty;
  bool get esSoporte => rolUsuario == 'Soporte';

  /// Solo para soporte: cartera que se está revisando.
  int? carteraObservada;

  // Control de registro
  bool registroHabilitado = false;

  Map<String, String> _headers({bool jsonBody = true}) {
    return {
      if (jsonBody) 'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
  }

  void _mostrarError(String mensaje) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  String _detalle(List<int> bytes, String porDefecto) {
    try {
      final data = jsonDecode(utf8.decode(bytes));
      if (data is Map && data['detail'] is String) return data['detail'];
    } catch (_) {}
    return porDefecto;
  }

  /// Revisa la respuesta. Devuelve true si la operación salió bien.
  Future<bool> _revisar(int status, List<int> bytes) async {
    if (status >= 200 && status < 300) return true;
    if (status == 401) {
      await cerrarSesion();
      _mostrarError('Tu sesión venció. Inicia sesión de nuevo.');
    } else {
      _mostrarError(_detalle(bytes, 'Error del servidor ($status)'));
    }
    return false;
  }

  /// Ejecuta una operación y luego recarga los datos.
  Future<bool> _enviar(Future<http.Response> Function() peticion) async {
    try {
      final resp = await peticion();
      final ok = await _revisar(resp.statusCode, resp.bodyBytes);
      if (ok) await cargarTodoDesdeServidor();
      return ok;
    } catch (e) {
      debugPrint('Error conectando con LoanFlow API: $e');
      _mostrarError('No se pudo conectar con el servidor');
      return false;
    }
  }

  Future<void> cargarSesion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('lf_token');
      // Las sesiones antiguas no tienen token: hay que iniciar sesión otra vez
      if (_token != null) {
        usuarioId = prefs.getInt('lf_user_id');
        nombreUsuario = prefs.getString('lf_nombre') ?? '';
        correoUsuario = prefs.getString('lf_correo') ?? '';
        rolUsuario = prefs.getString('lf_rol') ?? '';
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> guardarSesion({
    int? id,
    String? token,
    required String nombre,
    required String rol,
    required String correo,
  }) async {
    if (id != null) usuarioId = id;
    if (token != null) _token = token;
    nombreUsuario = nombre;
    rolUsuario = rol;
    correoUsuario = correo;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (usuarioId != null) await prefs.setInt('lf_user_id', usuarioId!);
      if (_token != null) await prefs.setString('lf_token', _token!);
      await prefs.setString('lf_nombre', nombre);
      await prefs.setString('lf_rol', rol);
      await prefs.setString('lf_correo', correo);
    } catch (_) {}
  }

  void _limpiarDatos() {
    sistemaCerrado = false;
    horaCierreReal = null;
    clientes = [];
    cobrosHoy = [];
    historialCierres = [];
    colaboradores = [];
  }

  Future<void> cerrarSesion() async {
    _token = null;
    usuarioId = null;
    carteraObservada = null;
    nombreUsuario = '';
    rolUsuario = '';
    correoUsuario = '';
    _limpiarDatos();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final clave in [
        'lf_token',
        'lf_user_id',
        'lf_nombre',
        'lf_rol',
        'lf_correo'
      ]) {
        await prefs.remove(clave);
      }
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
    final filtro =
        carteraObservada != null ? '?usuario_id=$carteraObservada' : '';
    return Uri.parse('$baseUrl/estado-completo$filtro');
  }

  /// Solo soporte: cambia la cartera que se muestra (null = ninguna).
  Future<void> verCartera(int? id) async {
    if (!esSoporte) return;
    carteraObservada = id;
    _limpiarDatos();
    notifyListeners();
    await cargarTodoDesdeServidor();
  }

  Future<void> cargarTodoDesdeServidor() async {
    if (_token == null) {
      await verificarRegistroHabilitado();
      return;
    }
    try {
      final resp = await http.get(
        _uriEstadoCompleto(),
        headers: _headers(jsonBody: false),
      );
      if (!await _revisar(resp.statusCode, resp.bodyBytes)) return;

      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;

      final config = (data['config'] as Map<String, dynamic>?) ?? {};
      sistemaCerrado = config['sistemaCerrado'] == true;
      horaCierreReal = config['horaCierreReal']?.toString();

      final partes = (config['horaCierre'] ?? '21:30').toString().split(':');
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
      totalUsuariosRegistrados = colaboradores.length;
      notifyListeners();
    } catch (e) {
      debugPrint('Error conectando con LoanFlow API: $e');
      _mostrarError('No se pudo conectar con el servidor');
    }
  }

  Future<bool> verificarRegistroHabilitado() async {
    var habilitado = false;
    try {
      final resp =
          await http.get(Uri.parse('$baseUrl/auth/registro-habilitado'));
      if (resp.statusCode == 200) {
        habilitado = jsonDecode(resp.body)['registroHabilitado'] == true;
      }
    } catch (_) {}
    registroHabilitado = habilitado;
    notifyListeners();
    return habilitado;
  }

  Future<Map<String, dynamic>> registrarUsuario({
    required String nombre,
    required String correo,
    required String password,
  }) async {
    try {
      final resp = await http.post(
        Uri.parse('$baseUrl/auth/registro'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'nombre': nombre,
          'correo': correo,
          'password': password,
        }),
      );
      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      if (resp.statusCode == 200) {
        // El primer usuario (administrador) entra directamente
        if (data['token'] != null) await _abrirSesion(data, correo);
        await verificarRegistroHabilitado();
        return {'ok': true, ...data};
      }
      return {
        'ok': false,
        'mensaje': _detalle(resp.bodyBytes, 'Error al registrar cuenta'),
      };
    } catch (_) {
      return {'ok': false, 'mensaje': 'No se pudo conectar con el servidor'};
    }
  }

  Future<void> _abrirSesion(Map<String, dynamic> data, String correo) async {
    carteraObservada = null;
    await guardarSesion(
      id: int.tryParse(data['id'].toString()),
      token: data['token']?.toString(),
      nombre: (data['nombre'] ?? '').toString(),
      rol: (data['rol'] ?? '').toString(),
      correo: (data['correo'] ?? correo).toString(),
    );
    await cargarTodoDesdeServidor();
  }

  Future<Map<String, dynamic>> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    try {
      final resp = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'correo': correo, 'password': password}),
      );
      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      if (resp.statusCode == 200) {
        await _abrirSesion(data, correo);
        return {'ok': true, ...data};
      }
      return {
        'ok': false,
        'mensaje': _detalle(resp.bodyBytes, 'Credenciales incorrectas'),
      };
    } catch (_) {
      return {'ok': false, 'mensaje': 'No se pudo conectar con el servidor'};
    }
  }

  Future<void> cambiarEstadoColaborador(int id, bool activo) async {
    await _enviar(() => http.put(
          Uri.parse('$baseUrl/colaboradores/$id/estado'),
          headers: _headers(),
          body: jsonEncode({'activo': activo}),
        ));
  }

  void _iniciarVigilanciaCierre() {
    _timerCierre?.cancel();
    _timerCierre = Timer.periodic(const Duration(seconds: 20), (_) {
      if (sistemaCerrado || !tieneSesionActiva || esSoporte) return;
      final ahora = DateTime.now();
      final limiteHoy = DateTime(
        ahora.year,
        ahora.month,
        ahora.day,
        horaCierreProgramada.hour,
        horaCierreProgramada.minute,
      );
      if (!ahora.isBefore(limiteHoy)) {
        ejecutarCierreDelDia(motivo: 'Cierre automático programado');
      }
    });
  }

  Future<void> actualizarHoraCierre(TimeOfDay nuevaHora) async {
    horaCierreProgramada = nuevaHora;
    notifyListeners();
    final horaFormateada =
        '${nuevaHora.hour.toString().padLeft(2, '0')}:${nuevaHora.minute.toString().padLeft(2, '0')}';
    await _enviar(() => http.put(
          Uri.parse('$baseUrl/configuracion'),
          headers: _headers(),
          body: jsonEncode({'horaCierre': horaFormateada}),
        ));
  }

  Future<void> reabrirJornada() async {
    await _enviar(() => http.put(
          Uri.parse('$baseUrl/configuracion'),
          headers: _headers(),
          body: jsonEncode({'sistemaCerrado': false}),
        ));
  }

  Future<void> ejecutarCierreDelDia(
      {String motivo = 'Cierre manual por Administrador'}) async {
    await _enviar(() => http.post(
          Uri.parse('$baseUrl/cierres'),
          headers: _headers(),
          body: jsonEncode({'motivo': motivo}),
        ));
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
      final double valorCuota =
          montoActivo * (1 + (interes / 100)) / cuotasTotales;

      final dynamic rawProximo = c['fechaProximoCobro'] ??
          c['fecha_proximo_cobro'] ??
          c['proximaFechaPago'] ??
          c['proxima_fecha_pago'];
      final DateTime? fechaProximo =
          rawProximo != null ? DateTime.tryParse(rawProximo.toString()) : null;

      final dynamic rawFecha = c['fechaInicio'] ??
          c['fechaDesembolso'] ??
          c['fecha_inicio'] ??
          c['created_at'];
      final DateTime? fechaInicio =
          rawFecha != null ? DateTime.tryParse(rawFecha.toString()) : null;

      final base = fechaProximo ?? fechaInicio;
      if (base == null) continue;
      final baseNormalizada = _normalizarFecha(base);

      for (int numCuota = cuotasPagadas + 1;
          numCuota <= cuotasTotales;
          numCuota++) {
        final int pasos = fechaProximo != null
            ? numCuota - (cuotasPagadas + 1)
            : numCuota;
        final fechaCuota =
            baseNormalizada.add(Duration(days: intervalo * pasos));
        if (_normalizarFecha(fechaCuota) == fechaObjetivo) {
          resultado.add({
            'nombre': (c['nombre'] ?? 'Cliente').toString(),
            'frecuencia': frecuencia,
            'cuotaTexto': 'Cuota #$numCuota/$cuotasTotales',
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
    await _enviar(() => http.post(
          Uri.parse('$baseUrl/clientes'),
          headers: _headers(),
          body: jsonEncode({
            'nombre': nombre,
            'cedula': cedula,
            'telefono': telefono,
            'direccion': direccion,
          }),
        ));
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
    final String fechaIso = DateFormat('yyyy-MM-dd')
        .format(_normalizarFecha(fechaProximoCobro ?? DateTime.now()));

    await _enviar(() => http.post(
          Uri.parse('$baseUrl/prestamos'),
          headers: _headers(),
          body: jsonEncode({
            'clienteId': cliente['id'] ?? 0,
            'monto': monto,
            'interes': interes,
            'frecuencia': frecuencia,
            'numeroCuotas': numeroCuotas,
            'cuotasPagadas': cuotasPagadas,
            'fechaProximoCobro': fechaIso,
          }),
        ));
  }

  Future<void> registrarCobroHoy(
    int index, {
    double? montoPersonalizado,
  }) async {
    if (sistemaCerrado || index < 0 || index >= cobrosHoy.length) return;
    final cobroId = cobrosHoy[index]['id'];
    if (cobroId == null) return;
    await _enviar(() => http.post(
          Uri.parse('$baseUrl/cobros/$cobroId/pagar'),
          headers: _headers(),
          body: jsonEncode(
            montoPersonalizado != null && montoPersonalizado > 0
                ? {'monto': montoPersonalizado}
                : {},
          ),
        ));
  }

  Future<void> revertirCobroHoy(int index) async {
    if (sistemaCerrado || index < 0 || index >= cobrosHoy.length) return;
    final cobroId = cobrosHoy[index]['id'];
    if (cobroId == null) return;
    await _enviar(() => http.post(
          Uri.parse('$baseUrl/cobros/$cobroId/revertir'),
          headers: _headers(jsonBody: false),
        ));
  }

  Future<void> registrarAbonoCliente(Map cliente) async {
    if (sistemaCerrado) return;
    final clienteId = cliente['id'];
    if (clienteId == null) return;
    await _enviar(() => http.post(
          Uri.parse('$baseUrl/clientes/$clienteId/abonar'),
          headers: _headers(jsonBody: false),
        ));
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

    final ok = await _enviar(() => http.put(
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
        ));

    if (ok && fotoBytes is Uint8List) {
      cliente['fotoBytes'] = fotoBytes;
      await _enviar(() async {
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/clientes/$clienteId/foto'),
        );
        request.headers.addAll(_headers(jsonBody: false));
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            fotoBytes,
            filename: 'perfil_$clienteId.jpg',
          ),
        );
        return http.Response.fromStream(await request.send());
      });
    }
  }

  Future<void> eliminarCliente(int clienteId) async {
    await _enviar(() => http.delete(
          Uri.parse('$baseUrl/clientes/$clienteId'),
          headers: _headers(jsonBody: false),
        ));
  }
}