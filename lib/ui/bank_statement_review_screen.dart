import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:x_pens/framework/utils/bank_statement_parser.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

// ─────────────────────────────────────────────────────────────────────────────
// State for each row in the review list
// ─────────────────────────────────────────────────────────────────────────────
class _ReviewRow {
  final StatementTransaction tx;
  bool selected;
  String title;
  String? categoryName;

  _ReviewRow({
    required this.tx,
    this.selected = true,
    required this.title,
    this.categoryName,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Entry-point widget  — call this from the FAB menu
// ─────────────────────────────────────────────────────────────────────────────
class BankStatementReviewScreen extends ConsumerStatefulWidget {
  const BankStatementReviewScreen({super.key});

  @override
  ConsumerState<BankStatementReviewScreen> createState() =>
      _BankStatementReviewScreenState();
}

class _BankStatementReviewScreenState
    extends ConsumerState<BankStatementReviewScreen> {
  // null  = not picked yet
  // []    = picked but nothing parsed
  List<_ReviewRow>? _rows;
  bool _isParsing = false;
  String? _errorMessage;

  // ── File pick + parse ─────────────────────────────────────────────────────

  Future<void> _pickAndParse() async {
    setState(() {
      _isParsing = true;
      _errorMessage = null;
      _rows = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        withData: true,
      );

      if (result == null || result.files.single.bytes == null) {
        setState(() => _isParsing = false);
        return;
      }

      final bytes = result.files.single.bytes!;
      final parsed = BankStatementParser.parse(bytes);

      final notifier = ref.read(transactionProvider.notifier);
      await notifier.ensureCategoryExists('Statement', true);
      await notifier.ensureCategoryExists('Statement', false);

      final rows = parsed.map((tx) {
        return _ReviewRow(
          tx: tx,
          title: _titleFromDesc(tx.description),
          categoryName: 'Statement',
          selected: true,
        );
      }).toList();

      setState(() {
        _rows = rows;
        _isParsing = false;
      });
    } on FormatException catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isParsing = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Unexpected error: $e';
        _isParsing = false;
      });
    }
  }

  // ── Save confirmed transactions ───────────────────────────────────────────

  Future<void> _save() async {
    final rows = _rows;
    if (rows == null) return;

    final selected = rows.where((r) => r.selected).toList();
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No transactions selected.')),
      );
      return;
    }

    final notifier = ref.read(transactionProvider.notifier);
    for (final row in selected) {
      final tx = TransactionModel(
        id: const Uuid().v4(),
        title: row.title.trim().isEmpty ? 'Bank Transaction' : row.title.trim(),
        description: row.tx.description,
        amount: row.tx.amount,
        isExpense: row.tx.isExpense,
        categoryName: row.categoryName ?? 'Uncategorised',
        date: row.tx.date,
      );
      await notifier.addTransaction(tx);
    }

    // ── Save the latest statement date as the SMS cutoff ─────────────────
    final latestDate = selected
        .map((r) => r.tx.date)
        .reduce((a, b) => a.isAfter(b) ? a : b);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'latest_statement_date',
      latestDate.toIso8601String(),
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${selected.length} transactions imported successfully.'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      Navigator.pop(context);
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _titleFromDesc(String desc) {
    // Take first meaningful segment before a slash, dash, or long number run
    var clean = desc.replaceAll(RegExp(r'\s+'), ' ').trim();
    clean = clean.split(RegExp(r'[/\-]')).first.trim();
    if (clean.length > 30) clean = clean.substring(0, 30);
    return clean;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final rows = _rows;

    return Scaffold(
      backgroundColor: AppColors.backgroundLightGray,
      appBar: AppBar(
        title: const Text(
          'Import Statement',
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
        actions: [
          if (rows != null && rows.isNotEmpty)
            TextButton(
              onPressed: _save,
              child: const Text(
                'Import',
                style: TextStyle(
                  color: AppColors.primaryDarkSlate,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(rows),
    );
  }

  Widget _buildBody(List<_ReviewRow>? rows) {
    if (_isParsing) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Parsing statement…'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorView(_errorMessage!);
    }

    if (rows == null) {
      return _buildPickerPrompt();
    }

    if (rows.isEmpty) {
      return _buildEmptyView();
    }

    return _buildReviewList(rows);
  }

  // ── Empty state: pick file ────────────────────────────────────────────────
  Widget _buildPickerPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.secondaryActionBlue,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.upload_file_rounded,
                size: 48,
                color: AppColors.primaryDarkSlate,
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Import Bank Statement',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryDarkSlate,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text(
              'Upload an Excel (.xlsx) statement exported from your bank app. Transactions will be shown for your review before saving.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _pickAndParse,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text(
                  'Choose File',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDarkSlate,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Error view ────────────────────────────────────────────────────────────
  Widget _buildErrorView(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.expenseRed),
            const SizedBox(height: 20),
            const Text(
              'Could Not Parse File',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDarkSlate,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            OutlinedButton.icon(
              onPressed: _pickAndParse,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Try Another File'),
            ),
          ],
        ),
      ),
    );
  }

  // ── No transactions found ─────────────────────────────────────────────────
  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.inbox_rounded, size: 64, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          const Text(
            'No transactions found',
            style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _pickAndParse,
            child: const Text('Try Another File'),
          ),
        ],
      ),
    );
  }

  // ── Review list ───────────────────────────────────────────────────────────
  Widget _buildReviewList(List<_ReviewRow> rows) {
    final provider = ref.watch(transactionProvider);
    final expenseCats = provider.expenseCategories.map((c) => c.name).toList();
    final incomeCats = provider.incomeCategories.map((c) => c.name).toList();

    final selectedCount = rows.where((r) => r.selected).length;
    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);
    final dateFmt = DateFormat('dd MMM yyyy');

    return Column(
      children: [
        // ── Summary bar
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.primaryDarkSlate,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded, color: Colors.white70, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$selectedCount of ${rows.length} selected',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.secondaryActionBlue,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  setState(() {
                    final allSelected = rows.every((r) => r.selected);
                    for (final r in rows) {
                      r.selected = !allSelected;
                    }
                  });
                },
                child: Text(
                  rows.every((r) => r.selected) ? 'Deselect All' : 'Select All',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
        ),

        // ── Transaction rows
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            itemCount: rows.length,
            itemBuilder: (ctx, i) {
              final row = rows[i];
              final cats = row.tx.isExpense ? expenseCats : incomeCats;

              return _ReviewCard(
                row: row,
                categories: cats,
                currency: currency,
                dateFmt: dateFmt,
                onToggle: (val) => setState(() => row.selected = val ?? false),
                onTitleChanged: (val) => setState(() => row.title = val),
                onCategoryChanged: (val) => setState(() => row.categoryName = val),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Individual review card
// ─────────────────────────────────────────────────────────────────────────────
class _ReviewCard extends StatefulWidget {
  final _ReviewRow row;
  final List<String> categories;
  final NumberFormat currency;
  final DateFormat dateFmt;
  final ValueChanged<bool?> onToggle;
  final ValueChanged<String> onTitleChanged;
  final ValueChanged<String?> onCategoryChanged;

  const _ReviewCard({
    required this.row,
    required this.categories,
    required this.currency,
    required this.dateFmt,
    required this.onToggle,
    required this.onTitleChanged,
    required this.onCategoryChanged,
  });

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  late TextEditingController _titleCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.row.title);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final isExpense = row.tx.isExpense;
    final color = isExpense ? AppColors.expenseRed : AppColors.successGreen;

    return AnimatedOpacity(
      opacity: row.selected ? 1.0 : 0.45,
      duration: const Duration(milliseconds: 200),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: row.selected ? color.withValues(alpha: 0.3) : AppColors.borderTonal,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            // ── Header row: checkbox + amount + date
            ListTile(
              leading: Checkbox(
                value: row.selected,
                onChanged: widget.onToggle,
                activeColor: AppColors.primaryDarkSlate,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isExpense ? 'DEBIT' : 'CREDIT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: color,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    widget.currency.format(row.tx.amount),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                widget.dateFmt.format(row.tx.date),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.borderTonal),

            // ── Editable fields
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                children: [
                  // Title field
                  TextFormField(
                    controller: _titleCtrl,
                    enabled: row.selected,
                    onChanged: widget.onTitleChanged,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: 'Title',
                      labelStyle: const TextStyle(fontSize: 12),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.borderTonal),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Category dropdown (Disabled as per "Statement" category requirement)
                  DropdownButtonFormField<String>(
                    value: 'Statement',
                    items: const [
                      DropdownMenuItem(
                        value: 'Statement',
                        child: Text('Statement', style: TextStyle(fontSize: 13)),
                      )
                    ],
                    onChanged: null, // Disabled
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      labelStyle: const TextStyle(fontSize: 12),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.borderTonal),
                      ),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.borderTonal, style: BorderStyle.solid),
                      ),
                      fillColor: AppColors.backgroundLightGray.withValues(alpha: 0.5),
                      filled: true,
                    ),
                  ),
                ],
              ),
            ),

            // ── Description chip
            if (row.tx.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundLightGray,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      row.tx.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
