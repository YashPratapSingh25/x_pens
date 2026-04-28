import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ReceiptData {
  final String? title;
  final double? amount;
  final String? category;

  ReceiptData({this.title, this.amount, this.category});
}

class ReceiptParser {
  static Future<ReceiptData> parseReceipt(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final RecognizedText recognizedText = await textRecognizer.processImage(
        inputImage,
      );

      String? merchantName;
      double maxAmount = 0.0;
      String? suggestedCategory;

      if (recognizedText.blocks.isNotEmpty) {
        // Assume the first block's first line is the merchant name
        merchantName = recognizedText.blocks.first.text.split('\n').first;
      }

      final amountRegex = RegExp(
        r'(?:Total|Amount).*?[:$£₹]?\s*(\d+(?:\.\d{2})?)',
        caseSensitive: false,
      );
      final rawNumberRegex = RegExp(r'[$£₹]?\s*(\d+\.\d{2})');

      for (final block in recognizedText.blocks) {
        final text = block.text;

        // Try precise total regex
        final match = amountRegex.firstMatch(text);
        if (match != null) {
          final val = double.tryParse(match.group(1)!);
          if (val != null && val > maxAmount) maxAmount = val;
        } else {
          // Fallback to finding the largest floating point number
          final matches = rawNumberRegex.allMatches(text);
          for (final m in matches) {
            final val = double.tryParse(m.group(1)!);
            if (val != null && val > maxAmount && val < 5000000)
              maxAmount = val; // reasonable cap
          }
        }

        // Category heuristic inference
        final lower = text.toLowerCase();
        if (suggestedCategory == null) {
          if (lower.contains('restaurant') ||
              lower.contains('food') ||
              lower.contains('cafe') ||
              lower.contains('kitchen')) {
            suggestedCategory = 'Food';
          } else if (lower.contains('taxi') ||
              lower.contains('uber') ||
              lower.contains('ola') ||
              lower.contains('transit')) {
            suggestedCategory = 'Transport';
          } else if (lower.contains('movie') ||
              lower.contains('cinema') ||
              lower.contains('theatre')) {
            suggestedCategory = 'Entertainment';
          }
        }
      }

      await textRecognizer.close();

      // Give title a fallback if blank
      if (merchantName != null && merchantName.length > 30) {
        merchantName = merchantName.substring(0, 30); // limit length
      }

      return ReceiptData(
        title: merchantName,
        amount: maxAmount > 0 ? maxAmount : null,
        category: suggestedCategory,
      );
    } catch (e) {
      await textRecognizer.close();
      print("OCR Error: $e");
      return ReceiptData();
    }
  }
}
