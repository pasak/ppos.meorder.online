import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Remove the reference to _copyStockCount
code = code.replace('_copyStockCount();', '// _copyStockCount();')
code = code.replace('_copyStockCount', '// _copyStockCount')

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)

print('Phase 8 done')
