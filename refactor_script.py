import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/PurchaseScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Replace class names
code = code.replace('PurchaseScreen', 'StockCountScreen')
code = code.replace('_PurchaseScreenState', '_StockCountScreenState')

# Replace _status Map
status_pattern = r'final Map<String, bool> _status = \{[^\}]+\};'
new_status = '''final Map<String, bool> _status = {
    'Created': true,
    'Partial': false,
    'Adjusted': false,
    'Cancelled': false,
  };'''
code = re.sub(status_pattern, new_status, code)

# Replace statusText getter
statustext_pattern = r'Map<String, String> get statusText => \{[^\}]+\};'
new_statustext = '''Map<String, String> get statusText => {
    'Created': isThai ? 'สร้าง' : 'Create',
    'Partial': isThai ? 'บางส่วน' : 'Partial',
    'Adjusted': isThai ? 'ปรับปรุง' : 'Adjust',
    'Cancelled': isThai ? 'ยกเลิก' : 'Cancel',
  };'''
code = re.sub(statustext_pattern, new_statustext, code)

# Replace permissions block in _loadPermissionsAndData
perm_pattern = r"final perm = await GeneralServices\.getRoleTransactionPermissionList\(roleID, 'FO_PURCHASE_ORDER'\);\s*final level = perm\?\['PermissionLevel'\];\s*setState\(\(\) \{\s*poCreate = level == 'Create' \|\| level == 'Full';\s*poIssue = level == 'Issue' \|\| level == 'Full';\s*poReceive = level == 'Receive' \|\| level == 'Full';\s*poFull = level == 'Full';\s*\}\);"
new_perm = '''final perm = await GeneralServices.getRoleTransactionPermissionList(roleID, 'FO_STOCK_COUNT');
      final level = perm?['PermissionLevel'];
      
      setState(() {
        scCreate = level == 'Create' || level == 'Full';
        scAdjust = level == 'Adjust' || level == 'Full';
        scFull = level == 'Full';
      });'''
code = re.sub(perm_pattern, new_perm, code)

# Declare scCreate, scAdjust, scFull instead of poCreate etc.
po_bool_pattern = r'bool poCreate = false;\s*bool poIssue = false;\s*bool poReceive = false;\s*bool poFull = false;'
new_po_bool = '''bool scCreate = false;
  bool scAdjust = false;
  bool scFull = false;'''
code = re.sub(po_bool_pattern, new_po_bool, code)

# Replace list definitions
code = code.replace('List<PurchaseOrder> _poList', 'List<StockCount> _scList')
code = code.replace('PurchaseOrder? _selectedPO;', 'StockCount? _selectedSC;')
code = code.replace('List<PurchaseOrderItem> _currentPoItems = [];', 'List<StockCountItem> _currentScItems = [];')
code = code.replace('_poList', '_scList')
code = code.replace('_selectedPO', '_selectedSC')
code = code.replace('_currentPoItems', '_currentScItems')
code = code.replace('PurchaseOrder ', 'StockCount ')
code = code.replace('PurchaseOrderItem ', 'StockCountItem ')
code = code.replace('purchaseOrderList', 'stockCountList')
code = code.replace('purchaseOrderItemList', 'stockCountItemList')
code = code.replace('purchaseOrderLogList', 'stockCountLogList')
code = code.replace('purchase_order_ID', 'stock_count_ID')
code = code.replace('PurchaseOrderItem()', 'StockCountItem()')
code = code.replace('PurchaseOrder()', 'StockCount()')
code = code.replace('PurchaseOrderLog()', 'StockCountLog()')

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)
print('Script finished')
