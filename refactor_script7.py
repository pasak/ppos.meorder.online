import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Remove _copyStockCount
copy_stock_count_start = code.find('Future<void> _copyStockCount() async {')
if copy_stock_count_start != -1:
    copy_stock_count_end = code.find('Future<void> _selectDate(BuildContext context, bool isFrom) async {', copy_stock_count_start)
    if copy_stock_count_end != -1:
        code = code[:copy_stock_count_start] + code[copy_stock_count_end:]

# Replace _updateOrder calls with empty function
code = code.replace('_updateOrder(statusKey)', '{}')

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)

print('Phase 7 done')
