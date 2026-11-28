import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/premium_pin_overlay.dart';
import 'biometric_service.dart';

class AppLockService {
  AppLockService._();
  static final AppLockService instance = AppLockService._();

  static const _prefsEnabledKey = 'app_lock_enabled';
  static const _securePinKey = 'app_lock_pin';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  bool _isUnlocked = false;
  bool _isShowingLockDialog = false;
  DateTime? _pausedAt;

  bool get isUnlocked => _isUnlocked;
  bool get isLocked => !_isUnlocked;
  bool get isShowingLockDialog => _isShowingLockDialog;

  Future<void> lockSession() async {
    _isUnlocked = false;
  }

  Future<void> onAppPaused() async {
    if (_isShowingLockDialog) return;
    _pausedAt ??= DateTime.now();
  }

  /// Called on app resume: only re-lock if the app was backgrounded for > 60s
  /// so system pickers (file upload, camera, gallery, share) don't re-trigger App Lock.
  Future<bool> shouldLockOnResume() async {
    if (_isShowingLockDialog) return false;
    if (_pausedAt == null) return false;
    final elapsed = DateTime.now().difference(_pausedAt!);
    _pausedAt = null;
    if (elapsed.inSeconds >= 60) {
      _isUnlocked = false;
      return true;
    }
    return false;
  }

  static Future<void> showLockScreen(BuildContext context) async {
    await instance.showLockScreenDialog(context);
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsEnabledKey) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsEnabledKey, enabled);
    if (!enabled) _isUnlocked = true;
  }

  Future<bool> hasPin() async {
    final pin = await _secureStorage.read(key: _securePinKey);
    return pin != null && pin.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    await _secureStorage.write(key: _securePinKey, value: pin);
  }

  Future<bool> verifyPin(String pin) async {
    final savedPin = await _secureStorage.read(key: _securePinKey);
    return savedPin == pin;
  }

  void unlock() => _isUnlocked = true;
  void lock() => _isUnlocked = false;

  Future<bool> showLockScreenDialog(BuildContext context) async {
    if (_isShowingLockDialog) return false;
    _isShowingLockDialog = true;

    try {
      final bioEnabled = await BiometricService.instance.isBiometricEnabled() &&
          await BiometricService.instance.isBiometricAvailable();

      if (!context.mounted) return false;

      final result = await showGeneralDialog<bool>(
        context: context,
        barrierDismissible: false,
        pageBuilder: (context, anim1, anim2) {
          return PremiumPinOverlay(
            title: 'Enter App PIN',
            enableBiometric: bioEnabled,
            onBiometricUnlock: () async {
              final ok = await BiometricService.instance.authenticate();
              if (ok) _isUnlocked = true;
              return ok;
            },
            onVerify: (pin) async {
              final ok = await verifyPin(pin);
              if (ok) _isUnlocked = true;
              return ok;
            },
          );
        },
      );
      return result ?? false;
    } finally {
      _isShowingLockDialog = false;
    }
  }
}
