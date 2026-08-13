import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Remove unused variable initializations in List Section
list_replacements = [
    '_selectedSupplierID = po.supplier_ID;',
    "_docNumberController.text = po.supplierDocumentNumber ?? '';",
    "_vatType = po.vatType ?? 'Excluded';",
    "_paymentType = po.paymentType ?? 'Cash';",
    "_sumAmountController.text = po.sumAmount?.toStringAsFixed(2) ?? '0.00';",
    "_vatAmountController.text = po.vatAmount?.toStringAsFixed(2) ?? '0.00';",
    "_totalAmountController.text = po.totalAmount?.toStringAsFixed(2) ?? '0.00';",
    "_paidAmountController.text = po.paidAmount?.toStringAsFixed(2) ?? '0.00';",
]
for repl in list_replacements:
    code = code.replace(repl, '')

# Remove _processOrder
process_order_start = code.find('Future<void> _processOrder(String status) async {')
if process_order_start != -1:
    process_order_end = code.find('Future<void> _updateOrder(String status) async {')
    if process_order_end != -1:
        code = code[:process_order_start] + code[process_order_end:]

# Remove _updateOrder
update_order_start = code.find('Future<void> _updateOrder(String status) async {')
if update_order_start != -1:
    update_order_end = code.find('Widget _buildAddItemSection() {', update_order_start)
    if update_order_end != -1:
        code = code[:update_order_start] + code[update_order_end:]

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)

print('Phase 6 done')
