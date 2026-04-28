import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  String _selectedPeriod = 'Week';

  // A curated set of distinct colors for category breakdown
  static const List<Color> _categoryColors = [
    Color(0xFF1A2B3C), // primaryDarkSlate
    Color(0xFF2E7D32), // successGreen
    Color(0xFFD32F2F), // expenseRed
    Color(0xFF1565C0), // deep blue
    Color(0xFF6A1B9A), // deep purple
    Color(0xFFE65100), // deep orange
    Color(0xFF00695C), // teal
    Color(0xFF4E342E), // brown
  ];

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(transactionProvider);
    final transactions = provider.transactions;

    final now = DateTime.now();
    final DateTime startDate;
    if (_selectedPeriod == 'Week') {
      startDate = now.subtract(const Duration(days: 6));
    } else if (_selectedPeriod == 'Month') {
      startDate = DateTime(now.year, now.month, 1);
    } else {
      startDate = DateTime(now.year, 1, 1); // This Year
    }

    final periodTransactions = transactions.where((tx) {
      final txDate = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final sDate = DateTime(startDate.year, startDate.month, startDate.day);
      final nDate = DateTime(now.year, now.month, now.day);
      return txDate.compareTo(sDate) >= 0 && txDate.compareTo(nDate) <= 0;
    }).toList();

    double totalIncome = 0;
    double totalExpense = 0;
    for (var tx in periodTransactions) {
      if (tx.isExpense) {
        totalExpense += tx.amount;
      } else {
        totalIncome += tx.amount;
      }
    }

    // Category spending breakdown (expense only)
    final Map<String, double> categoryExpenses = {};
    for (var tx in periodTransactions.where((t) => t.isExpense)) {
      categoryExpenses[tx.categoryName] =
          (categoryExpenses[tx.categoryName] ?? 0) + tx.amount;
    }

    // Sort by highest to lowest
    final sortedCategories = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.backgroundLightGray,
      appBar: AppBar(
        title: const Text(
          'Analytics',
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 140),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- PERIOD FILTER PILLS ---
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterPill('Week', 'Last 7 Days'),
                  const SizedBox(width: 8),
                  _buildFilterPill('Month', 'This Month'),
                  const SizedBox(width: 8),
                  _buildFilterPill('Year', 'This Year'),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // --- INCOME / EXPENSE SUMMARY CARDS ---
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    'Total Income',
                    totalIncome,
                    AppColors.successGreen,
                    AppColors.successGreenBg,
                    Icons.arrow_downward_rounded,
                    currency,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildSummaryCard(
                    'Total Spent',
                    totalExpense,
                    AppColors.expenseRed,
                    AppColors.alertWarning,
                    Icons.arrow_upward_rounded,
                    currency,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // --- BAR CHART ---
            const Text(
              'Cash Flow',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryDarkSlate,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedPeriod == 'Week'
                  ? 'Last 7 days'
                  : _selectedPeriod == 'Month'
                      ? 'This month'
                      : 'This year',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                height: 220,
                child: _selectedPeriod == 'Year'
                    ? _buildYearBarChart(periodTransactions, now)
                    : _buildBarChart(periodTransactions, startDate, now),
              ),
            ),

            // --- Legend ---
            const SizedBox(height: 16),
            Row(
              children: [
                _buildLegendDot(AppColors.successGreen, 'Income'),
                const SizedBox(width: 24),
                _buildLegendDot(AppColors.expenseRed, 'Expense'),
              ],
            ),
            const SizedBox(height: 36),

            // --- SPENDING BREAKDOWN BY CATEGORY ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Spending Breakdown',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDarkSlate,
                  ),
                ),
                if (sortedCategories.isNotEmpty)
                  Text(
                    '${sortedCategories.length} categories',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            if (sortedCategories.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'No expenses found in this period.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  itemCount: sortedCategories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 20),
                  itemBuilder: (context, index) {
                    final entry = sortedCategories[index];
                    final ratio = totalExpense > 0
                        ? (entry.value / totalExpense).clamp(0.0, 1.0)
                        : 0.0;
                    final color = _categoryColors[index % _categoryColors.length];
                    final pct = (ratio * 100).toStringAsFixed(0);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.primaryDarkSlate,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Text(
                                  currency.format(entry.value),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: AppColors.primaryDarkSlate,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Progress bar
                        LayoutBuilder(
                          builder: (context, constraints) {
                            return Stack(
                              children: [
                                Container(
                                  height: 6,
                                  width: constraints.maxWidth,
                                  decoration: BoxDecoration(
                                    color: AppColors.borderTonal,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Container(
                                  height: 6,
                                  width: constraints.maxWidth * ratio,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterPill(String value, String label) {
    final isSelected = _selectedPeriod == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedPeriod = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.secondaryActionBlue
              : AppColors.borderTonal.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? AppColors.primaryDarkSlate
                : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    double amount,
    Color accentColor,
    Color bgColor,
    IconData icon,
    NumberFormat currency,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 16),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              currency.format(amount),
              style: TextStyle(
                color: accentColor,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildBarChart(
    List<TransactionModel> transactions,
    DateTime startDate,
    DateTime endDate,
  ) {
    final List<BarChartGroupData> barGroups = [];

    for (int i = 0; i < 7; i++) {
      final targetDate = endDate.subtract(Duration(days: 6 - i));
      double dailyIncome = 0;
      double dailyExpense = 0;

      for (var tx in transactions) {
        if (tx.date.year == targetDate.year &&
            tx.date.month == targetDate.month &&
            tx.date.day == targetDate.day) {
          if (tx.isExpense) {
            dailyExpense += tx.amount;
          } else {
            dailyIncome += tx.amount;
          }
        }
      }

      barGroups.add(
        BarChartGroupData(
          x: i,
          barsSpace: 4,
          barRods: [
            BarChartRodData(
              toY: dailyIncome,
              color: AppColors.successGreen,
              width: 10,
              borderRadius: BorderRadius.circular(4),
            ),
            BarChartRodData(
              toY: dailyExpense,
              color: AppColors.expenseRed,
              width: 10,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: _getMaxY(barGroups) * 1.25,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.primaryDarkSlate,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final currency =
                  NumberFormat.currency(symbol: '₹', decimalDigits: 0);
              return BarTooltipItem(
                currency.format(rod.toY),
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                final date = endDate.subtract(Duration(days: 6 - value.toInt()));
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    DateFormat('E').format(date),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: _getMaxY(barGroups) / 4,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppColors.borderTonal,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: barGroups,
      ),
    );
  }

  double _getMaxY(List<BarChartGroupData> barGroups) {
    double max = 0;
    for (var group in barGroups) {
      for (var rod in group.barRods) {
        if (rod.toY > max) max = rod.toY;
      }
    }
    return max == 0 ? 1000 : max;
  }

  /// Monthly bar chart for the Year view (Jan–current month)
  Widget _buildYearBarChart(List<TransactionModel> transactions, DateTime now) {
    final List<BarChartGroupData> barGroups = [];
    final int currentMonth = now.month;

    for (int m = 1; m <= currentMonth; m++) {
      double monthIncome = 0;
      double monthExpense = 0;

      for (var tx in transactions) {
        if (tx.date.year == now.year && tx.date.month == m) {
          if (tx.isExpense) {
            monthExpense += tx.amount;
          } else {
            monthIncome += tx.amount;
          }
        }
      }

      barGroups.add(
        BarChartGroupData(
          x: m - 1,
          barsSpace: 4,
          barRods: [
            BarChartRodData(
              toY: monthIncome,
              color: AppColors.successGreen,
              width: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            BarChartRodData(
              toY: monthExpense,
              color: AppColors.expenseRed,
              width: 8,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );
    }

    const monthLabels = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: _getMaxY(barGroups) * 1.25,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.primaryDarkSlate,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);
              return BarTooltipItem(
                currency.format(rod.toY),
                const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= monthLabels.length) return const SizedBox();
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    monthLabels[idx],
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: _getMaxY(barGroups) / 4,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppColors.borderTonal,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: barGroups,
      ),
    );
  }
}