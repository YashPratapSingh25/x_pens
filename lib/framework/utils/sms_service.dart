import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:x_pens/framework/utils/sms_parser.dart';

class SmsService {
  static final SmsQuery query = SmsQuery();

  static Future<void> requestPermissionsAndScan(
    Function(TransactionModel) onTransactionExtracted,
  ) async {
    var status = await Permission.sms.status;
    if (status.isDenied) {
      status = await Permission.sms.request();
    }

    if (status.isGranted) {
      List<SmsMessage> messages = await query.querySms(
        kinds: [SmsQueryKind.inbox],
        count: 50,
      );

      for (var message in messages) {
        if (message.body == null || message.date == null) continue;

        final transaction = SmsParser.parseSms(message.body!, message.date!);
        if (transaction != null) {
          onTransactionExtracted(transaction);
        }
      }
    }
  }
}
