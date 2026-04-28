import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:x_pens/framework/utils/sms_service.dart';
import 'package:x_pens/ui/add_transactions_screen.dart';
import 'package:x_pens/ui/bank_statement_review_screen.dart';
import 'package:x_pens/ui/manage_categories.dart';

import 'analytics_screen.dart';
import 'dashboard_screen.dart';
import 'transactions_screen.dart';
import 'settings_screen.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _selectedIndex = 0;
  DateTime? _lastBackPress;

  final List<Widget> _screens = const [
    DashboardScreen(),
    TransactionsScreen(),
    AnalyticsScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndInitSmsScanner();
    });
  }

  Future<void> _checkAndInitSmsScanner() async {
    final prefs = await SharedPreferences.getInstance();
    final bool doNotShowAgain = prefs.getBool('do_not_show_sms_dialog') ?? false;

    if (doNotShowAgain) {
      _initSmsScanner();
    } else {
      if (mounted) {
        _showSmsPromptDialog(prefs);
      }
    }
  }

  void _showSmsPromptDialog(SharedPreferences prefs) {
    bool dontShowAgain = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Scan SMS for Transactions?"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Would you like to scan your SMS messages for missing transactions?"),
                  const SizedBox(height: 16),
                  Row(
                     children: [
                       Checkbox(
                         value: dontShowAgain,
                         onChanged: (value) {
                           setState(() {
                             dontShowAgain = value ?? false;
                           });
                         },
                       ),
                       const Expanded(child: Text("Do not show this again")),
                     ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                TextButton(
                  onPressed: () async {
                    if (dontShowAgain) {
                      await prefs.setBool('do_not_show_sms_dialog', true);
                    }
                    if (context.mounted) Navigator.pop(context);
                    _initSmsScanner();
                  },
                  child: const Text("Confirm"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _initSmsScanner() async {
    // ── Load statement date cutoff ──────────────────────────────────────────
    final prefs = await SharedPreferences.getInstance();
    final cutoffStr = prefs.getString('latest_statement_date');
    final cutoffDate = cutoffStr != null ? DateTime.tryParse(cutoffStr) : null;

    List<TransactionModel> newTransactions = [];

    SmsService.requestPermissionsAndScan((transaction) {
      // Skip SMS transactions that fall within the statement period
      if (cutoffDate != null &&
          !transaction.date.isAfter(
            DateTime(cutoffDate.year, cutoffDate.month, cutoffDate.day, 23, 59, 59),
          )) {
        return; // covered by imported statement
      }

      final isDuplicate = ref
          .read(transactionProvider)
          .transactions
          .any(
            (t) =>
                t.amount == transaction.amount &&
                t.isExpense == transaction.isExpense &&
                t.date.day == transaction.date.day &&
                t.date.month == transaction.date.month &&
                t.date.year == transaction.date.year,
          );

      if (!isDuplicate) {
        newTransactions.add(transaction);
        ref.read(transactionProvider).addTransaction(transaction);
      }
    }).then((_) {
      if (newTransactions.isNotEmpty && mounted) {
        _showNewTransactionsDialog(newTransactions);
      }
    });
  }

  void _showNewTransactionsDialog(List<TransactionModel> transactions) {
     showDialog(
       context: context,
       builder: (context) => AlertDialog(
         title: Text("${transactions.length} New SMS Transactions"),
         content: SizedBox(
           width: double.maxFinite,
           child: ListView.builder(
             shrinkWrap: true,
             itemCount: transactions.length,
             itemBuilder: (context, index) {
               final tx = transactions[index];
               return ListTile(
                 title: Text(tx.title),
                 subtitle: Text("Rs. ${tx.amount.toStringAsFixed(2)}"),
                 trailing: Text(
                   tx.isExpense ? "Expense" : "Income",
                   style: TextStyle(
                     color: tx.isExpense ? Colors.red : Colors.green,
                   ),
                 ),
               );
             },
           ),
         ),
         actions: [
           TextButton(
             onPressed: () => Navigator.pop(context),
             child: const Text("Dismiss"),
           ),
         ],
       ),
     );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;

        // If not on home tab, navigate home first
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return;
        }

        // On home tab: check if double-back within 2 seconds
        final now = DateTime.now();
        if (_lastBackPress == null ||
            now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        // Second press within 2s → exit
        SystemNavigator.pop();
      },
      child: Scaffold(
      extendBody: true,
      body: _screens[_selectedIndex],
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddMenu(context),
        backgroundColor: AppColors.primaryDarkSlate,
        foregroundColor: Colors.white,
        elevation: 6,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        color: Colors.white,
        elevation: 12,
        padding: EdgeInsets.zero,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Left side — 2 items
              _buildNavItem(0, Icons.home_rounded, 'Home', Icons.home_outlined),
              _buildNavItem(1, Icons.receipt_long_rounded, 'Transactions', Icons.receipt_long_outlined),
              // Center gap for FAB notch
              const SizedBox(width: 56),
              // Right side — 2 items
              _buildNavItem(2, Icons.analytics_rounded, 'Analytics', Icons.analytics_outlined),
              _buildNavItem(3, Icons.settings_rounded, 'Settings', Icons.settings_outlined),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData activeIcon, String label, IconData inactiveIcon) {
    final isSelected = _selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedIndex = index),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : inactiveIcon,
              color: isSelected ? AppColors.primaryDarkSlate : AppColors.textSecondary,
              size: 26,
            ),
            if (isSelected) ...[  
              const SizedBox(height: 3),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDarkSlate,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAddMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderTonal,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.secondaryActionBlue,
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppColors.primaryDarkSlate,
                  ),
                ),
                title: const Text(
                  'Add Transaction',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                subtitle: const Text('Income or Expense', style: TextStyle(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddTransactionScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.successGreen.withValues(alpha: 0.15),
                  child: const Icon(Icons.upload_file_rounded, color: AppColors.successGreen),
                ),
                title: const Text(
                  'Import Statement',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                subtitle: const Text('Import from bank Excel statement', style: TextStyle(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BankStatementReviewScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.alertWarning,
                  child: const Icon(Icons.category_rounded, color: AppColors.expenseRed),
                ),
                title: const Text(
                  'Manage Categories',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                subtitle: const Text('Create or edit categories', style: TextStyle(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ManageCategoriesScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}
