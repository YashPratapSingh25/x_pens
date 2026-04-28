import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = ref.watch(transactionProvider);
    final user = provider.currentUser;
    final transactions = provider.transactions;

    final today = DateTime.now();
    final todayExpenses = transactions
        .where(
          (t) =>
              t.isExpense &&
              t.date.year == today.year &&
              t.date.month == today.month &&
              t.date.day == today.day,
        )
        .fold(0.0, (sum, item) => sum + item.amount);

    final double dailyLimit = user?.dailyLimit ?? 0.0;
    final double leftToday = dailyLimit - todayExpenses;

    // Progress ratios for the lines
    final double spentRatio = dailyLimit > 0
        ? (todayExpenses / dailyLimit).clamp(0.0, 1.0)
        : 0.0;
    final double leftRatio = dailyLimit > 0
        ? ((leftToday > 0 ? leftToday : 0) / dailyLimit).clamp(0.0, 1.0)
        : 0.0;

    // Currency Formatter
    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.backgroundLightGray,
      body: SafeArea(
        bottom:
            false, // Allows scrolling beneath the floating bottom bar safely
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Row(
                  children: [
                    const CircleAvatar(radius: 16, child: Icon(Icons.person)),
                    const SizedBox(width: 12),
                    Text(
                      user?.name ?? 'Alex',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDarkSlate,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Total Balance Card (White Mock)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Balance',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 12),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          currency.format(user?.walletAmount ?? 0),
                          style: const TextStyle(
                            color: AppColors.primaryDarkSlate,
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                      // Percentage omitted as requested due to lack of historical data
                    ],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // Spent / Left Row Blocks
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'Spent Today',
                        currency.format(todayExpenses),
                        Icons.shopping_bag_rounded,
                        spentRatio,
                        AppColors.primaryDarkSlate,
                        AppColors.borderTonal,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildSummaryCard(
                        'Left Today',
                        currency.format(leftToday > 0 ? leftToday : 0),
                        Icons.account_balance_wallet_rounded,
                        leftRatio,
                        AppColors
                            .secondaryActionBlue, // Lighter blue progress bar
                        AppColors.borderTonal,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Recent Transactions Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                child: const Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),

            // Transactions List
            transactions.isEmpty
                ? const SliverToBoxAdapter(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Text(
                          'No transactions yet. Add one!',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  )
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final tx = transactions[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24.0,
                            vertical:
                                8.0, // Consistent with transparent list design
                          ),
                          child: Row(
                            children: [
                              // Icon Wrapper
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: tx.isExpense
                                      ? AppColors.borderTonal.withOpacity(0.2)
                                      : AppColors.successGreenBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  tx.isExpense
                                      ? Icons.local_cafe_rounded
                                      : Icons
                                            .work_rounded, // Random matching shapes for mock
                                  color: tx.isExpense
                                      ? AppColors.textSecondary
                                      : AppColors.successGreen,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 16),

                              // Middle details
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: AppColors.primaryDarkSlate,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${tx.categoryName}, ${DateFormat('hh:mm a').format(tx.date)}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Amount
                              Text(
                                '${tx.isExpense ? '-' : '+'}${currency.format(tx.amount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: tx.isExpense
                                      ? AppColors.expenseRed.withOpacity(0.8)
                                      : AppColors.successGreen,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      childCount: transactions.length > 4
                          ? 4
                          : transactions.length, // Show up to 4 like the mock
                    ),
                  ),

            // Extra padding to scroll nicely behind floating bottom bar
            const SliverToBoxAdapter(child: SizedBox(height: 140)),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    String label,
    String amount,
    IconData icon,
    double progressRatio,
    Color progressColor,
    Color bgFill,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.borderTonal.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.textSecondary, size: 16),
          ),
          const SizedBox(height: 16),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount,
              style: const TextStyle(
                color: AppColors.primaryDarkSlate,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Progress Bar
          Container(
            height: 4,
            width: double.infinity,
            decoration: BoxDecoration(
              color: bgFill.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progressRatio,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: progressColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
