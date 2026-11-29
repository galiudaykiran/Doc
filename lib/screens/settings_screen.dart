import 'dart:io';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:share_plus/share_plus.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../services/app_lock_service.dart';
import '../services/biometric_service.dart';
import '../services/folder_lock_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/trash_service.dart';
import '../services/zip_service.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';
import 'trash_screen.dart';
import 'help_guide_screen.dart';

class SettingsScreen extends StatefulWidget {
  final Function(ThemeMode) setThemeMode;

  const SettingsScreen({super.key, required this.setThemeMode});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _defaultViewIsGrid = true;
  double _storageUsedMb = 0.0;
  double _maxStorageMb = 1024.0;
  double _cacheSizeMb = 0.0;
  int _trashCount = 0;
  double _trashSizeMb = 0.0;
  bool _appLockEnabled = false;
  bool _folderLockEnabled = false;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  bool _notificationsEnabled = true;
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPreferences();
    _calculateStorageInfo();
    _loadSecuritySettings();
    _loadNotificationSettings();
  }

  Future<void> _loadProfile() async {
    final profile = await ProfileService.getProfile();
    if (mounted) setState(() => _profile = profile);
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final themeStr = prefs.getString('theme_mode') ?? 'system';
    if (!mounted) return;
    setState(() {
      if (themeStr == 'light') {
        _themeMode = ThemeMode.light;
      } else if (themeStr == 'dark') {
        _themeMode = ThemeMode.dark;
      } else {
        _themeMode = ThemeMode.system;
      }

      _defaultViewIsGrid = prefs.getBool('default_view_is_grid') ?? true;
      _maxStorageMb = prefs.getDouble('max_storage_mb') ?? 1024.0;
    });
  }

  Future<void> _saveTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    String modeStr = 'system';
    if (mode == ThemeMode.light) {
      modeStr = 'light';
    } else if (mode == ThemeMode.dark) {
      modeStr = 'dark';
    }

    await prefs.setString('theme_mode', modeStr);
    if (mounted) setState(() => _themeMode = mode);
    widget.setThemeMode(mode);
  }

  Future<void> _saveDefaultView(bool isGrid) async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('default_view_is_grid', isGrid);
    if (mounted) setState(() => _defaultViewIsGrid = isGrid);
  }

  Future<void> _calculateStorageInfo() async {
    try {
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final Directory documentFoldersDir = Directory(
        '${appDocDir.path}${Platform.pathSeparator}document_folders',
      );

      int totalBytes = 0;
      if (await documentFoldersDir.exists()) {
        await for (var entity in documentFoldersDir.list(recursive: true, followLinks: false)) {
          if (entity is File) totalBytes += await entity.length();
        }
      }

      final Directory tempDir = await getTemporaryDirectory();
      int cacheBytes = 0;
      if (await tempDir.exists()) {
        await for (var entity in tempDir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            try {
              cacheBytes += await entity.length();
            } catch (_) {}
          }
        }
      }

      final trashCount = await TrashService.instance.getTrashCount();
      final trashBytes = await TrashService.instance.getTrashSize();

      if (mounted) {
        setState(() {
          _storageUsedMb = totalBytes / (1024 * 1024);
          _cacheSizeMb = cacheBytes / (1024 * 1024);
          _trashCount = trashCount;
          _trashSizeMb = trashBytes / (1024 * 1024);
        });
      }
    } catch (_) {}
  }

  Future<void> _clearTempCache() async {
    try {
      final Directory tempDir = await getTemporaryDirectory();
      int deletedCount = 0;
      if (await tempDir.exists()) {
        await for (var entity in tempDir.list(recursive: false, followLinks: false)) {
          try {
            await entity.delete(recursive: true);
            deletedCount++;
          } catch (_) {}
        }
      }
      await _calculateStorageInfo();
      HapticFeedback.lightImpact();
      Fluttertoast.showToast(
        msg: deletedCount > 0 ? "Temporary cache cleared!" : "Cache is already clean",
        backgroundColor: const Color(0xFF10B981),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: "Error clearing cache: $e", backgroundColor: Colors.red);
    }
  }

  Future<void> _loadNotificationSettings() async {
    final enabled = await NotificationService.instance.isEnabled();
    if (mounted) setState(() => _notificationsEnabled = enabled);
  }

  Future<void> _toggleNotifications(bool value) async {
    HapticFeedback.selectionClick();
    await NotificationService.instance.setEnabled(value);
    if (mounted) setState(() => _notificationsEnabled = value);
  }

  Future<void> _loadSecuritySettings() async {
    final isEnabled = await AppLockService.instance.isEnabled();
    final fEnabled = await FolderLockService.instance.isEnabled();
    final bioAvailable = await BiometricService.instance.isBiometricAvailable();
    final bioEnabled = await BiometricService.instance.isBiometricEnabled();
    if (mounted) {
      setState(() {
        _appLockEnabled = isEnabled;
        _folderLockEnabled = fEnabled;
        _biometricAvailable = bioAvailable;
        _biometricEnabled = bioEnabled;
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final authenticated = await BiometricService.instance.authenticate();
      if (!authenticated) {
        Fluttertoast.showToast(msg: "Biometric verification cancelled");
        return;
      }
      if (!await AppLockService.instance.hasPin()) {
        Fluttertoast.showToast(msg: "Please set an App PIN as backup first");
        await _setOrChangeAppLockPin();
        if (!await AppLockService.instance.hasPin()) return;
      }
    }
    await BiometricService.instance.setBiometricEnabled(value);
    if (mounted) setState(() => _biometricEnabled = value);
    HapticFeedback.lightImpact();
  }

  void _showThemePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + MediaQuery.of(ctx).padding.bottom),
        decoration: BoxDecoration(
          color: AppTheme.surface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: AppTheme.surfaceBorder(ctx)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBorder(ctx),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Appearance',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose how Document Hub looks on your device',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppTheme.textSecondary(ctx),
              ),
            ),
            const SizedBox(height: 18),
            _buildThemeOption(
              ctx,
              mode: ThemeMode.system,
              icon: Icons.brightness_auto_rounded,
              title: 'System Default',
              subtitle: 'Automatically match your device theme',
            ),
            const SizedBox(height: 10),
            _buildThemeOption(
              ctx,
              mode: ThemeMode.light,
              icon: Icons.light_mode_rounded,
              title: 'Light Mode',
              subtitle: 'Bright, clean surface for daytime clarity',
            ),
            const SizedBox(height: 10),
            _buildThemeOption(
              ctx,
              mode: ThemeMode.dark,
              icon: Icons.dark_mode_rounded,
              title: 'Dark Mode',
              subtitle: 'Easy on the eyes in low-light environments',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext ctx, {
    required ThemeMode mode,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _themeMode == mode;
    final primary = AppTheme.primary(ctx);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.pop(ctx);
        _saveTheme(mode);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? primary.withOpacity(0.10) : AppTheme.tonal(ctx),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? primary : AppTheme.surfaceBorder(ctx),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? primary.withOpacity(0.16) : AppTheme.surface(ctx),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: isSelected ? primary : AppTheme.textSecondary(ctx), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppTheme.textPrimary(ctx),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppTheme.textSecondary(ctx),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: primary, size: 22),
          ],
        ),
      ),
    );
  }

  void _showStorageBreakdown() {
    final freeSpace = (_maxStorageMb - _storageUsedMb - _trashSizeMb).clamp(0.0, _maxStorageMb);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + MediaQuery.of(ctx).padding.bottom),
        decoration: BoxDecoration(
          color: AppTheme.surface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: AppTheme.surfaceBorder(ctx)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBorder(ctx),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Storage Details',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 18),
            _buildStorageBreakdownItem(
              ctx,
              "Documents & Images",
              '${_storageUsedMb.toStringAsFixed(1)} MB',
              AppTheme.primary(ctx),
            ),
            _buildStorageBreakdownItem(
              ctx,
              "Trash Bin ($_trashCount items)",
              '${_trashSizeMb.toStringAsFixed(1)} MB',
              const Color(0xFFF59E0B),
            ),
            _buildStorageBreakdownItem(
              ctx,
              "Temporary Cache",
              '${_cacheSizeMb.toStringAsFixed(1)} MB',
              const Color(0xFF10B981),
            ),
            _buildStorageBreakdownItem(
              ctx,
              "Available Quota",
              '${freeSpace.toStringAsFixed(1)} MB',
              AppTheme.surfaceBorder(ctx),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildStorageBreakdownItem(BuildContext ctx, String label, String size, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.textPrimary(ctx),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            size,
            style: GoogleFonts.plusJakartaSans(
              color: AppTheme.textSecondary(ctx),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _showExtendStorageDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppTheme.surfaceBorder(ctx)),
        ),
        backgroundColor: AppTheme.surface(ctx),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary(ctx).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.storage_rounded, color: AppTheme.primary(ctx), size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              'Storage Capacity',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppTheme.textPrimary(ctx),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Adjust your local storage tracking quota for Document Hub.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppTheme.textSecondary(ctx),
              ),
            ),
            const SizedBox(height: 18),
            _buildUpgradeOption(ctx, 1024, '1 GB Plan', 'Standard', 'Default'),
            const SizedBox(height: 10),
            _buildUpgradeOption(ctx, 5 * 1024, '5 GB Plan', 'Professional', 'Recommended'),
            const SizedBox(height: 10),
            _buildUpgradeOption(ctx, 10 * 1024, '10 GB Plan', 'Enterprise', 'Maximum'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Close',
              style: GoogleFonts.plusJakartaSans(color: AppTheme.textSecondary(ctx)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpgradeOption(BuildContext ctx, double sizeMb, String title, String tier, String badge) {
    final isCurrent = _maxStorageMb == sizeMb;
    final primary = AppTheme.primary(ctx);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: isCurrent
          ? null
          : () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setDouble('max_storage_mb', sizeMb);
              if (mounted) setState(() => _maxStorageMb = sizeMb);
              if (ctx.mounted) Navigator.pop(ctx);
              Fluttertoast.showToast(
                msg: 'Storage limit updated to $title',
                backgroundColor: const Color(0xFF10B981),
              );
            },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isCurrent ? primary.withOpacity(0.08) : AppTheme.tonal(ctx),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent ? primary : AppTheme.surfaceBorder(ctx),
            width: isCurrent ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppTheme.textPrimary(ctx),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tier,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppTheme.textSecondary(ctx),
                    ),
                  ),
                ],
              ),
            ),
            if (isCurrent)
              Icon(Icons.check_circle_rounded, color: primary)
            else
              Icon(Icons.add_circle_outline_rounded, color: AppTheme.textMuted(ctx)),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppTheme.surfaceBorder(ctx)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primary(ctx).withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.description_rounded, color: AppTheme.primary(ctx), size: 26),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Document Hub',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: AppTheme.textPrimary(ctx),
                  ),
                ),
                Text(
                  'Version 2.1.0',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppTheme.textSecondary(ctx),
                  ),
                ),
              ],
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Document Hub is an offline-first productivity suite for managing documents, PDFs, scanned text (OCR), notes, passwords, and todos.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary(ctx),
              ),
            ),
            const SizedBox(height: 16),
            _buildAboutDetail(ctx, 'Developer', 'Gali Uday Kiran'),
            _buildAboutDetail(ctx, 'Features', 'OCR Studio, PDF Tools, Scanner, Notes, Vault, Todos'),
            _buildAboutDetail(ctx, 'Security', 'PIN App Lock, Folder Lock & Biometrics'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary(ctx),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutDetail(BuildContext ctx, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: AppTheme.primary(ctx),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppTheme.textPrimary(ctx),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showInfoSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.background(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 74,
        leadingWidth: 64,
        leading: Center(
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.tonal(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.surfaceBorder(context)),
            ),
            child: IconButton(
              icon: Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary(context), size: 20),
              onPressed: () => Navigator.pop(context),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Settings',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(context),
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Manage preferences, storage & security',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppTheme.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle('ACCOUNT & PROFILE').animate().fade(delay: 30.ms),
            _buildCardGroup(isDark, [
              _buildSettingRow(
                customLeading: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryContainer(context),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      (_profile?.username.isNotEmpty ?? false)
                          ? _profile!.username[0].toUpperCase()
                          : 'U',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: AppTheme.onPrimaryContainer(context),
                      ),
                    ),
                  ),
                ),
                title: _profile?.username ?? 'Uday Kiran',
                subtitle: _profile?.email ?? 'uday.docs@gmail.com',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.tonal(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Edit',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary(context),
                    ),
                  ),
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ProfileScreen()),
                  );
                  _loadProfile();
                },
              ),
            ]),

            const SizedBox(height: 20),
            _buildSectionTitle('PREFERENCES').animate().fade(delay: 50.ms),
            _buildCardGroup(isDark, [
              _buildSettingRow(
                icon: _themeMode == ThemeMode.dark
                    ? Icons.dark_mode_rounded
                    : (_themeMode == ThemeMode.light
                        ? Icons.light_mode_rounded
                        : Icons.brightness_auto_rounded),
                title: 'Theme Preference',
                subtitle: _themeMode == ThemeMode.dark
                    ? 'Dark Mode'
                    : (_themeMode == ThemeMode.light ? 'Light Mode' : 'System Default'),
                trailing: _buildArrow(),
                onTap: _showThemePicker,
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: _defaultViewIsGrid ? Icons.grid_view_rounded : Icons.view_list_rounded,
                title: 'Default Folder View',
                subtitle: _defaultViewIsGrid ? 'Grid layout active' : 'List layout active',
                trailing: CupertinoSwitch(
                  value: _defaultViewIsGrid,
                  onChanged: _saveDefaultView,
                  activeTrackColor: AppTheme.primary(context),
                ),
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.language_rounded,
                title: 'Language',
                subtitle: 'English (Default)',
                trailing: _buildArrow(),
                onTap: () => _showInfoSnackBar('English is currently active.'),
              ),
            ]).animate().fade(duration: 350.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic),

            const SizedBox(height: 20),
            _buildSectionTitle('NOTIFICATIONS').animate().fade(delay: 80.ms),
            _buildCardGroup(isDark, [
              _buildSettingRow(
                icon: Icons.notifications_active_rounded,
                title: 'Enable Notifications',
                subtitle: _notificationsEnabled
                    ? 'Todo reminders are active'
                    : 'All notifications are muted',
                trailing: CupertinoSwitch(
                  value: _notificationsEnabled,
                  onChanged: _toggleNotifications,
                  activeTrackColor: AppTheme.primary(context),
                ),
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.alarm_rounded,
                title: 'Todo Reminders',
                subtitle: 'Get alerted when tasks with due dates arrive',
                trailing: _buildArrow(),
                onTap: () => _notificationsEnabled
                    ? _showInfoSnackBar('Reminders are scheduled automatically when a due date is set.')
                    : _showInfoSnackBar('Enable notifications above to receive Todo reminders.'),
              ),
            ]).animate().fade(delay: 80.ms, duration: 350.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic),

            const SizedBox(height: 20),
            _buildSectionTitle('STORAGE & DATA').animate().fade(delay: 120.ms),
            _buildCardGroup(isDark, [
              _buildStorageItem(),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.delete_sweep_rounded,
                title: 'Trash Bin',
                subtitle: _trashCount == 0
                    ? 'Trash is empty'
                    : '$_trashCount ${_trashCount == 1 ? "item" : "items"} (${_trashSizeMb.toStringAsFixed(1)} MB)',
                trailing: _buildArrow(),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const TrashScreen()),
                  );
                  _calculateStorageInfo();
                },
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.cleaning_services_rounded,
                title: 'Clear Temporary Cache',
                subtitle: '${_cacheSizeMb.toStringAsFixed(1)} MB of temporary files',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.tonal(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Clean',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary(context),
                    ),
                  ),
                ),
                onTap: _clearTempCache,
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.unarchive_rounded,
                title: 'Storage Quota Plan',
                subtitle: _maxStorageMb >= 1024
                    ? '${(_maxStorageMb / 1024).toStringAsFixed(0)} GB limit active'
                    : '${_maxStorageMb.toStringAsFixed(0)} MB limit active',
                trailing: _buildArrow(),
                onTap: _showExtendStorageDialog,
              ),
            ]).animate().fade(delay: 120.ms, duration: 350.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic),

            const SizedBox(height: 20),
            _buildSectionTitle('SECURITY').animate().fade(delay: 160.ms),
            _buildCardGroup(isDark, [
              _buildSettingRow(
                icon: Icons.security_rounded,
                title: 'App Lock',
                subtitle: 'Require PIN when opening Document Hub',
                trailing: CupertinoSwitch(
                  value: _appLockEnabled,
                  onChanged: _toggleAppLock,
                  activeTrackColor: AppTheme.primary(context),
                ),
              ),
              if (_biometricAvailable) ...[
                _buildDivider(),
                _buildSettingRow(
                  icon: Icons.fingerprint_rounded,
                  title: 'Biometric Unlock',
                  subtitle: 'Use fingerprint or face unlock',
                  trailing: CupertinoSwitch(
                    value: _biometricEnabled,
                    onChanged: _toggleBiometric,
                    activeTrackColor: AppTheme.primary(context),
                  ),
                ),
              ],
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.vpn_key_rounded,
                title: 'Change App PIN',
                subtitle: 'Update your 4-digit security PIN',
                trailing: _buildArrow(),
                onTap: _setOrChangeAppLockPin,
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.folder_special_rounded,
                title: 'Folder Lock',
                subtitle: 'Protect sensitive folders with PIN',
                trailing: CupertinoSwitch(
                  value: _folderLockEnabled,
                  onChanged: _toggleFolderLock,
                  activeTrackColor: AppTheme.primary(context),
                ),
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.password_rounded,
                title: 'Change Folder PIN',
                subtitle: 'Update your 4-digit folder PIN',
                trailing: _buildArrow(),
                onTap: _setOrChangeFolderLockPin,
              ),
            ]).animate().fade(delay: 160.ms, duration: 350.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic),

            const SizedBox(height: 20),
            _buildSectionTitle('BACKUP & ABOUT').animate().fade(delay: 200.ms),
            _buildCardGroup(isDark, [
              _buildSettingRow(
                icon: Icons.cloud_upload_rounded,
                title: 'Backup & Restore',
                subtitle: 'Create or restore offline ZIP backups',
                trailing: _buildArrow(),
                onTap: _showBackupRestoreDialog,
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.help_outline_rounded,
                title: 'Help & User Guide',
                subtitle: 'Learn how to use all tools & features',
                trailing: _buildArrow(),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const HelpGuideScreen()),
                  );
                },
              ),
              _buildDivider(),
              _buildSettingRow(
                icon: Icons.info_outline_rounded,
                title: 'About Document Hub',
                subtitle: 'Version 2.1.0 • Offline Document Suite',
                trailing: _buildArrow(),
                onTap: _showAboutDialog,
              ),
            ]).animate().fade(delay: 200.ms, duration: 350.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic),

            const SizedBox(height: 28),
            Center(
              child: Text(
                'Document Hub • Built for Speed & Privacy',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppTheme.textMuted(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: AppTheme.primary(context),
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildCardGroup(bool isDark, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceBorder(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 68, right: 16),
      child: Divider(height: 1, thickness: 1, color: AppTheme.surfaceBorder(context)),
    );
  }

  Widget _buildSettingRow({
    IconData? icon,
    Widget? customLeading,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: customLeading ??
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.primary(context).withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon ?? Icons.settings_rounded, color: AppTheme.primary(context), size: 21),
          ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          color: AppTheme.textPrimary(context),
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.plusJakartaSans(
          color: AppTheme.textSecondary(context),
          fontSize: 12,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  Widget _buildArrow() {
    return Icon(Icons.arrow_forward_ios_rounded, color: AppTheme.textMuted(context), size: 14);
  }

  Widget _buildStorageItem() {
    final targetValue = (_storageUsedMb / _maxStorageMb).clamp(0.0, 1.0);
    final maxLabel = _maxStorageMb >= 1024
        ? '${(_maxStorageMb / 1024).toStringAsFixed(0)} GB'
        : '${_maxStorageMb.toStringAsFixed(0)} MB';

    return InkWell(
      onTap: _showStorageBreakdown,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: targetValue),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return CircularProgressIndicator(
                            value: value,
                            strokeWidth: 5.5,
                            backgroundColor: AppTheme.tonal(context),
                            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary(context)),
                          );
                        },
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: targetValue * 100),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return Text(
                            '${value.toStringAsFixed(0)}%',
                            style: GoogleFonts.plusJakartaSans(
                              color: AppTheme.textPrimary(context),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Storage Used',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.textPrimary(context),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_storageUsedMb.toStringAsFixed(1)} MB of $maxLabel used',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.textSecondary(context),
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.tonal(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.surfaceBorder(context)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Details',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppTheme.primary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppTheme.primary(context)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: targetValue),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return LinearProgressIndicator(
                    value: value,
                    minHeight: 7,
                    backgroundColor: AppTheme.tonal(context),
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary(context)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleAppLock(bool value) async {
    final service = AppLockService.instance;
    if (value && !await service.hasPin()) {
      await _setOrChangeAppLockPin();
    } else {
      await service.setEnabled(value);
      if (mounted) setState(() => _appLockEnabled = value);
    }
  }

  Future<String?> _showPinSetupDialog(String title) async {
    final controller = TextEditingController();
    final confirmController = TextEditingController();
    String? errorText;

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppTheme.surfaceBorder(ctx)),
          ),
          title: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: AppTheme.textPrimary(ctx),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                autofocus: true,
                style: GoogleFonts.plusJakartaSans(color: AppTheme.textPrimary(ctx), fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: 'Enter 4-digit PIN',
                  filled: true,
                  fillColor: AppTheme.tonal(ctx),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                style: GoogleFonts.plusJakartaSans(color: AppTheme.textPrimary(ctx), fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: 'Confirm PIN',
                  errorText: errorText,
                  filled: true,
                  fillColor: AppTheme.tonal(ctx),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.plusJakartaSans(color: AppTheme.textMuted(ctx))),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.length != 4) {
                  setDialogState(() => errorText = 'PIN must be 4 digits');
                  return;
                }
                if (controller.text != confirmController.text) {
                  setDialogState(() => errorText = 'PINs do not match');
                  return;
                }
                Navigator.pop(ctx, controller.text);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary(ctx),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setOrChangeAppLockPin() async {
    final result = await _showPinSetupDialog('Set App PIN');
    if (result != null) {
      await AppLockService.instance.setPin(result);
      await AppLockService.instance.setEnabled(true);
      if (mounted) setState(() => _appLockEnabled = true);
      Fluttertoast.showToast(msg: "App PIN updated", backgroundColor: const Color(0xFF10B981));
    }
  }

  Future<void> _toggleFolderLock(bool value) async {
    final service = FolderLockService.instance;
    if (value && !await service.hasPin()) {
      await _setOrChangeFolderLockPin();
    } else {
      await service.setEnabled(value);
      if (mounted) setState(() => _folderLockEnabled = value);
    }
  }

  Future<void> _setOrChangeFolderLockPin() async {
    final result = await _showPinSetupDialog('Set Folder PIN');
    if (result != null) {
      await FolderLockService.instance.setPin(result);
      await FolderLockService.instance.setEnabled(true);
      if (mounted) setState(() => _folderLockEnabled = true);
      Fluttertoast.showToast(msg: "Folder PIN updated", backgroundColor: const Color(0xFF10B981));
    }
  }

  void _showBackupRestoreDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + MediaQuery.of(ctx).padding.bottom),
        decoration: BoxDecoration(
          color: AppTheme.surface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: AppTheme.surfaceBorder(ctx)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBorder(ctx),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Offline Backup & Restore',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppTheme.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              tileColor: AppTheme.tonal(ctx),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primary(ctx).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.archive_rounded, color: AppTheme.primary(ctx)),
              ),
              title: Text(
                'Create ZIP Backup',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              subtitle: Text(
                'Package all documents into a shareable ZIP',
                style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppTheme.textSecondary(ctx)),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _backupToZip();
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              tileColor: AppTheme.tonal(ctx),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.unarchive_rounded, color: Color(0xFF10B981)),
              ),
              title: Text(
                'Restore from ZIP Archive',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              subtitle: Text(
                'Extract offline ZIP into Document Hub',
                style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppTheme.textSecondary(ctx)),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _restoreFromZip();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _backupToZip() async {
    try {
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final Directory docDir = Directory('${appDocDir.path}${Platform.pathSeparator}document_folders');
      if (!await docDir.exists()) {
        Fluttertoast.showToast(msg: "No documents to backup");
        return;
      }
      Fluttertoast.showToast(msg: "Creating ZIP backup...");
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final outPath = '${appDocDir.path}${Platform.pathSeparator}DocumentHub_Backup_$timestamp.zip';
      final zip = await ZipService.compressDirectory(docDir, outPath);
      if (zip != null && await zip.exists()) {
        Fluttertoast.showToast(msg: "Backup saved: ${zip.path.split(Platform.pathSeparator).last}");
        await Share.shareXFiles([XFile(zip.path)], text: 'Document Hub Offline Backup');
      } else {
        Fluttertoast.showToast(msg: "Backup failed", backgroundColor: Colors.red);
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: $e", backgroundColor: Colors.red);
    }
  }

  Future<void> _restoreFromZip() async {
    try {
      final result = await fp.FilePicker.platform.pickFiles(type: fp.FileType.custom, allowedExtensions: ['zip']);
      if (result == null || result.files.single.path == null) return;
      final zipFile = File(result.files.single.path!);
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final zipName = zipFile.path.split(Platform.pathSeparator).last.replaceAll('.zip', '');
      final targetDir = Directory('${appDocDir.path}${Platform.pathSeparator}document_folders${Platform.pathSeparator}$zipName');
      Fluttertoast.showToast(msg: "Restoring files...");
      final count = await ZipService.extractZipToDirectory(zipFile, targetDir);
      if (count > 0) {
        Fluttertoast.showToast(msg: "Restored $count files into '$zipName'", backgroundColor: const Color(0xFF10B981));
        _calculateStorageInfo();
      } else {
        Fluttertoast.showToast(msg: "No files found in archive", backgroundColor: Colors.orange);
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: $e", backgroundColor: Colors.red);
    }
  }
}
