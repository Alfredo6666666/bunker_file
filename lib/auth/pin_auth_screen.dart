/// Pantalla de autenticación por PIN numérico.
/// Se usa cuando el dispositivo no tiene biometría registrada.
/// El PIN tiene 6 dígitos y se almacena cifrado en flutter_secure_storage.

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'dart:convert';

import 'user_service.dart';
import '../explorer/file_explorer_screen.dart';

/// Modo de la pantalla de PIN.
enum PinScreenMode { create, verify }

/// Pantalla de PIN numérico con teclado custom.
class PinAuthScreen extends StatefulWidget {
  final PinScreenMode mode;
  const PinAuthScreen({super.key, required this.mode});

  /// Verifica si ya hay un PIN guardado en el dispositivo.
  static Future<bool> hasPinSet() async {
    const storage = FlutterSecureStorage();
    const pinKey = 'bunkerfile_app_pin';
    final pin = await storage.read(key: pinKey);
    return pin != null && pin.isNotEmpty;
  }

  @override
  State<PinAuthScreen> createState() => _PinAuthScreenState();
}

class _PinAuthScreenState extends State<PinAuthScreen>
    with SingleTickerProviderStateMixin {
  static const _storage = FlutterSecureStorage();
  static const _pinKey = 'bunkerfile_app_pin';

  String _enteredPin = '';
  String _firstPin = ''; // Para confirmación en modo create
  bool _isConfirming = false;
  String _message = '';
  bool _isError = false;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnim;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

    _message = widget.mode == PinScreenMode.create
        ? 'Crea tu PIN de 6 dígitos'
        : 'Ingresa tu PIN';
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<String> _hashPin(String pin) async {
    final bytes = utf8.encode(pin + 'bunkerfile_salt_2024');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  void _onDigitPressed(String digit) {
    if (_enteredPin.length >= 6) return;
    setState(() {
      _enteredPin += digit;
      _isError = false;
      _message = '';
    });
    if (_enteredPin.length == 6) {
      Future.delayed(const Duration(milliseconds: 150), _processPin);
    }
  }

  void _onDelete() {
    if (_enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _processPin() async {
    if (widget.mode == PinScreenMode.create) {
      await _handleCreateMode();
    } else {
      await _handleVerifyMode();
    }
  }

  Future<void> _handleCreateMode() async {
    if (!_isConfirming) {
      // Primera vez: guardar y pedir confirmación
      setState(() {
        _firstPin = _enteredPin;
        _enteredPin = '';
        _isConfirming = true;
        _message = 'Confirma tu PIN';
      });
    } else {
      // Segunda vez: confirmar
      if (_enteredPin == _firstPin) {
        final hashed = await _hashPin(_enteredPin);
        await _storage.write(key: _pinKey, value: hashed);
        // Guardar método de seguridad como 'pin'
        await UserService.setSecurityMethod('pin');
        if (mounted) {
          setState(() => _message = '✓ PIN creado correctamente');
          await Future.delayed(const Duration(milliseconds: 600));
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const FileExplorerScreen()),
            );
          }
        }
      } else {
        // PINs no coinciden
        await _triggerError('Los PINs no coinciden. Intenta de nuevo.');
        setState(() {
          _firstPin = '';
          _isConfirming = false;
          _message = 'Crea tu PIN de 6 dígitos';
        });
      }
    }
  }

  Future<void> _handleVerifyMode() async {
    final savedHash = await _storage.read(key: _pinKey);
    if (savedHash == null) {
      // No hay PIN guardado, ir directo al explorador
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const FileExplorerScreen()),
        );
      }
      return;
    }
    final enteredHash = await _hashPin(_enteredPin);
    if (enteredHash == savedHash) {
      setState(() => _message = '✓ Acceso concedido');
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const FileExplorerScreen()),
        );
      }
    } else {
      await _triggerError('PIN incorrecto. Intenta de nuevo.');
    }
  }

  Future<void> _triggerError(String msg) async {
    setState(() {
      _isError = true;
      _message = msg;
      _enteredPin = '';
    });
    _shakeController.forward(from: 0);
  }

  /// Verifica si ya hay un PIN guardado — acceso desde State.
  Future<bool> _hasPinSet() => PinAuthScreen.hasPinSet();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),

            // Logo
            _buildLogo(),

            const Spacer(),

            // Título
            Text(
              _isConfirming ? 'Confirma tu PIN' : _message,
              style: TextStyle(
                color: _isError
                    ? const Color(0xFFFF453A)
                    : Colors.white.withOpacity(0.8),
                fontSize: 17,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 40),

            // Indicadores de dígitos
            AnimatedBuilder(
              animation: _shakeAnim,
              builder: (context, child) {
                final dx = _isError
                    ? 12 * (0.5 - _shakeAnim.value).abs() * 2
                    : 0.0;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: child,
                );
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (i) {
                  final filled = i < _enteredPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? const Color(0xFF0A84FF)
                          : Colors.white.withOpacity(0.15),
                      border: Border.all(
                        color: filled
                            ? const Color(0xFF0A84FF)
                            : Colors.white.withOpacity(0.2),
                        width: 1.5,
                      ),
                      boxShadow: filled
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0A84FF).withOpacity(0.5),
                                blurRadius: 8,
                                spreadRadius: 1,
                              )
                            ]
                          : null,
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 48),

            // Teclado numérico
            _buildNumpad(),

            const Spacer(flex: 2),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1C1C2E), Color(0xFF2C2C3E)],
            ),
            border: Border.all(
              color: const Color(0xFF0A84FF).withOpacity(0.3),
              width: 1.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/images/bunker_logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.security_rounded,
                size: 48,
                color: Color(0xFF0A84FF),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'BunkerFile',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Almacenamiento privado y seguro',
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withOpacity(0.4),
          ),
        ),
      ],
    );
  }

  Widget _buildNumpad() {
    final keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '⌫'],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: Column(
        children: keys.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row.map((key) {
                if (key.isEmpty) return const SizedBox(width: 72, height: 72);
                return _buildKey(key);
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildKey(String label) {
    final isDelete = label == '⌫';
    return GestureDetector(
      onTap: isDelete ? _onDelete : () => _onDigitPressed(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDelete
              ? Colors.transparent
              : const Color(0xFF1C1C2E),
          border: Border.all(
            color: isDelete
                ? Colors.transparent
                : const Color(0xFF2C2C3E),
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isDelete
                  ? Colors.white.withOpacity(0.5)
                  : Colors.white,
              fontSize: isDelete ? 22 : 24,
              fontWeight: FontWeight.w300,
            ),
          ),
        ),
      ),
    );
  }
}
