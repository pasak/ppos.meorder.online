import sys
import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/PurchaseScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# 1. Class name and general renames
code = code.replace('PurchaseScreen', 'StockCountScreen')
code = code.replace('_PurchaseScreenState', '_StockCountScreenState')

# Status dictionary
status_old = "final Map<String, bool> _status = {"
status_new = '''final Map<String, bool> _status = {
    'Created': true,
    'Partial': false,
    'Adjusted': false,
    'Cancelled': false,
  };'''
code = re.sub(r'final Map<String, bool> _status = \{[^\}]+\};', status_new, code)

# Status text
statustext_new = '''Map<String, String> get statusText => {
    'Created': isThai ? 'สร้าง' : 'Create',
    'Partial': isThai ? 'บางส่วน' : 'Partial',
    'Adjusted': isThai ? 'ปรับปรุง' : 'Adjust',
    'Cancelled': isThai ? 'ยกเลิก' : 'Cancel',
  };'''
code = re.sub(r'Map<String, String> get statusText => \{[^\}]+\};', statustext_new, code)

# Permissions
perm_old = r"final perm = await GeneralServices\.getRoleTransactionPermissionList\(roleID, 'FO_PURCHASE_ORDER'\);\s*final level = perm\?\['PermissionLevel'\];\s*setState\(\(\) \{\s*poCreate = level == 'Create' \|\| level == 'Full';\s*poIssue = level == 'Issue' \|\| level == 'Full';\s*poReceive = level == 'Receive' \|\| level == 'Full';\s*poFull = level == 'Full';\s*\}\);"
perm_new = '''final perm = await GeneralServices.getRoleTransactionPermissionList(roleID, 'FO_STOCK_COUNT');
      final level = perm?['PermissionLevel'];
      
      setState(() {
        scCreate = level == 'Create' || level == 'Full';
        scAdjust = level == 'Adjust' || level == 'Full';
        scFull = level == 'Full';
      });'''
code = re.sub(perm_old, perm_new, code)

code = code.replace('bool poCreate = false;\n  bool poIssue = false;\n  bool poReceive = false;\n  bool poFull = false;', 'late Map<String, String> _labels;\n  bool scCreate = false;\n  bool scAdjust = false;\n  bool scFull = false;')

code = code.replace('_loadPermissionsAndData();', '_labels = getLabels(_config.language ?? \'th\');\n    _loadPermissionsAndData();')

# Replace lists
code = code.replace('List<PurchaseOrder> _poList', 'List<StockCount> _scList')
code = code.replace('PurchaseOrder? _selectedPO;', 'StockCount? _selectedSC;')
code = code.replace('List<PurchaseOrderItem> _currentPoItems = [];', 'List<StockCountItem> _currentScItems = [];')
code = code.replace('_poList', '_scList')
code = code.replace('_selectedPO', '_selectedSC')
code = code.replace('_currentPoItems', '_currentScItems')
code = code.replace('PurchaseOrder ', 'StockCount ')
code = code.replace('PurchaseOrderItem ', 'StockCountItem ')
code = code.replace('PurchaseOrderLog ', 'StockCountLog ')
code = code.replace('purchaseOrderList', 'stockCountList')
code = code.replace('purchaseOrderItemList', 'stockCountItemList')
code = code.replace('purchaseOrderLogList', 'stockCountLogList')
code = code.replace('purchase_order_ID', 'stock_count_ID')
code = code.replace('PurchaseOrderItem()', 'StockCountItem()')
code = code.replace('PurchaseOrder()', 'StockCount()')
code = code.replace('PurchaseOrderLog()', 'StockCountLog()')

code = code.replace('poCreate || poFull', 'scCreate || scFull')

# Replace _buildAddSection
add_sec_start = code.find('Widget _buildAddSection() {')
add_sec_end = code.find('Future<Map<String, dynamic>> _getPoItemDetails(StockCountItem item) async {')

new_add_section = '''Widget _buildAddSection() {
    if (_showAddItem) {
      return _buildAddItemSection();
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Middle section: Item list
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _currentScItems.length,
                  itemBuilder: (context, index) {
                    final item = _currentScItems[index];
                    return FutureBuilder<Map<String, dynamic>>(
                      future: _getScItemDetails(item),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const CircularProgressIndicator();
                        final details = snapshot.data!;
                        
                        Color color = Colors.grey;
                        if ((item.diffQuantity ?? 0.0) > 0) { color = Colors.green; }
                        if ((item.diffQuantity ?? 0.0) < 0) { color = Colors.red; }
                        
                        return Card(
                          child: ListTile(
                            title: Text(details['productName'] ?? ''),
                            subtitle: Text('${_formatNumber(item.countQuantity)}  ${details['unitName']}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                   _formatNumber(item.countQuantity),
                                   style: const TextStyle(color: Colors.blue, fontSize: 20), 
                                ),
                                if (scAdjust) ...[
                                  const SizedBox(width: 16),
                                  Text(
                                     _formatNumber(item.diffQuantity),
                                     style: TextStyle(color: color, fontSize: 20), 
                                  ),
                                ],
                                IconButton(
                                   icon: const Icon(Icons.delete, color: Colors.red),
                                   onPressed: () => _confirmDeleteItem(index),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 16),
                // Add Item Button
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _showAddItem = true;
                      _searchResult = [];
                      _searchController.clear();
                    });
                  },
                  child: Text(isThai ? 'เพิ่มรายการ' : 'Add Item'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  '''
code = code[:add_sec_start] + new_add_section + code[add_sec_end:]
code = code.replace('_getPoItemDetails(StockCountItem', '_getScItemDetails(StockCountItem')
code = code.replace('_getPoItemDetails(item)', '_getScItemDetails(item)')

# Replace if (_selectedItem != null) inside _buildAddItemSection
build_add_item_idx = code.find('Widget _buildAddItemSection() {')
if_selected_idx = code.find('if (_selectedItem != null) ...[', build_add_item_idx)
build_cat_node_idx = code.find('Widget _buildCategoryNode', build_add_item_idx)

# read v2 add_item_content
with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen-v2.dart', 'r', encoding='utf-8') as f:
    v2_lines = f.readlines()
add_item_content = "".join(v2_lines[551:639])

new_tail = add_item_content + "\n      ],\n    );\n  }\n\n  "

code = code[:if_selected_idx] + new_tail + code[build_cat_node_idx:]

# Replace _saveItem with _stockCount
save_item_start = code.find('void _saveItem() {')
save_item_end = code.find('Future<void> _startEditItem(int index) async {')

custom_stock_count = '''Future<void> _stockCount() async {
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
code = code[:save_item_start] + custom_stock_count + code[save_item_end:]

# getLabels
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
code += get_labels

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)
print('Phase 4 done')
