import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/ui/main_screen.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _walletController = TextEditingController();
  final _dailyLimitController = TextEditingController();

  final _walletFocus = FocusNode();
  final _dailyLimitFocus = FocusNode();

  @override
  void dispose() {
    _nameController.dispose();
    _walletController.dispose();
    _dailyLimitController.dispose();
    _walletFocus.dispose();
    _dailyLimitFocus.dispose();
    super.dispose();
  }

  void _saveAndContinue() async {
    if (_formKey.currentState!.validate()) {
      final name = _nameController.text.trim();
      final walletAmount = double.parse(_walletController.text.trim());
      final dailyLimit = double.parse(_dailyLimitController.text.trim()); // NEW

      // Pass all three values to the provider
      await ref
          .read(transactionProvider.notifier)
          .saveUser(name, walletAmount, dailyLimit);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                Icon(
                  Icons.waving_hand_rounded,
                  size: 48,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Welcome to XPens',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Let\'s set up your profile to start tracking your expenses smartly.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 48),

                // Name Input
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) {
                    FocusScope.of(context).requestFocus(_walletFocus);
                  },
                  decoration: InputDecoration(
                    labelText: 'What should we call you?',
                    prefixIcon: const Icon(Icons.person_outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 24),

                // Wallet Amount Input
                TextFormField(
                  controller: _walletController,
                  focusNode: _walletFocus,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) {
                    FocusScope.of(context).requestFocus(_dailyLimitFocus);
                  },
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Current Wallet Balance',
                    prefixIcon: const Icon(
                      Icons.currency_rupee_rounded,
                    ), // Or generic attach_money
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'Please enter an amount';
                    if (double.tryParse(value) == null)
                      return 'Please enter a valid number';
                    return null;
                  },
                ),

                // --- DAILY LIMIT INPUT ---
                const SizedBox(height: 24),
                TextFormField(
                  controller: _dailyLimitController,
                  focusNode: _dailyLimitFocus,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) {
                    _saveAndContinue();
                  },
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Set a Daily Expense Limit',
                    prefixIcon: const Icon(Icons.speed_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'Please set a daily limit';
                    if (double.tryParse(value) == null)
                      return 'Please enter a valid number';
                    return null;
                  },
                ),

                const SizedBox(height: 48),

                // Submit Button
                Container(
                  width: double.infinity,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.primaryDarkSlate,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ElevatedButton(
                    onPressed: _saveAndContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Get Started',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
