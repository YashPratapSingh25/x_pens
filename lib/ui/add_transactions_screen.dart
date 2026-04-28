import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:x_pens/framework/controller/transaction_provider.dart';
import 'package:x_pens/framework/repository/transaction_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:x_pens/framework/utils/receipt_parser.dart';
import 'package:x_pens/ui/utils/app_colors.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final TransactionModel? existingTransaction;

  const AddTransactionScreen({
    super.key,
    this.existingTransaction,
  });

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _amountController;

  // State Variables
  bool _isExpense = true;
  String? _selectedCategory;
  DateTime _selectedDate = DateTime.now();
  bool _isRecurring = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.existingTransaction;

    // Initialize controllers with existing data if updating
    _titleController = TextEditingController(text: tx?.title ?? '');
    _descController = TextEditingController(text: tx?.description ?? '');
    _amountController = TextEditingController(
      text: tx != null ? tx.amount.toString() : '',
    );

    if (tx != null) {
      _isExpense = tx.isExpense;
      _selectedCategory = tx.categoryName;
      _selectedDate = tx.date;
      _isRecurring = tx.isRecurring;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _saveTransaction() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedCategory == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a category')),
        );
        return;
      }

      final newTransaction = TransactionModel(
        id: widget.existingTransaction?.id ?? const Uuid().v4(),
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        amount: double.parse(_amountController.text.trim()),
        isExpense: _isExpense,
        categoryName: _selectedCategory!,
        date: _selectedDate,
        isRecurring: _isRecurring,
      );

      final notifier = ref.read(transactionProvider.notifier);

      if (widget.existingTransaction != null) {
        await notifier.updateTransaction(
          widget.existingTransaction!,
          newTransaction,
        );
      } else {
        await notifier.addTransaction(newTransaction);
      }

      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  bool _isParsingReceipt = false;

  Future<void> _scanReceipt(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    
    if (pickedFile != null) {
      setState(() {
        _isParsingReceipt = true;
      });
      
      final receiptData = await ReceiptParser.parseReceipt(pickedFile.path);
      
      if (!mounted) return;
      
      setState(() {
        _isParsingReceipt = false;
        
        if (receiptData.title != null && _titleController.text.isEmpty) {
          _titleController.text = receiptData.title!;
        }
        if (receiptData.amount != null && _amountController.text.isEmpty) {
          _amountController.text = receiptData.amount.toString();
        }
        
        if (receiptData.category != null) {
           _selectedCategory = receiptData.category;
           _isExpense = true;
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Receipt parsed! Please verify the details.')),
      );
    }
  }

  void _showScanOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(context);
                _scanReceipt(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _scanReceipt(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUpdating = widget.existingTransaction != null;

    final provider = ref.watch(transactionProvider);
    final expenseCategories = provider.expenseCategories
        .map((c) => c.name)
        .toList();
    final incomeCategories = provider.incomeCategories
        .map((c) => c.name)
        .toList();

    final currentCategories = _isExpense ? expenseCategories : incomeCategories;

    // Safety check in case switching types invalidates the selected category
    if (!currentCategories.contains(_selectedCategory)) {
      _selectedCategory = null;
    }

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(isUpdating ? 'Edit Transaction' : 'New Transaction'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.document_scanner_rounded),
            tooltip: 'Scan Receipt',
            onPressed: _showScanOptions,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: _isParsingReceipt 
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text("Scanning receipt..."),
                ],
              ),
            )
          : SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- TYPE SELECTOR (Income / Expense) ---
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      label: Text('Expense'),
                      icon: Icon(Icons.arrow_upward_rounded),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text('Income'),
                      icon: Icon(Icons.arrow_downward_rounded),
                    ),
                  ],
                  selected: {_isExpense},
                  onSelectionChanged: (Set<bool> newSelection) {
                    setState(() {
                      _isExpense = newSelection.first;
                    });
                  },
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith<Color>((
                      states,
                    ) {
                      if (states.contains(WidgetState.selected)) {
                        return _isExpense
                            ? AppColors.alertWarning
                            : AppColors.successGreenBg;
                      }
                      return colors.surface;
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith<Color>((
                      states,
                    ) {
                      if (states.contains(WidgetState.selected)) {
                        return _isExpense
                            ? AppColors.expenseRed
                            : AppColors.successGreen;
                      }
                      return colors.onSurface;
                    }),
                  ),
                ),
                const SizedBox(height: 32),

                // --- AMOUNT INPUT ---
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _isExpense
                        ? AppColors.expenseRed.withOpacity(0.05)
                        : AppColors.successGreen.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isExpense
                          ? AppColors.expenseRed.withOpacity(0.3)
                          : AppColors.successGreen.withOpacity(0.3),
                      width: 2,
                    ),
                  ),
                  child: TextFormField(
                    controller: _amountController,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: _isExpense ? AppColors.expenseRed : AppColors.successGreen,
                    ),
                    decoration: InputDecoration(
                      prefixText: '₹ ',
                      prefixStyle: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: _isExpense ? AppColors.expenseRed : AppColors.successGreen,
                      ),
                      hintText: '0.00',
                      hintStyle: TextStyle(
                        fontSize: 48,
                        color: (_isExpense ? AppColors.expenseRed : AppColors.successGreen).withOpacity(0.3),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter an amount';
                      }

                      final parsedValue = double.tryParse(value.trim());
                      if (parsedValue == null) {
                        return 'Please enter a valid number';
                      }
                      if (parsedValue <= 0) {
                        return 'Amount must be greater than zero';
                      }
                      if (parsedValue > 9999999) {
                        return 'Amount exceeds maximum limit';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 32),

                // --- TITLE ---
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    prefixIcon: const Icon(Icons.title_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a title';
                    }
                    if (value.trim().length > 30) {
                      return 'Title must be 30 characters or less';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // --- CATEGORY DROPDOWN ---
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    prefixIcon: const Icon(Icons.category_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  items: currentCategories.map((String category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(category, maxLines: 1, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      _selectedCategory = newValue;
                    });
                  },
                ),
                const SizedBox(height: 16),

                // --- DATE PICKER ---
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(4),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date',
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: Text(
                      DateFormat('MMM dd, yyyy').format(_selectedDate),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // --- DESCRIPTION ---
                TextFormField(
                  controller: _descController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 2,
                  validator: (value) {
                    if (value != null && value.trim().isNotEmpty) {
                      if (value.trim().length > 200) {
                        return 'Description is too long (max 200 characters)';
                      }
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Description (Optional)',
                    prefixIcon: const Icon(Icons.notes_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // --- RECURRING TOGGLE ---
                SwitchListTile(
                  title: const Text(
                    'Recurring Transaction',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('Repeat this periodically'),
                  value: _isRecurring,
                  activeColor: colors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  tileColor: colors.surfaceContainerHighest.withOpacity(0.3),
                  onChanged: (bool value) {
                    setState(() {
                      _isRecurring = value;
                    });
                  },
                ),
                const SizedBox(height: 40),

                // --- SAVE BUTTON ---
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: _isExpense ? AppColors.expenseRed : AppColors.successGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ElevatedButton(
                    onPressed: _saveTransaction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      isUpdating ? 'Update Transaction' : 'Save Transaction',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
