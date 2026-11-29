import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gallery_app/services/notification_service.dart';
import 'package:gallery_app/services/todo_service.dart';
import 'package:gallery_app/screens/todo_page.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gallery_app/screens/home_page.dart';
import 'package:gallery_app/services/app_lock_service.dart';

/// Professional Splash Screen with modern animations and design
class SplashScreen extends StatefulWidget {
  final Function(ThemeMode) setThemeMode;

  const SplashScreen({
    super.key,
    required this.setThemeMode,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _textController;
  late AnimationController _fadeController;
  late AnimationController _progressController;

  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoOpacityAnimation;
  late Animation<double> _logoRotationAnimation;

  late Animation<Offset> _titleSlideAnimation;
  late Animation<double> _titleOpacityAnimation;

  late Animation<Offset> _taglineSlideAnimation;
  late Animation<double> _taglineOpacityAnimation;

  late Animation<double> _footerOpacityAnimation;
  late Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimationSequence();
    _navigateToHome();
  }

  void _initAnimations() {
    // Logo animations (0-1.2s)
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _logoScaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );

    _logoOpacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    _logoRotationAnimation = Tween<double>(begin: -0.1, end: 0.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );

    // Text animations (0.6-1.8s)
    _textController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _titleSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _textController,
            curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
          ),
        );

    _titleOpacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _textController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    _taglineSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _textController,
            curve: const Interval(0.3, 1.0, curve: Curves.easeOutCubic),
          ),
        );

    _taglineOpacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _textController,
        curve: const Interval(0.3, 0.8, curve: Curves.easeIn),
      ),
    );

    // Footer and progress animations (1.0-2.5s)
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _footerOpacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));

    // Progress bar animation
    _progressController = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    );

    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _progressController, curve: Curves.easeInOut),
    );
  }

  void _startAnimationSequence() async {
    // Start logo animation immediately
    _logoController.forward();

    // Start text and footer animations smoothly so progress & tagline are clearly visible
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      _textController.forward();
      _fadeController.forward();
      _progressController.forward();
    }
  }

  Future<void> _navigateToHome() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;

    final appLock = AppLockService.instance;
    final isAppLockEnabled = await appLock.isEnabled();

    if (isAppLockEnabled) {
      bool authenticated = await _showPinDialog();
      if (!authenticated) {
        _navigateToHome();
        return;
      }
    }
    // Smooth fade out
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 800),
        pageBuilder: (context, animation, secondaryAnimation) =>
            HomePage(
              setThemeMode: widget.setThemeMode,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );

    // If app was cold-launched by tapping a Todo notification, open that Todo
    final pendingTodoId = NotificationService.instance.consumePendingTodoId();
    if (pendingTodoId != null) {
      final todos = await TodoService.instance.getAllTodos();
      final idx = todos.indexWhere((t) => t.id == pendingTodoId);
      if (idx != -1 && mounted) {
        final todo = todos[idx];
        final folderName = todo.folderPath?.split(Platform.pathSeparator).last;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TodoPage(
              folderPath: todo.folderPath,
              folderName: folderName,
              highlightTodoId: todo.id,
            ),
          ),
        );
      }
    }
  }



  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    _fadeController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Set system UI overlay style
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
    final isDark = Theme.of(context).brightness == Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: isDark ? const Color(0xFF07090F) : const Color(0xFFEEF2FF),
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );

    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF07090F) : const Color(0xFFF8FAFF),
      body: Stack(
        children: [
          // Animated gradient background
          _buildAnimatedGradient(isDark),

          // Decorative elements
          _buildDecorativeElements(size, isDark),

          // Main content
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Animated logo
                        _buildAnimatedLogo(isDark),

                        const SizedBox(height: 36),

                        // Animated title
                        _buildAnimatedTitle(isDark),

                        const SizedBox(height: 14),

                        // Animated tagline
                        _buildAnimatedTagline(isDark),
                      ],
                    ),
                  ),
                ),

                // Footer with progress
                _buildFooter(isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedGradient(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF111629),
                  Color(0xFF0B0E18),
                  Color(0xFF07090F),
                ]
              : const [
                  Color(0xFFFFFFFF),
                  Color(0xFFF4F7FF),
                  Color(0xFFE8EEFF),
                ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }

  Widget _buildDecorativeElements(Size size, bool isDark) {
    return Stack(
      children: [
        // Subtle ambient indigo glow behind center logo
        Positioned(
          top: size.height * 0.22,
          left: (size.width - 340) / 2,
          child: AnimatedBuilder(
            animation: _logoController,
            builder: (context, child) {
              return Opacity(
                opacity: _logoOpacityAnimation.value * 0.9,
                child: Container(
                  width: 340,
                  height: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: isDark
                          ? [
                              const Color(0xFF4F46E5).withOpacity(0.24),
                              const Color(0xFF3B82F6).withOpacity(0.08),
                              Colors.transparent,
                            ]
                          : [
                              const Color(0xFF6366F1).withOpacity(0.16),
                              const Color(0xFF3B82F6).withOpacity(0.06),
                              Colors.transparent,
                            ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // Soft bottom ambient glow
        Positioned(
          bottom: -140,
          left: (size.width - 380) / 2,
          child: Container(
            width: 380,
            height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF6366F1).withOpacity(isDark ? 0.12 : 0.10),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedLogo(bool isDark) {
    return AnimatedBuilder(
      animation: _logoController,
      builder: (context, child) {
        return Transform.scale(
          scale: _logoScaleAnimation.value,
          child: Transform.rotate(
            angle: _logoRotationAnimation.value,
            child: Opacity(
              opacity: _logoOpacityAnimation.value,
              child: Container(
                width: 152,
                height: 152,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withOpacity(isDark ? 0.30 : 0.22),
                      blurRadius: 44,
                      spreadRadius: 4,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (isDark ? const Color(0xFF818CF8) : const Color(0xFF6366F1))
                          .withOpacity(0.35),
                      width: 2.5,
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/app_logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF4F46E5), Color(0xFF3B82F6)],
                            ),
                          ),
                          child: const Icon(
                            Icons.description_rounded,
                            size: 68,
                            color: Colors.white,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedTitle(bool isDark) {
    return SlideTransition(
      position: _titleSlideAnimation,
      child: FadeTransition(
        opacity: _titleOpacityAnimation,
        child: Text(
          'Document Hub',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
            letterSpacing: -0.8,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedTagline(bool isDark) {
    return SlideTransition(
      position: _taglineSlideAnimation,
      child: FadeTransition(
        opacity: _taglineOpacityAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withOpacity(isDark ? 0.14 : 0.10),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFF6366F1).withOpacity(isDark ? 0.28 : 0.22),
              width: 1,
            ),
          ),
          child: Text(
            'Simplify • Organize • Achieve',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              color: isDark ? const Color(0xFFE0E7FF) : const Color(0xFF4338CA),
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(bool isDark) {
    return FadeTransition(
      opacity: _footerOpacityAnimation,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 44, left: 40, right: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sleek indigo loading progress bar
            AnimatedBuilder(
              animation: _progressAnimation,
              builder: (context, child) {
                return Container(
                  height: 4,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : const Color(0xFF6366F1)).withOpacity(0.14),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _progressAnimation.value,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4F46E5), Color(0xFF3B82F6)],
                        ),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.45),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 20),

            // Footer text
            Text(
              'Your personal workspace sanctuary',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: isDark ? Colors.white.withOpacity(0.75) : const Color(0xFF475569),
                letterSpacing: 0.3,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 6),

            // Version or additional info
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.copyright_rounded,
                  size: 12,
                  color: isDark ? Colors.white.withOpacity(0.5) : const Color(0xFF64748B),
                ),
                const SizedBox(width: 4),
                Text(
                  '2026 Document Hub',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: isDark ? Colors.white.withOpacity(0.5) : const Color(0xFF64748B),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showPinDialog() async {
    return await AppLockService.instance.showLockScreenDialog(context);
  }
}
