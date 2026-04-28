import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';

class SmsParser {
  static final _transactionKeywords = RegExp(
    r'debited|credited|spent|paid|withdrawn|received|added|deposited|transfer|Rs\.?|INR|USD',
    caseSensitive: false,
  );

  static final _amountRegex = RegExp(
    r'(?:Rs\.?|INR|USD|VND|€|£)\s*([\d,]+(?:\.\d{1,2})?)|([\d,]+(?:\.\d{1,2})?)\s*(?:Rs\.?|INR|USD|VND|€|£)',
    caseSensitive: false,
  );

  static final _debitRegex = RegExp(
    r'debited|spent|paid|withdrawn|sent|transfer to',
    caseSensitive: false,
  );

  static final _creditRegex = RegExp(
    r'credited|received|added|deposited|transfer from',
    caseSensitive: false,
  );

  static final _dateRegexes = [
    RegExp(
      r'(\d{1,2})-(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)-(\d{2,4})',
      caseSensitive: false,
    ),
    RegExp(r'(\d{1,2})/(?:\d{1,2})/(\d{2,4})'),
    RegExp(r'(\d{1,2})-(?:\d{1,2})-(\d{2,4})'),
  ];

  static final _merchantRegex = RegExp(
    r'(?:at|to|from)\s+([A-Za-z0-9&\s]+?)(?:\s+(?:on|via|using)|[.,]|$)',
    caseSensitive: false,
  );

  static TransactionModel? parseSms(String smsBody, DateTime smsDate) {
    if (!_transactionKeywords.hasMatch(smsBody)) return null;

    final amountMatch = _amountRegex.firstMatch(smsBody);
    if (amountMatch == null) return null;

    final amountStr = (amountMatch.group(1) ?? amountMatch.group(2) ?? '0')
        .replaceAll(',', '');
    final amount = double.tryParse(amountStr) ?? 0.0;

    if (amount <= 0) return null;

    bool isExpense = true;
    if (_creditRegex.hasMatch(smsBody)) {
      isExpense = false;
    } else if (_debitRegex.hasMatch(smsBody)) {
      isExpense = true;
    }

    DateTime? transactionDate;
    for (var regex in _dateRegexes) {
      final match = regex.firstMatch(smsBody);
      if (match != null) {
        try {
          String dateStr = match.group(0)!;
          if (dateStr.contains('-') && RegExp(r'[a-zA-Z]').hasMatch(dateStr)) {
            transactionDate = DateFormat('dd-MMM-yy').parse(dateStr);
          } else if (dateStr.contains('-')) {
            transactionDate = DateFormat('dd-MM-yyyy').parse(dateStr);
          } else if (dateStr.contains('/')) {
            transactionDate = DateFormat('dd/MM/yyyy').parse(dateStr);
          }
        } catch (e) {}
        break;
      }
    }

    transactionDate ??= smsDate;

    String title = "";
    final merchantMatch = _merchantRegex.firstMatch(smsBody);
    if (merchantMatch != null && merchantMatch.groupCount >= 1) {
      title = merchantMatch.group(1)!.trim();
    }

    if (title.isEmpty) {
      title = isExpense ? "Expense Alert" : "Income Alert";
    }

    final hashBytes = utf8.encode(smsBody);
    final deterministicId = md5.convert(hashBytes).toString();

    return TransactionModel(
      id: deterministicId,
      title: title,
      amount: amount,
      isExpense: isExpense,
      categoryName: "SMS Transaction",
      date: transactionDate,
      description: smsBody,
    );
  }
}
