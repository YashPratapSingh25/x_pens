import 'package:excel/excel.dart';
import 'package:intl/intl.dart';

/// Lightweight DTO representing a parsed row from a bank statement.
class StatementTransaction {
  final String description;
  final double amount;
  final bool isExpense; // true = debit, false = credit
  final DateTime date;

  const StatementTransaction({
    required this.description,
    required this.amount,
    required this.isExpense,
    required this.date,
  });
}

class BankStatementParser {
  // ── Column-name hints (case-insensitive) ─────────────────────────────────
  static const _dateHints = ['date', 'txn date', 'transaction date', 'value date', 'posting date'];
  static const _descHints = ['description', 'narration', 'particulars', 'details', 'remarks', 'ref no'];
  static const _debitHints = ['debit', 'withdrawal', 'dr', 'debit amount', 'withdrawals'];
  static const _creditHints = ['credit', 'deposit', 'cr', 'credit amount', 'deposits'];
  static const _amountHints = ['amount', 'transaction amount', 'txn amount'];
  static const _typeHints = ['type', 'dr/cr', 'txn type', 'transaction type'];

  /// Parses an Excel file (raw bytes). 
  /// Handles encryption alerts and incorrect file formats.
  static List<StatementTransaction> parse(List<int> bytes) {
    // 1. Check for Encryption / Password Protection
    if (_isEncrypted(bytes)) {
      throw const FormatException(
        'This file is password protected. Please remove the password before uploading.',
      );
    }

    Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (e) {
      throw const FormatException(
        'Unable to read the file format. Ensure it is a valid .xlsx or .xls file.',
      );
    }

    // 2. Iterate sheets to find a valid transaction table
    for (final sheetName in excel.tables.keys) {
      final sheet = excel.tables[sheetName];
      if (sheet == null || sheet.rows.isEmpty) continue;

      final result = _parseSheet(sheet);
      if (result != null && result.isNotEmpty) return result;
    }

    throw const FormatException(
      'Could not find a transaction table in this file.\n'
      'Please ensure the file contains columns for Date and Amount/Debit/Credit.',
    );
  }

  static List<StatementTransaction>? _parseSheet(Sheet sheet) {
    int? headerRow;
    Map<String, int> colMap = {};

    for (int r = 0; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      final cells = row.map((c) => _cellStr(c).toLowerCase().trim()).toList();
      final matches = <String, int>{};

      for (int c = 0; c < cells.length; c++) {
        final cell = cells[c];
        if (_anyMatch(cell, _dateHints)) matches['date'] = c;
        if (_anyMatch(cell, _descHints)) matches['desc'] = c;
        if (_anyMatch(cell, _debitHints)) matches['debit'] = c;
        if (_anyMatch(cell, _creditHints)) matches['credit'] = c;
        if (_anyMatch(cell, _amountHints)) matches['amount'] = c;
        if (_anyMatch(cell, _typeHints)) matches['type'] = c;
      }

      // Valid header requires Date AND (Debit/Credit OR Amount)
      if (matches.containsKey('date') &&
          (matches.containsKey('debit') || matches.containsKey('credit') || matches.containsKey('amount'))) {
        headerRow = r;
        colMap = matches;
        break;
      }
    }

    if (headerRow == null) return null;

    final transactions = <StatementTransaction>[];

    // Start parsing from the row immediately after the header
    for (int r = headerRow + 1; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      if (row.every((c) => _cellStr(c).trim().isEmpty)) continue;

      final tx = _parseRow(row, colMap);
      if (tx != null) transactions.add(tx);
    }

    return transactions;
  }

  static StatementTransaction? _parseRow(List<Data?> row, Map<String, int> colMap) {
    // ── Date ──
    final dateStr = _get(row, colMap['date']);
    final date = _parseDate(dateStr);
    if (date == null) return null;

    // ── Description ──
    final desc = _get(row, colMap['desc']).trim();
    final description = desc.isEmpty ? 'Bank Transaction' : desc;

    // ── Amount Logic ──
    double amount = 0;
    bool isExpense = true;

    if (colMap.containsKey('debit') || colMap.containsKey('credit')) {
      final debitVal = _parseAmount(_get(row, colMap['debit']));
      final creditVal = _parseAmount(_get(row, colMap['credit']));

      if (debitVal != null && debitVal > 0) {
        amount = debitVal;
        isExpense = true;
      } else if (creditVal != null && creditVal > 0) {
        amount = creditVal;
        isExpense = false;
      } else {
        return null; // Skip balance-only rows or empty rows
      }
    } else if (colMap.containsKey('amount')) {
      final amtVal = _parseAmount(_get(row, colMap['amount']));
      if (amtVal == null || amtVal == 0) return null;
      
      amount = amtVal.abs();
      
      if (colMap.containsKey('type')) {
        final typeStr = _get(row, colMap['type']).toLowerCase();
        isExpense = typeStr.contains('dr') || typeStr.contains('debit') || amtVal < 0;
      } else {
        isExpense = amtVal < 0; // Default: negative is expense
      }
    }

    return StatementTransaction(
      description: description,
      amount: amount,
      isExpense: isExpense,
      date: date,
    );
  }

  // ── Utility Helpers ──

  static bool _anyMatch(String cell, List<String> hints) => hints.any((h) => cell.contains(h));

  static String _get(List<Data?> row, int? colIndex) {
    if (colIndex == null || colIndex >= row.length) return '';
    return _cellStr(row[colIndex]);
  }

  static String _cellStr(Data? cell) => cell?.value?.toString() ?? '';

  static bool _isEncrypted(List<int> bytes) {
    if (bytes.length < 8) return false;
    // Check for OLECF header (standard for encrypted MS Office docs)
    // D0 CF 11 E0 A1 B1 1A E1
    final oleHeader = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
    bool matchesOle = true;
    for (int i = 0; i < 8; i++) {
      if (bytes[i] != oleHeader[i]) {
        matchesOle = false;
        break;
      }
    }
    // If it's OLE and not a standard ZIP (XLSX starts with PK / 0x50 0x4B), it's likely encrypted
    return matchesOle || (bytes[0] != 0x50 || bytes[1] != 0x4B);
  }

  static double? _parseAmount(String raw) {
    // Strips currency symbols and commas, keeps decimals and minus signs
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned);
  }

  static final _dateFormats = [
    DateFormat('dd/MM/yyyy'), DateFormat('dd-MM-yyyy'),
    DateFormat('dd/MM/yy'), DateFormat('dd-MM-yy'),
    DateFormat('MM/dd/yyyy'), DateFormat('yyyy-MM-dd'),
    DateFormat('dd-MMM-yyyy'), DateFormat('dd MMM yyyy'),
  ];

  static DateTime? _parseDate(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    final numericVal = double.tryParse(cleaned);
    if (numericVal != null && numericVal > 30000 && numericVal < 100000) {
      // Fix Excel 1900 Leap Year Bug
      int days = numericVal.toInt();
      DateTime baseDate = DateTime(1899, 12, 30);
      return days < 61 ? baseDate.add(Duration(days: days)) : baseDate.add(Duration(days: days - 1));
    }

    for (final fmt in _dateFormats) {
      try { return fmt.parseStrict(cleaned); } catch (_) {}
    }
    return null;
  }
}