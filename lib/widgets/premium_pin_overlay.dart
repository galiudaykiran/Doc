import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class PremiumPinOverlay extends StatefulWidget {
  final String title;
  final Future<bool> Function(String) onVerify;
  final VoidCallback? onForgotPin;
  final bool enableBiometric;
  final Future<bool> Function()? onBiometricUnlock;

  const PremiumPinOverlay({
    super.key,
    required this.title,
    required this.onVerify,
    this.onForgotPin,
    this.enableBiometric = false,
    this.onBiometricUnlock,
  });

  @override
  State<PremiumPinOverlay> createState() => _PremiumPinOverlayState();
}

class _PremiumPinOverlayState extends State<PremiumPinOverlay> {
  String _pin = "";
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    if (widget.enableBiometric && widget.onBiometricUnlock != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerBiometric();
      });
    }
  }

  Future<void> _triggerBiometric() async {
    if (widget.onBiometricUnlock == null) return;
    final success = await widget.onBiometricUnlock!();
    if (success && mounted) {
      HapticFeedback.lightImpact();
      Navigator.pop(context, true);
    }
  }

  void _onKeyTap(String key) {
    if (_pin.length < 4) {
      setState(() {
        _pin += key;
        _isError = false;
      });
      HapticFeedback.lightImpact();
      if (_pin.length == 4) {
        _verifyPin();
      }
    }
  }

  void _onDelete() {
    if (_pin.isNotEmpty) {
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
        _isError = false;
      });
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _verifyPin() async {
    final success = await widget.onVerify(_pin);
    if (success) {
      if (mounted) Navigator.pop(context, true);
    } else {
      setState(() {
        _pin = "";
        _isError = true;
      });
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xF00B0E17),
                    Color(0xF5070910),
                  ],
                ),
              ),
            ),
          ),
          // Subtle ambient radial glow
          Positioned(
            top: -80,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF6366F1).withOpacity(0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxHeight < 660;
                final keySize = isCompact ? 62.0 : 72.0;
                final rowGap = isCompact ? 14.0 : 20.0;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        children: [
                          const Spacer(flex: 2),
                          // Glowing lock badge
                          Container(
                            width: isCompact ? 60 : 72,
                            height: isCompact ? 60 : 72,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  const Color(0xFF6366F1).withOpacity(0.24),
                                  const Color(0xFF3B82F6).withOpacity(0.14),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: const Color(0xFF818CF8).withOpacity(0.35),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF6366F1).withOpacity(0.22),
                                  blurRadius: 24,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isError ? Icons.lock_open_rounded : Icons.lock_rounded,
                              size: isCompact ? 28 : 32,
                              color: _isError ? Colors.redAccent : const Color(0xFFC7D2FE),
                            ),
                          ),
                          SizedBox(height: isCompact ? 16 : 22),
                          Text(
                            widget.title,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: isCompact ? 22 : 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.enableBiometric
                                ? 'Use biometrics or enter your 4-digit PIN'
                                : 'Enter your 4-digit PIN to unlock',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: Colors.white.withOpacity(0.55),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: isCompact ? 24 : 36),

                          // PIN dots pill
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _isError
                                    ? Colors.redAccent.withOpacity(0.5)
                                    : Colors.white.withOpacity(0.10),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(4, (index) {
                                final filled = index < _pin.length;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  margin: const EdgeInsets.symmetric(horizontal: 12),
                                  width: filled ? 16 : 14,
                                  height: filled ? 16 : 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _isError
                                        ? Colors.redAccent
                                        : (filled
                                            ? const Color(0xFF818CF8)
                                            : Colors.white.withOpacity(0.18)),
                                    boxShadow: filled && !_isError
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFF6366F1).withOpacity(0.65),
                                              blurRadius: 10,
                                              spreadRadius: 1,
                                            ),
                                          ]
                                        : [],
                                  ),
                                );
                              }),
                            ),
                          ),

                          SizedBox(
                            height: 28,
                            child: _isError
                                ? Center(
                                    child: Text(
                                      'Incorrect PIN, please try again',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: Colors.redAccent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),

                          const Spacer(flex: 1),

                          // Numeric keypad
                          Column(
                            children: [
                              _buildKeyRow(['1', '2', '3'], keySize),
                              SizedBox(height: rowGap),
                              _buildKeyRow(['4', '5', '6'], keySize),
                              SizedBox(height: rowGap),
                              _buildKeyRow(['7', '8', '9'], keySize),
                              SizedBox(height: rowGap),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  widget.enableBiometric && widget.onBiometricUnlock != null
                                      ? _buildBiometricButton(keySize)
                                      : SizedBox(width: keySize, height: keySize),
                                  _buildKeyButton('0', keySize),
                                  _buildDeleteButton(keySize),
                                ],
                              ),
                            ],
                          ),

                          if (widget.onForgotPin != null) ...[
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: widget.onForgotPin,
                              child: Text(
                                'Forgot PIN?',
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white.withOpacity(0.55),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],

                          const Spacer(flex: 2),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyRow(List<String> keys, double size) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys.map((key) => _buildKeyButton(key, size)).toList(),
    );
  }

  Widget _buildKeyButton(String label, double size) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onKeyTap(label),
        borderRadius: BorderRadius.circular(size),
        splashColor: const Color(0xFF6366F1).withOpacity(0.25),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.07),
            border: Border.all(color: Colors.white.withOpacity(0.12), width: 1),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 26,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBiometricButton(double size) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _triggerBiometric,
        borderRadius: BorderRadius.circular(size),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF6366F1).withOpacity(0.18),
            border: Border.all(
              color: const Color(0xFF818CF8).withOpacity(0.35),
              width: 1,
            ),
          ),
          child: const Center(
            child: Icon(
              Icons.fingerprint_rounded,
              color: Color(0xFFC7D2FE),
              size: 30,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteButton(double size) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _onDelete,
        borderRadius: BorderRadius.circular(size),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Icon(
              Icons.backspace_outlined,
              color: Colors.white.withOpacity(0.8),
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
