import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    sc_code = f.read()

# I will find the exact replacement I did and fix the missing `],`
old_footer_missing_brackets = '''                // Footer fixed bottom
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

new_footer_fixed = old_footer_missing_brackets + '              ],\n'

sc_code = sc_code.replace(old_footer_missing_brackets, new_footer_fixed)

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(sc_code)

print('Phase 11 done')
