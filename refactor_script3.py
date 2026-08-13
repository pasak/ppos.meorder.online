import re

# Read StockCountScreen-v2.dart
with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen-v2.dart', 'r', encoding='utf-8') as f:
    v2_lines = f.readlines()

# Lines 552-639 (0-indexed 551 to 638)
add_item_content = "".join(v2_lines[551:639])

# _stockCount function and related
# Let's extract _stockCount from v2
v2_code = "".join(v2_lines)
stock_count_pattern = r'Future<void> _stockCount\(\) async \{[\s\S]*?Future<void> _uploadStockCount\(\) async \{'
stock_count_match = re.search(stock_count_pattern, v2_code)
stock_count_functions = stock_count_match.group(0).replace('Future<void> _uploadStockCount() async {', '') if stock_count_match else ''

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Replace if (_selectedItem != null) block in _buildAddItemSection
build_add_item_pattern = r'if \(_selectedItem != null\) \.\.\.\[[\s\S]*?\]'

# we want to insert add_item_content which already starts with `if (_selectedItem != null) ...[`
# wait, v2_lines[551:639] is exactly:
# if (_selectedItem != null) ...[
# ...
# ],
code = re.sub(build_add_item_pattern, add_item_content, code, count=1)

# Add late Map<String, String> _labels; to _StockCountScreenState
code = code.replace('bool scCreate = false;', 'late Map<String, String> _labels;\n  bool scCreate = false;')
code = code.replace('_loadPermissionsAndData();', '_labels = getLabels(_config.language ?? \'th\');\n    _loadPermissionsAndData();')

# Replace _saveItem with _stockCount
# Actually, the user says "copy _stockCount and related functions from StockCountScreen-v2 add stockCountItem to _currentScItems "
# We will just append the _stockCount functions at the end of the class and replace `_saveItem` usage in the copied UI.
# In the copied UI from v2, there is a call to `_stockCount`. So we just need to ensure `_stockCount` does what we want.

custom_stock_count = '''
  Future<void> _stockCount() async {
    if (_selectedItem == null && _selectedPack == null) return;
    String stockType = _selectedPack != null ? 'merchandise_pack' : 'merchandise_item';
    String stockID = _selectedPack != null ? (_selectedPack!.id ?? '') : (_selectedItem!.id ?? '');
    double countQuantity = double.tryParse(_countQuantityController.text) ?? 0.0;

    final isar = Isar.getInstance()!;
    var ms = await isar.merchandiseStockList
        .filter()
        .storeTypeEqualTo('shop_branch')
        .and()
        .storeIDEqualTo(int.tryParse(widget.config.shop_branch_ID ?? '0') ?? 0)
        .and()
        .stockTypeEqualTo(stockType)
        .and()
        .stockIDEqualTo(stockID)
        .findFirst();

    double diffQuantity = (ms?.currentQuantity ?? 0.0) - countQuantity;

    final stockCountItem = StockCountItem()
      ..id = const Uuid().v4()
      ..stock_count_ID = ''
      ..seq = _currentScItems.length + 1
      ..stockType = stockType
      ..stockID = stockID
      ..countQuantity = countQuantity
      ..diffQuantity = diffQuantity
      ..status = 'Created'
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    setState(() {
      _currentScItems.add(stockCountItem);
      _selectedItem = null;
      _selectedPack = null;
      _showAddItem = false;
      _countQuantityController.text = '1';
    });
  }
'''

# Replace void _saveItem() { ... } with custom_stock_count
save_item_pattern = r'void _saveItem\(\) \{[\s\S]*?setState\(\(\) \{\s*_currentScItems\.add\(newItem\);\s*_selectedItem = null;\s*_selectedPack = null;\s*_showAddItem = false;\s*_recalculateTotals\(\);\s*\}\);\s*\}'

code = re.sub(save_item_pattern, custom_stock_count, code)

# We need the `getLabels` function at the end of the file.
get_labels = '''
Map<String, String> getLabels(String langCode) {
  if (langCode == 'th') {
    return {
      'PleaseEntryNumberOfSticker': 'ป้อนจำนวนที่นับได้',
      'Count': 'นับสต๊อก',
    };
  } else {
    return {
      'PleaseEntryNumberOfSticker': 'Please Entry Count',
      'Count': 'Count Stock',
    };
  }
}
'''
if 'getLabels(' not in code[code.rfind('}'):]:
    code += get_labels

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)
print('Phase 3 done')
