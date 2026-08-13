import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

start = code.find('Widget _buildAddSection() {')
end = code.find('Future<Map<String, dynamic>> _getScItemDetails(StockCountItem item) async {')

new_build_add_section = '''Widget _buildAddSection() {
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
                  child: Text(isThai ? 'เพิ่ม' : 'Add Item'),
                ),
                // Footer fixed bottom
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
              ],
            ),
          ),
        ),
      ],
    );
  }

  '''

code = code[:start] + new_build_add_section + code[end:]

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)

print('Phase 12 done')
