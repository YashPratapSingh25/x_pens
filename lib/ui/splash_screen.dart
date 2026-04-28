import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/ui/auth_screen.dart';
import 'package:x_pens/ui/main_screen.dart';
import 'package:x_pens/ui/onboarding_screen.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(transactionProvider).initializeDefaultCategories();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkDataAndNavigate();
    });
  }

  Future<void> _checkDataAndNavigate() async {
    if (!mounted) return;

    final provider = ref.read(transactionProvider);

    // Route based on whether user data exists
    if (provider.currentUser == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const OnboardingScreen()),
      );
      FlutterNativeSplash.remove();
    } else {
      // User exists. Fire biometric auth while native splash is still covering the screen!
      final LocalAuthentication auth = LocalAuthentication();
      bool authenticated = false;
      
      try {
        final bool canCheck = await auth.canCheckBiometrics || await auth.isDeviceSupported();
        if (canCheck) {
          authenticated = await auth.authenticate(
            localizedReason: 'Please authenticate to access your XPens account',
            options: const AuthenticationOptions(
              stickyAuth: true,
              biometricOnly: false,
            ),
          );
        } else {
          authenticated = true; // Fallback if no biometric hardware
        }
      } on PlatformException catch (e) {
        debugPrint('Error authenticating: $e');
        authenticated = false;
      }

      if (!mounted) return;

      if (authenticated) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MainScreen()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const AuthScreen()),
        );
      }
      
      // Pull away the native splash only AFTER auth dialog handles success/fail.
      FlutterNativeSplash.remove();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Return a dummy scaffold with the correct background color 
    // to ensure a perfectly seamless 1-frame visually correct transition
    return const Scaffold(
      backgroundColor: AppColors.primaryDarkSlate,
    );
  }
}
