import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:x_pens/framework/repository/category_model.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:x_pens/framework/repository/user_model.dart';
import 'package:x_pens/framework/utils/anomaly_service.dart';

// The Riverpod Provider targeting our ChangeNotifier
final transactionProvider = ChangeNotifierProvider<TransactionNotifier>((ref) {
  return TransactionNotifier();
});

class TransactionNotifier extends ChangeNotifier {
  final Box<TransactionModel> _transactionBox = Hive.box<TransactionModel>('transactions');
  final Box<UserModel> _userBox = Hive.box<UserModel>('user');
  final Box<CategoryModel> _categoryBox = Hive.box<CategoryModel>('categories');
  final Box<String> _ignoredAnomaliesBox = Hive.box<String>('ignored_anomalies');
  
  List<TransactionModel> get transactions => _transactionBox.values.toList()..sort((a, b) => b.date.compareTo(a.date));
  
  UserModel? get currentUser => _userBox.isNotEmpty ? _userBox.getAt(0) : null;

  List<CategoryModel> get categories => _categoryBox.values.toList();
  List<CategoryModel> get expenseCategories => categories.where((c) => c.isExpense).toList();
  List<CategoryModel> get incomeCategories => categories.where((c) => !c.isExpense).toList();

  List<String> get ignoredAnomalies => _ignoredAnomaliesBox.values.toList();
  List<AnomalyResult> get anomalies => AnomalyDetectionService.detectAnomalies(transactions, ignoredAnomalies);

  Future<void> ignoreAnomaly(String transactionId) async {
    await _ignoredAnomaliesBox.add(transactionId);
    notifyListeners();
  }

  // Initialize User (For Onboarding)
  Future<void> saveUser(String name, double initialWallet, double dailyLimit) async {
    final user = UserModel(
      name: name, 
      walletAmount: initialWallet, 
      dailyLimit: dailyLimit, // Pass it to the model
    );
    
    if (_userBox.isEmpty) {
      await _userBox.add(user);
    } else {
      await _userBox.putAt(0, user);
    }
    notifyListeners();
  }

  // Call this right after a user completes onboarding or when the app starts
  Future<void> initializeDefaultCategories() async {
    if (_categoryBox.isEmpty) {
      final defaults = [
        CategoryModel(id: '1', name: 'Food', isExpense: true),
        CategoryModel(id: '2', name: 'Transport', isExpense: true),
        CategoryModel(id: '3', name: 'Entertainment', isExpense: true),
        CategoryModel(id: '4', name: 'Salary', isExpense: false),
        CategoryModel(id: '5', name: 'Freelance', isExpense: false),
      ];
      await _categoryBox.addAll(defaults);
      notifyListeners();
    }
  }

  /// Ensures a category with the given name and type exists. 
  /// Returns the name of the category.
  Future<String> ensureCategoryExists(String name, bool isExpense) async {
    final existing = _categoryBox.values.any((c) => c.name == name && c.isExpense == isExpense);
    if (!existing) {
      final newCat = CategoryModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        isExpense: isExpense,
      );
      await addCategory(newCat);
    }
    return name;
  }

  // Add, Update, Delete methods for Categories
  Future<void> addCategory(CategoryModel category) async {
    await _categoryBox.add(category);
    notifyListeners();
  }

  Future<void> updateCategory(CategoryModel oldCategory, CategoryModel newCategory) async {
    await _categoryBox.put(oldCategory.key, newCategory);
    
    // Cascade update to all associated transactions
    final affectedTransactions = _transactionBox.values.where((tx) => tx.categoryName == oldCategory.name).toList();
    for (final tx in affectedTransactions) {
      final updatedTx = TransactionModel(
        id: tx.id,
        title: tx.title,
        description: tx.description,
        amount: tx.amount,
        isExpense: newCategory.isExpense, 
        categoryName: newCategory.name,
        date: tx.date,
        isRecurring: tx.isRecurring,
      );
      
      // Update wallet if the expense flag changed
      _updateWallet(tx.amount, tx.isExpense, isAdding: false);
      await _transactionBox.put(tx.key, updatedTx);
      _updateWallet(updatedTx.amount, updatedTx.isExpense, isAdding: true);
    }
    
    notifyListeners();
  }

  Future<void> deleteCategory(CategoryModel category) async {
    await category.delete();
    notifyListeners();
  }

  // Add Transaction & Update Wallet
  Future<void> addTransaction(TransactionModel transaction) async {
    await _transactionBox.add(transaction);
    _updateWallet(transaction.amount, transaction.isExpense, isAdding: true);
    notifyListeners();
  }

  // Update Transaction (Fixed for safe filtering)
  Future<void> updateTransaction(TransactionModel oldTx, TransactionModel newTx) async {
    // Revert old wallet amount
    _updateWallet(oldTx.amount, oldTx.isExpense, isAdding: false);
    
    // Save new data to the exact same Hive key
    await _transactionBox.put(oldTx.key, newTx);
    
    // Apply new wallet amount
    _updateWallet(newTx.amount, newTx.isExpense, isAdding: true);
    notifyListeners();
  }

  // Delete Transaction (Fixed for safe filtering)
  Future<void> deleteTransaction(TransactionModel transaction) async {
    _updateWallet(transaction.amount, transaction.isExpense, isAdding: false);
    await transaction.delete(); // HiveObject's built-in safe delete
    notifyListeners();
  }

  // Helper to adjust wallet balance
  void _updateWallet(double amount, bool isExpense, {required bool isAdding}) {
    final user = currentUser;
    if (user != null) {
      if (isAdding) {
        user.walletAmount += isExpense ? -amount : amount;
      } else {
        // Reversing the action (e.g., when deleting a transaction)
        user.walletAmount += isExpense ? amount : -amount;
      }
      user.save(); // HiveObject method to save changes
    }
  }
}