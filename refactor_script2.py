import re

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'r', encoding='utf-8') as f:
    code = f.read()

# Replace _buildAddSection
old_add_section_pattern = r'Widget _buildAddSection\(\) \{[\s\S]*?(?=Future<Map<String, dynamic>>)'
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
code = re.sub(old_add_section_pattern, new_add_section, code)

# Fix _getScItemDetails (formerly _getPoItemDetails)
code = code.replace('_getPoItemDetails(StockCountItem', '_getScItemDetails(StockCountItem')
code = code.replace('_getPoItemDetails(item)', '_getScItemDetails(item)')

with open('c:/Flutter/ppos.meorder.online/lib/screen/StockCountScreen.dart', 'w', encoding='utf-8') as f:
    f.write(code)
print('Phase 1 done')
