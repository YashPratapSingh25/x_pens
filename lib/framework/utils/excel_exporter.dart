import 'dart:io';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';

class ExcelExporter {
  static Future<String?> exportTransactions(
    List<TransactionModel> transactions,
  ) async {
    var excel = Excel.createExcel();
    Sheet sheetObject = excel['Transactions'];
    excel.delete('Sheet1');

    sheetObject.appendRow([
      TextCellValue('Title'),
      TextCellValue('Category'),
      TextCellValue('Amount'),
      TextCellValue('Type'),
      TextCellValue('Date'),
      TextCellValue('Description'),
      TextCellValue('Is Recurring'),
    ]);

    for (var tx in transactions) {
      sheetObject.appendRow([
        TextCellValue(tx.title),
        TextCellValue(tx.categoryName),
        DoubleCellValue(tx.amount),
        TextCellValue(tx.isExpense ? 'Expense' : 'Income'),
        TextCellValue(DateFormat('yyyy-MM-dd HH:mm').format(tx.date)),
        TextCellValue(tx.description),
        TextCellValue(tx.isRecurring ? 'Yes' : 'No'),
      ]);
    }

    var fileBytes = excel.save();
    if (fileBytes != null) {
      String? directoryPath;

      if (Platform.isAndroid) {
        final directory = Directory('/storage/emulated/0/Download');
        if (await directory.exists()) {
          directoryPath = directory.path;
        } else {
          final externalDir = await getExternalStorageDirectory();
          directoryPath = externalDir?.path;
        }
      } else {
        final docDir = await getApplicationDocumentsDirectory();
        directoryPath = docDir.path;
      }

      if (directoryPath == null) return null;

      final String fileName =
          'transactions_export_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final String filePath = '$directoryPath/$fileName';
      final File file = File(filePath);

      try {
        await file.writeAsBytes(fileBytes);
        return filePath;
      } catch (e) {
        final appDocDir = await getApplicationDocumentsDirectory();
        final fallbackPath = '${appDocDir.path}/$fileName';
        await File(fallbackPath).writeAsBytes(fileBytes);
        return fallbackPath;
      }
    }
    return null;
  }
}
