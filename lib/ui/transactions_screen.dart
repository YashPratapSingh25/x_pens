import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/utils/excel_exporter.dart';
import 'package:x_pens/ui/add_transactions_screen.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

enum FilterType { all, income, expense, anomalies }

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  FilterType _currentFilter = FilterType.all;

  Widget _buildFilterPill(String label, FilterType type) {
    final isSelected = _currentFilter == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentFilter = type;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.secondaryActionBlue
              : AppColors.borderTonal.withOpacity(0.3),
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

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(transactionProvider);
    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    final allAnomalies = provider.anomalies;

    // Apply the filter
    final filteredTransactions = provider.transactions.where((tx) {
      if (_currentFilter == FilterType.income) return !tx.isExpense;
      if (_currentFilter == FilterType.expense) return tx.isExpense;
      if (_currentFilter == FilterType.anomalies) {
        return allAnomalies.any((a) => a.transaction.id == tx.id);
      }
      return true; // FilterType.all
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.backgroundLightGray,
      appBar: AppBar(
        title: const Text(
          'Transactions',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: AppColors.backgroundLightGray,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.file_download_outlined,
              color: AppColors.primaryDarkSlate,
            ),
            tooltip: 'Export to Excel',
            onPressed: () async {
              if (filteredTransactions.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No transactions to export')),
                );
                return;
              }
              final filePath = await ExcelExporter.exportTransactions(
                filteredTransactions,
              );
              if (filePath != null && mounted) {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    icon: const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.successGreen,
                      size: 48,
                    ),
                    title: const Text(
                      'Export Successful',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDarkSlate,
                      ),
                    ),
                    content: const Text(
                      'Your transactions have been exported to the Downloads folder.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    actionsAlignment: MainAxisAlignment.center,
                    actions: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          OpenFilex.open(filePath);
                        },
                        icon: const Icon(Icons.folder_open_rounded),
                        label: const Text('Open'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryDarkSlate,
                          side: const BorderSide(color: AppColors.borderTonal),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Share.shareXFiles([
                            XFile(filePath),
                          ], text: 'My Transactions');
                        },
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.secondaryActionBlue,
                          foregroundColor: AppColors.primaryDarkSlate,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Pills List
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 8.0,
            ),
            child: Row(
              children: [
                _buildFilterPill('All', FilterType.all),
                _buildFilterPill('Income', FilterType.income),
                _buildFilterPill('Expense', FilterType.expense),
                _buildFilterPill('Alerts', FilterType.anomalies),
              ],
            ),
          ),

          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'All Transactions',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDarkSlate,
                  ),
                ),
                Text(
                  '${filteredTransactions.length} entries',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),

          // Transaction List
          Expanded(
            child: filteredTransactions.isEmpty
                ? Center(
                    child: Text(
                      'No transactions found.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 140),
                    itemCount: filteredTransactions.length,
                    itemBuilder: (context, index) {
                      final tx = filteredTransactions[index];

                      final anomalyMatches = allAnomalies
                          .where((a) => a.transaction.id == tx.id)
                          .toList();
                      final anomaly = anomalyMatches.isNotEmpty
                          ? anomalyMatches.first
                          : null;
                      final isAnomaly = anomaly != null;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Dismissible(
                          key: ValueKey(tx.id),
                          // Swipe Left to Right (EDIT)
                          background: Container(
                            decoration: BoxDecoration(
                              color: AppColors.successGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.only(left: 24),
                            child: const Icon(
                              Icons.edit_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          // Swipe Right to Left (DELETE)
                          secondaryBackground: Container(
                            decoration: BoxDecoration(
                              color: AppColors.expenseRed,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            child: const Icon(
                              Icons.delete_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          confirmDismiss: (direction) async {
                            if (direction == DismissDirection.startToEnd) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddTransactionScreen(
                                    existingTransaction: tx,
                                  ),
                                ),
                              );
                              return false;
                            } else if (direction ==
                                DismissDirection.endToStart) {
                              final bool? confirm = await showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  return AlertDialog(
                                    title: const Text("Delete Transaction"),
                                    content: const Text(
                                      "Are you sure you want to delete this?",
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(false),
                                        child: const Text("Cancel"),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(true),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.expenseRed,
                                        ),
                                        child: const Text("Delete"),
                                      ),
                                    ],
                                  );
                                },
                              );

                              if (confirm == true) {
                                ref
                                    .read(transactionProvider.notifier)
                                    .deleteTransaction(tx);
                                return true;
                              }
                              return false;
                            }
                            return false;
                          },

                          // --- THE CARD COMPONENT ---
                          child: InkWell(
                            onTap: isAnomaly
                                ? () {
                                    showDialog(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        title: Row(
                                          children: [
                                            const Icon(
                                              Icons.warning_amber_rounded,
                                              color: AppColors.expenseRed,
                                            ),
                                            const SizedBox(width: 10),
                                            const Text(
                                              'Anomaly Detected',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color:
                                                    AppColors.primaryDarkSlate,
                                                fontSize: 18,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.clip,
                                            ),
                                          ],
                                        ),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Reason:',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              anomaly.reason,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color:
                                                    AppColors.primaryDarkSlate,
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            const Text(
                                              'This transaction triggered an automated alert. If you believe this is correct, you can ignore this alert to remove it from the Alerts view.',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                                height: 1.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx),
                                            child: const Text(
                                              'Close',
                                              style: TextStyle(
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ),
                                          FilledButton(
                                            onPressed: () {
                                              ref
                                                  .read(
                                                    transactionProvider
                                                        .notifier,
                                                  )
                                                  .ignoreAnomaly(tx.id);
                                              Navigator.pop(ctx);
                                            },
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.secondaryActionBlue,
                                              foregroundColor:
                                                  AppColors.primaryDarkSlate,
                                            ),
                                            child: const Text(
                                              'Ignore Alert',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }
                                : null,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                color: isAnomaly
                                    ? AppColors.alertWarning
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  // Icon Wrapper
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isAnomaly
                                          ? AppColors.expenseRed.withOpacity(
                                              0.15,
                                            )
                                          : (tx.isExpense
                                                ? AppColors.borderTonal
                                                      .withOpacity(0.2)
                                                : AppColors.successGreen
                                                      .withOpacity(0.15)),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      isAnomaly
                                          ? Icons.warning_amber_rounded
                                          : (tx.isExpense
                                                ? Icons.shopping_bag_rounded
                                                : Icons
                                                      .account_balance_rounded), // Matching Apple Store/Wallet metaphors
                                      color: isAnomaly
                                          ? AppColors.expenseRed
                                          : (tx.isExpense
                                                ? AppColors.primaryDarkSlate
                                                : AppColors.successGreen),
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 16),

                                  // Details Middle Column
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          isAnomaly ? anomaly.reason : tx.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            color: isAnomaly
                                                ? AppColors.expenseRed
                                                : AppColors.primaryDarkSlate,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          tx.categoryName,
                                          style: TextStyle(
                                            color: isAnomaly
                                                ? AppColors.expenseRed
                                                      .withValues(alpha: 0.8)
                                                : AppColors.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          DateFormat(
                                            'MMM dd, yyyy • hh:mm a',
                                          ).format(tx.date),
                                          style: TextStyle(
                                            color: isAnomaly
                                                ? AppColors.expenseRed
                                                      .withValues(alpha: 0.6)
                                                : AppColors.textSecondary
                                                      .withValues(alpha: 0.75),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Trailing Status
                                  isAnomaly
                                      ? Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.expenseRed,
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              '${tx.isExpense ? '-' : '+'}${currency.format(tx.amount)}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                                color: tx.isExpense
                                                    ? AppColors.expenseRed
                                                    : AppColors.successGreen,
                                              ),
                                            ),
                                            // The text "DEBIT CARD" visually absent as agreed.
                                          ],
                                        ),
                                ],
                              ),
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
}
