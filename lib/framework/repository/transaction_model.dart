import 'package:hive/hive.dart';

part 'transaction_model.g.dart';

@HiveType(typeId: 0)
class TransactionModel extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  String description;

  @HiveField(3)
  double amount;

  @HiveField(4)
  bool isExpense;

  @HiveField(5)
  String categoryName;

  @HiveField(6)
  DateTime date;

  @HiveField(7)
  bool isRecurring;

  TransactionModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.amount,
    required this.isExpense,
    required this.categoryName,
    required this.date,
    this.isRecurring = false,
  });
}