import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/utils/notification_service.dart';
import 'package:x_pens/ui/manage_categories.dart';
import 'package:x_pens/ui/utils/app_colors.dart';
import 'package:intl/intl.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _smsAutoScan = false;
  bool _biometricEnabled = false;
  int? _reminderDay; // 1=Mon … 7=Sun, null = disabled

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDay = await NotificationService.getSavedReminderDay();
    setState(() {
      _smsAutoScan = prefs.getBool('do_not_show_sms_dialog') ?? false;
      _biometricEnabled = prefs.getBool('biometric_enabled') ?? true;
      _reminderDay = savedDay;
    });
  }

  Future<void> _setSmsAutoScan(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('do_not_show_sms_dialog', value);
    setState(() => _smsAutoScan = value);
  }

  Future<void> _setBiometric(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', value);
    setState(() => _biometricEnabled = value);
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(transactionProvider);
    final user = provider.currentUser;
    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.backgroundLightGray,
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.primaryDarkSlate,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppColors.backgroundLightGray,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 140),
        children: [
          // ── PROFILE CARD ──────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryDarkSlate,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.secondaryActionBlue,
                  child: Icon(
                    Icons.person,
                    color: AppColors.primaryDarkSlate,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'User',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Balance: ${currency.format(user?.walletAmount ?? 0)}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.edit_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                  onPressed: () => _showEditProfileDialog(
                    user?.name,
                    user?.dailyLimit,
                    user?.walletAmount,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── ACCOUNT ───────────────────────────────────────────────
          _sectionHeader('Account'),
          const SizedBox(height: 12),
          _settingsCard([
            _actionTile(
              icon: Icons.account_balance_wallet_rounded,
              label: 'Daily Spending Limit',
              value: user != null ? currency.format(user.dailyLimit) : '—',
              onTap: () => _showEditDailyLimitDialog(user?.dailyLimit),
            ),
            _divider(),
            _actionTile(
              icon: Icons.category_rounded,
              label: 'Manage Categories',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ManageCategoriesScreen(),
                ),
              ),
            ),
          ]),

          const SizedBox(height: 24),

          // ── PRIVACY & SECURITY ─────────────────────────────────────
          _sectionHeader('Privacy & Security'),
          const SizedBox(height: 12),
          _settingsCard([
            _toggleTile(
              icon: Icons.fingerprint_rounded,
              label: 'Biometric Authentication',
              subtitle: 'Unlock app with fingerprint or face',
              value: _biometricEnabled,
              onChanged: _setBiometric,
            ),
            _divider(),
            _toggleTile(
              icon: Icons.sms_rounded,
              label: 'Auto SMS Scan',
              subtitle: 'Scan messages for new transactions on launch',
              value: _smsAutoScan,
              onChanged: _setSmsAutoScan,
            ),
          ]),

          const SizedBox(height: 24),

          // ── DATA ───────────────────────────────────────────────────
          _sectionHeader('Data'),
          const SizedBox(height: 12),
          _settingsCard([
            _actionTile(
              icon: Icons.delete_sweep_rounded,
              label: 'Clear All Transactions',
              labelColor: AppColors.expenseRed,
              iconColor: AppColors.expenseRed,
              onTap: () => _showClearDataDialog(),
            ),
          ]),

          const SizedBox(height: 24),

          // ── NOTIFICATIONS ───────────────────────────────────────────────────
          _sectionHeader('Notifications'),
          const SizedBox(height: 12),
          _settingsCard([
            _actionTile(
              icon: Icons.notifications_active_rounded,
              label: 'Statement Upload Reminder',
              value: _reminderDay != null
                  ? _dayName(_reminderDay!)
                  : 'Off',
              onTap: _showReminderDayPicker,
            ),
          ]),

          const SizedBox(height: 24),

          // ── ABOUT ──────────────────────────────────────────────────
          _sectionHeader('About'),
          const SizedBox(height: 12),
          _settingsCard([
            _actionTile(
              icon: Icons.info_outline_rounded,
              label: 'App Version',
              value: '1.0.0',
            ),
          ]),
        ],
      ),
    );
  }

  // ── HELPERS ────────────────────────────────────────────────────────

  Widget _sectionHeader(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: AppColors.textSecondary,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _settingsCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: children),
    );
  }

  Widget _divider() =>
      const Divider(height: 1, indent: 56, color: AppColors.borderTonal);

  Widget _actionTile({
    required IconData icon,
    required String label,
    String? value,
    VoidCallback? onTap,
    Color? labelColor,
    Color? iconColor,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: (iconColor ?? AppColors.primaryDarkSlate).withValues(
            alpha: 0.08,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 18,
          color: iconColor ?? AppColors.primaryDarkSlate,
        ),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: labelColor ?? AppColors.textPrimary,
        ),
      ),
      trailing: value != null
          ? Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            )
          : (onTap != null
                ? const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  )
                : null),
    );
  }

  Widget _toggleTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.primaryDarkSlate.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: AppColors.primaryDarkSlate),
      ),
      title: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primaryDarkSlate,
        activeTrackColor: AppColors.secondaryActionBlue,
      ),
    );
  }

  // ── DIALOGS ────────────────────────────────────────────────────────

  void _showEditProfileDialog(
    String? currentName,
    double? currentLimit,
    double? currentWallet,
  ) {
    final nameCtrl = TextEditingController(text: currentName ?? '');
    final walletCtrl = TextEditingController(
      text: (currentWallet ?? 0).toStringAsFixed(0),
    );
    final limitCtrl = TextEditingController(
      text: (currentLimit ?? 0).toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: walletCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.speed_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final wallet = double.tryParse(walletCtrl.text) ?? 0;
              final limit = double.tryParse(limitCtrl.text) ?? 0;
              if (name.isNotEmpty) {
                ref
                    .read(transactionProvider.notifier)
                    .saveUser(name, wallet, limit);
              }
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDarkSlate,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showEditDailyLimitDialog(double? currentLimit) {
    final ctrl = TextEditingController(
      text: (currentLimit ?? 0).toStringAsFixed(0),
    );
    final provider = ref.read(transactionProvider);
    final user = provider.currentUser;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Daily Spending Limit',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.speed_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final limit = double.tryParse(ctrl.text) ?? 0;
              if (user != null) {
                ref
                    .read(transactionProvider.notifier)
                    .saveUser(user.name, user.walletAmount, limit);
              }
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDarkSlate,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Clear All Transactions',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This will permanently delete all your transactions and reset your wallet balance. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final notifier = ref.read(transactionProvider.notifier);
              final txs = List.from(notifier.transactions);
              for (final tx in txs) {
                await notifier.deleteTransaction(tx);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('All transactions cleared.')),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseRed,
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  // ── Reminder helpers ───────────────────────────────────────────────────────

  String _dayName(int isoDay) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[(isoDay - 1).clamp(0, 6)];
  }

  void _showReminderDayPicker() {
    const days = [
      (1, 'Monday'),
      (2, 'Tuesday'),
      (3, 'Wednesday'),
      (4, 'Thursday'),
      (5, 'Friday'),
      (6, 'Saturday'),
      (7, 'Sunday'),
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Statement Upload Reminder',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pick a day of the week to receive a weekly reminder to upload your bank statement.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ...days.map(
              ((int, String) entry) => RadioListTile<int>(
                value: entry.$1,
                groupValue: _reminderDay,
                onChanged: (val) async {
                  if (val != null) {
                    await NotificationService.scheduleWeeklyReminder(val);
                    setState(() => _reminderDay = val);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                title: Text(entry.$2),
                activeColor: AppColors.primaryDarkSlate,
                dense: true,
              ),
            ),
          ],
        ),
        actions: [
          if (_reminderDay != null)
            TextButton(
              onPressed: () async {
                await NotificationService.cancelReminder();
                setState(() => _reminderDay = null);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text(
                'Turn Off',
                style: TextStyle(color: AppColors.expenseRed),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
