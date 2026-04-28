import 'package:hive/hive.dart';

part 'user_model.g.dart';

@HiveType(typeId: 1)
class UserModel extends HiveObject {
  @HiveField(0)
  String name;

  @HiveField(1)
  double walletAmount;

  @HiveField(2)
  double dailyLimit;

  UserModel({
    required this.name,
    required this.walletAmount,
    required this.dailyLimit
  });
}