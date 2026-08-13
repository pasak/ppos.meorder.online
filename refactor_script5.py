import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# 1. Rename _addToItem to _addToStockCountItem
code = code.replace('_addToItem(', '_addToStockCountItem(')

# 2. Add _countQuantityController
if '_countQuantityController' not in code[:code.find('initState')]:
    code = code.replace('final TextEditingController _orderQuantityController = TextEditingController();', 
                        'final TextEditingController _orderQuantityController = TextEditingController();\n  final TextEditingController _countQuantityController = TextEditingController(text: \'1\');')

# 3. Fix _copyPurchaseOrder -> _copyStockCount
code = code.replace('_copyPurchaseOrder', '_copyStockCount')

# 4. Remove usages of orderQuantity, receivedQuantity, etc. from StockCountItem
# In _startEditItem
code = code.replace('_orderQuantityController.text = _formatNumber(poItem.orderQuantity);', '')
code = code.replace('_receivedQuantityController.text = _formatNumber(poItem.receivedQuantity);', '')
code = code.replace('_unitPriceController.text = _formatNumber(poItem.unitPrice);', '')
code = code.replace('_itemAmountController.text = _formatNumber(poItem.itemAmount);', '')

# In _updateItem
update_item_replacements = [
    'existingItem.orderQuantity = oQty;',
    'existingItem.unitPrice = price;',
    'existingItem.itemAmount = itemAmt;',
    'existingItem.receivedQuantity = rQty;',
    'existingItem.unitCost = unitCost;'
]
for repl in update_item_replacements:
    code = code.replace(repl, '')

# In _copyStockCount
copy_replacements = [
    '${_formatNumber(item.orderQuantity)}',
    '${_formatNumber(item.receivedQuantity)}',
    '${_formatNumber(item.unitPrice)}',
    '${_formatNumber(item.itemAmount)}'
]
for repl in copy_replacements:
    code = code.replace(repl, '')

# What about line 1523: error - StockCountScreen.dart:1523:66 - The getter 'orderQuantity' isn't defined
# wait, line 1523 in _copyStockCount or something. Let's look for item.orderQuantity
code = code.replace('item.orderQuantity', 'item.countQuantity')
code = code.replace('item.receivedQuantity', 'item.countQuantity')
code = code.replace('item.unitPrice', 'item.countQuantity')
code = code.replace('item.itemAmount', 'item.countQuantity')
code = code.replace('item.unitCost', 'item.countQuantity')

# Save file
with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)

print('Phase 5 done')
