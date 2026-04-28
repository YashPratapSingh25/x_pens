import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/repository/category_model.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class ManageCategoriesScreen extends ConsumerStatefulWidget {
  const ManageCategoriesScreen({super.key});

  @override
  ConsumerState<ManageCategoriesScreen> createState() => _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends ConsumerState<ManageCategoriesScreen> {
  // Method to show the Add/Edit Dialog
  void _showCategoryDialog(BuildContext context, bool isExpense, {CategoryModel? existingCategory}) {
    final TextEditingController nameController = TextEditingController(text: existingCategory?.name ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(existingCategory == null ? 'New Category' : 'Edit Category'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Category Name',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty ? 'Enter a name' : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  final notifier = ref.read(transactionProvider.notifier);
                  
                  if (existingCategory != null) {
                    final updated = CategoryModel(
                      id: existingCategory.id,
                      name: nameController.text.trim(),
                      isExpense: isExpense,
                    );
                    notifier.updateCategory(existingCategory, updated);
                  } else {
                    final newCategory = CategoryModel(
                      id: const Uuid().v4(),
                      name: nameController.text.trim(),
                      isExpense: isExpense,
                    );
                    notifier.addCategory(newCategory);
                  }
                  Navigator.pop(context);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(transactionProvider);
    final colors = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          title: const Text('Manage Categories', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: colors.surface,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Expenses'),
              Tab(text: 'Income'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildCategoryList(provider.expenseCategories, true, colors),
            _buildCategoryList(provider.incomeCategories, false, colors),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryList(List<CategoryModel> categories, bool isExpense, ColorScheme colors) {
    if (categories.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('No categories found.', style: TextStyle(color: colors.outline)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _showCategoryDialog(context, isExpense),
              icon: const Icon(Icons.add),
              label: const Text('Add First Category'),
            )
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: categories.length + 1, // +1 for the "Add New" button at the bottom
      itemBuilder: (context, index) {
        if (index == categories.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: OutlinedButton.icon(
              onPressed: () => _showCategoryDialog(context, isExpense),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add New Category'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: BorderSide(color: colors.primary.withOpacity(0.5)),
              ),
            ),
          );
        }

        final category = categories[index];
        return Card(
          elevation: 0,
          color: colors.surfaceContainerHighest.withOpacity(0.3),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isExpense
                    ? AppColors.alertWarning
                    : AppColors.successGreenBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                isExpense ? Icons.shopping_bag_rounded : Icons.account_balance_rounded,
                color: isExpense ? AppColors.expenseRed : AppColors.successGreen,
                size: 24,
              ),
            ),
            title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.blue),
                  onPressed: () => _showCategoryDialog(context, isExpense, existingCategory: category),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_rounded, color: Colors.red),
                  onPressed: () async {
                    // Check if category is being used before deleting
                    final isUsed = ref.read(transactionProvider).transactions.any((tx) => tx.categoryName == category.name);
                    
                    if (isUsed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cannot delete: Category is used in existing transactions.')),
                      );
                      return;
                    }

                    ref.read(transactionProvider.notifier).deleteCategory(category);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}