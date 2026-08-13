import re

# 1. IsarModels.dart
with open('c:/Flutter/ppos.meorder.online/lib/database/IsarModels.dart', 'r', encoding='utf-8') as f:
    isar_code = f.read()

if '@ignore' not in isar_code or 'bool selected = true;' not in isar_code:
    isar_code = isar_code.replace('bool isDirty = false;\n}', 'bool isDirty = false;\n  @ignore\n  bool selected = true;\n}')
    with open('c:/Flutter/ppos.meorder.online/lib/database/IsarModels.dart', 'w', encoding='utf-8') as f:
        f.write(isar_code)

# 2. StockCountScreen.dart
with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    sc_code = f.read()

# Add _confirmDeleteStockCount and _processStockCount
new_methods = '''
  void _confirmDeleteStockCount() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isThai ? 'ยืนยันการยกเลิก' : 'Confirm Cancel'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isThai ? 'ยกเลิก' : 'Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _processStockCount('Deleted');
            },
            child: Text(isThai ? 'ตกลง' : 'OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _processStockCount(String status) async {
    // Logic for processStockCount
    debugPrint('Process stock count: $status');
  }

  '''

if '_confirmDeleteStockCount' not in sc_code:
    sc_code = sc_code.replace('void _confirmDeleteItem(int index) {', new_methods + 'void _confirmDeleteItem(int index) {')

# Footer replacement
footer_start = sc_code.find('// Footer fixed bottom')
if footer_start != -1:
    footer_end = sc_code.find('              ],', footer_start)
    if footer_end != -1:
        new_footer = '''// Footer fixed bottom
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[200],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (scAdjust)
                        ElevatedButton(
                          onPressed: () => _processStockCount('Adjusted'),
                          child: Text(isThai ? 'ปรับปรุง' : 'Adjusted'),
                        ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: _confirmDeleteStockCount,
                        child: Text(isThai ? 'ยกเลิก' : 'Cancelled', style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
'''
        sc_code = sc_code[:footer_start] + new_footer + sc_code[footer_end:]

# Trailing Add Checkbox
old_trailing = '''trailing: Row(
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
                            ),'''

new_trailing = '''trailing: Row(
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
                                Checkbox(
                                  value: item.selected,
                                  onChanged: (bool? value) {
                                    setState(() {
                                      item.selected = value ?? false;
                                    });
                                  },
                                ),
                                IconButton(
                                   icon: const Icon(Icons.delete, color: Colors.red),
                                   onPressed: () => _confirmDeleteItem(index),
                                ),
                              ],
                            ),'''
if 'Checkbox' not in old_trailing:
    sc_code = sc_code.replace(old_trailing, new_trailing)

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(sc_code)

print('Phase 10 done')
