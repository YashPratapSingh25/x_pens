import 'dart:math';
import 'package:x_pens/framework/repository/transaction_model.dart';

enum AnomalyType { amount, frequency, time }

class AnomalyResult {
  final TransactionModel transaction;
  final AnomalyType type;
  final String reason;

  AnomalyResult(this.transaction, this.type, this.reason);
}

class AnomalyDetectionService {
  static List<AnomalyResult> detectAnomalies(List<TransactionModel> transactions, List<String> ignoredIds) {
    List<AnomalyResult> anomalies = [];
    
    if (transactions.isEmpty) return anomalies;

    // Sort transactions chronologically
    final sortedTx = List<TransactionModel>.from(transactions)
      ..sort((a, b) => a.date.compareTo(b.date));
      
    // 1. AMOUNT ANOMALIES
    Map<String, List<TransactionModel>> categoryGroups = {};
    for (var tx in sortedTx) {
      final key = '${tx.categoryName}_${tx.isExpense}';
      if (!categoryGroups.containsKey(key)) {
        categoryGroups[key] = [];
      }
      categoryGroups[key]!.add(tx);
    }
    
    for (var group in categoryGroups.entries) {
      final txs = group.value;
      if (txs.length < 5) continue; // Need minimum data points for standard deviation
      
      double mean = txs.map((t) => t.amount).reduce((a, b) => a + b) / txs.length;
      double variance = txs.map((t) => pow(t.amount - mean, 2)).reduce((a, b) => a + b) / txs.length;
      double stdDev = sqrt(variance);
      
      for (var tx in txs) {
        if (ignoredIds.contains(tx.id)) continue;
        
        if (stdDev > 0) {
          double zScore = (tx.amount - mean).abs() / stdDev;
          // Z-Score > 2.5 indicates top ~1% extremity.
          // Also check if the amount is at least 1.5x larger than mean to avoid flagging small variations.
          if (zScore > 2.5 && tx.amount > mean * 1.5) {
            anomalies.add(AnomalyResult(
              tx, 
              AnomalyType.amount, 
              'Unusually high ${tx.isExpense ? "expense" : "income"} compared to your recent average in this category.'
            ));
          }
        }
      }
    }
    
    // 2. FREQUENCY ANOMALIES
    Map<String, List<TransactionModel>> dayGroups = {};
    for (var tx in sortedTx) {
      if (ignoredIds.contains(tx.id)) continue;
      String dayKey = '${tx.date.year}-${tx.date.month}-${tx.date.day}';
      if (!dayGroups.containsKey(dayKey)) dayGroups[dayKey] = [];
      dayGroups[dayKey]!.add(tx);
    }
    
    if (dayGroups.length > 5) {
      List<int> counts = dayGroups.values.map((v) => v.length).toList();
      double meanCount = counts.reduce((a, b) => a + b) / counts.length;
      double varCount = counts.map((c) => pow(c - meanCount, 2)).reduce((a, b) => a + b) / counts.length;
      double stdDevCount = sqrt(varCount);
      
      for (var group in dayGroups.entries) {
        if (stdDevCount > 0) {
          double zScore = (group.value.length - meanCount) / stdDevCount;
          // If the user has more than 2.5 std devs of transactions today AND they made more than 4 items.
          if (zScore > 2.5 && group.value.length > 4) {
            for (var tx in group.value) {
              if (!anomalies.any((a) => a.transaction.id == tx.id)) {
                anomalies.add(AnomalyResult(
                  tx,
                  AnomalyType.frequency,
                  'High frequency activity: You recorded a burst of transactions on this day.'
                ));
              }
            }
          }
        }
      }
    }
    
    // 3. TIME ANOMALIES
    // If the user typically doesn't spend between 1 AM and 5 AM.
    int lateNightCount = 0;
    for (var tx in sortedTx) {
      if (tx.date.hour >= 1 && tx.date.hour <= 5) lateNightCount++;
    }
    
    // Only flag late-night spending if it's genuinely 'unusual' relative to standard usage (< 10% of total activity)
    if (sortedTx.length > 10 && (lateNightCount / sortedTx.length) < 0.1) {
      for (var tx in sortedTx) {
        if (ignoredIds.contains(tx.id)) continue;
        if (tx.date.hour >= 1 && tx.date.hour <= 5) {
          if (!anomalies.any((a) => a.transaction.id == tx.id)) {
            anomalies.add(AnomalyResult(
              tx,
              AnomalyType.time,
              'Unusual operation time: Recorded late at night (between 1AM and 5AM).'
            ));
          }
        }
      }
    }

    // Sort descending by date (most recent first)
    anomalies.sort((a, b) => b.transaction.date.compareTo(a.transaction.date));
    
    return anomalies;
  }
}
