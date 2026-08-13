import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/InventoryServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

class StockCountScreen extends StatefulWidget {
  final EnvConfig config;
  const StockCountScreen({super.key, required this.config});

  @override
  State<StockCountScreen> createState() => _StockCountScreenState();
}

class _StockCountScreenState extends State<StockCountScreen> {
  late EnvConfig _config;
  bool get isThai => _config.language == 'th';
  Isar isar = Isar.getInstance()!;

  late Map<String, String> _labels;
  bool scCreate = false;
  bool scAdjust = false;
  bool scFull = false;

  String _adjustOutType = 'Sold';

  String _currentSection = 'List'; // 'List', 'Add', 'Detail'
  List<Map<String, dynamic>> _categoriesNode = [];

  DateTime _fromDate = DateTime.now().subtract(const Duration(days: 7));
  DateTime _toDate = DateTime.now();

  final Map<String, bool> _status = {
    'Created': true,
    'Partial': false,
    'Adjusted': false,
    'Cancelled': false,
  };

  Map<String, String> get statusText => {
    'Created': isThai ? 'นับ' : 'Create',
    'Partial': isThai ? 'บางส่วน' : 'Partial',
    'Adjusted': isThai ? 'ปรับปรุง' : 'Adjust',
    'Cancelled': isThai ? 'ยกเลิก' : 'Cancel',
  };

  List<StockCount> _scList = [];
  StockCount? _selectedSC;

  // AddSection states
  String? _selectedSupplierID;
  final TextEditingController _docNumberController = TextEditingController();
  final TextEditingController _remarkController = TextEditingController();
  String _vatType = 'Included';
  String _paymentType = 'Cash';
  
  List<Supplier> _supplierList = [];
  List<StockCountItem> _currentScItems = [];
  
  // Footer totals
  final TextEditingController _sumAmountController = TextEditingController(text: '0.0');
  final TextEditingController _vatAmountController = TextEditingController(text: '0.0');
  final TextEditingController _totalAmountController = TextEditingController(text: '0.0');
  final TextEditingController _paidAmountController = TextEditingController(text: '0.0');

  // AddItemSection states
  bool _showAddItem = false;
  bool _showEditItem = false;
  int? _editingItemIndex;
  final TextEditingController _searchController = TextEditingController();
  List<MerchandiseItem> _searchResult = [];

  MerchandiseItem? _selectedItem;
  MerchandisePack? _selectedPack;
  String _selectedItemName = '';
  int _selectedUP = 0;
  List<Map<String, dynamic>> _unitPackList = [];

  final TextEditingController _orderQuantityController = TextEditingController();
  final TextEditingController _countQuantityController = TextEditingController(text: '1');
  final TextEditingController _receivedQuantityController = TextEditingController();
  final TextEditingController _unitPriceController = TextEditingController();
  final TextEditingController _itemAmountController = TextEditingController();

  Map<String, String> _settingValue = {};
  int _vatPercent = 7;

  @override
  void initState() {
    super.initState();
    _config = widget.config;
    _labels = getLabels(_config.language ?? 'th');
    _loadPermissionsAndData();
    _loadCategories();
  }

  Future<void> _loadPermissionsAndData() async {
    final roleID = _config.UserRole;
    if (roleID != null) {
      final perm = await GeneralServices.getRoleTransactionPermissionList(roleID, 'FO_STOCK_COUNT');
      final level = perm?['PermissionLevel'];
      
      setState(() {
        scCreate = level == 'Create' || level == 'Full';
        scAdjust = level == 'Adjust' || level == 'Full';
        scFull = level == 'Full';
      });
    }
    
    final isar = Isar.getInstance()!;
    final suppliers = await isar.supplierList.where().filter().isActiveEqualTo('Y').findAll();
    
    final settings = await isar.settingValueList.where().filter().anyOf([
      'FOC_PRICE_TYPE', 'FOC_VAT_PERCENT', 'FOC_CALC_UNIT_COST'
    ], (q, String id) => q.setting_IDEqualTo(id)).findAll();

    Map<String, String> settingVal = {
      'FOC_PRICE_TYPE': 'PriceNon', 
      'FOC_VAT_PERCENT': '7',
      'FOC_CALC_UNIT_COST': 'Average'
    };

    for (var sv in settings) {
      if (sv.setting_ID != null && sv.value != null) {
        settingVal[sv.setting_ID!] = sv.value!;
      }
    }

    int vatPct = int.tryParse(settingVal['FOC_VAT_PERCENT'] ?? '7') ?? 7;

    setState(() {
      _supplierList = suppliers;
      _settingValue = settingVal;
      _vatPercent = vatPct;
    });

    await _handleSearchList();
    await _loadCategories();
  }

  Future<List<Map<String, dynamic>>> _getChildrenRecursive(String parentType, String parentID) async {
    final isar = Isar.getInstance()!;
    final children = await isar.merchandiseCategoryList
        .where()
        .filter()
        .parentTypeEqualTo(parentType)
        .and()
        .parentIDEqualTo(parentID)
        .and()
        .isActiveEqualTo('Y')
        .findAll();

    final result = await Future.wait(children.map((child) async {
      final sub = await _getChildrenRecursive('merchandise_category', child.id ?? '');
      return {
        'ID': child.id,
        'ParentType': child.parentType,
        'ParentID': child.parentID,
        'CategoryName': child.categoryName,
        'Sub': sub,
      };
    }));

    return result;
  }

  Future<void> _loadCategories() async {
    final nodes = await _getChildrenRecursive('shop', _config.shop_ID ?? '');
    if (mounted) {
      setState(() {
        _categoriesNode = nodes;
      });
    }
  }

  Future<void> _handleSearchList() async {
    final bool isDebug = false;

    final isar = Isar.getInstance()!;
    final statusList = _status.entries.where((e) => e.value).map((e) => e.key).toList();
    
    // Format dates to ISO strings for comparison
    final fromDateStr = DateFormat('yyyy-MM-dd').format(_fromDate) + 'T00:00:00.000';
    final toDateStr = DateFormat('yyyy-MM-dd').format(_toDate) + 'T23:59:59.999';

    final allSCs = await isar.stockCountList.where().findAll();

    if (isDebug) {
      debugPrint('_handleSearchList all stockCountList length: ${allSCs.length}');

      for (var sc in allSCs) {
        debugPrint('_handleSearchList SC ID: ${sc.id}, status: ${sc.status}, lastUpdated: ${sc.lastUpdated}');
      }
    }

    final result = await isar.stockCountList
        .filter()
        .lastUpdatedBetween(fromDateStr, toDateStr)
        .findAll();

    if (isDebug) {
      debugPrint('_handleSearchList result length: ${result.length} (from: $fromDateStr, to: $toDateStr)');

      for (var sc in result) {
        debugPrint('_handleSearchList Result SC id: ${sc.id}, status: ${sc.status}, lastUpdated: ${sc.lastUpdated}');
      }
     }

    final filteredResult = result.where((sc) => statusList.contains(sc.status)).toList();
    
    if (isDebug) {
      debugPrint('_handleSearchList filteredResult length: ${filteredResult.length} (status filter: $statusList)');
    }
    
    setState(() {
      _scList = filteredResult;
    });
  }

  String _formatNumber(double? val) {
    if (val == null) return '';
    return val % 1 == 0 ? val.toInt().toString() : val.toString();
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    try {
      DateTime dt = DateTime.parse(dateStr);
      int year = isThai ? dt.year + 543 : dt.year;
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/$year';
    } catch (_) {
      return dateStr;
    }
  }

  String _formatDateTime(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    try {
      DateTime dt = DateTime.parse(dateStr);
      int year = isThai ? dt.year + 543 : dt.year;
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/$year ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }

  Future<void> _selectDate(BuildContext context, bool isFrom) async {
    final initialDate = isFrom ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
      _handleSearchList();
    }
  }

  Widget _buildListSection() {
    return Column(
      children: [
        // Row 1: Dates
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _selectDate(context, true),
                  child: AbsorbPointer(
                    child: TextField(
                      decoration: InputDecoration(
                        labelText: isThai ? 'ตั้งแต่วันที่' : 'From Date',
                        border: const OutlineInputBorder(),
                        suffixIcon: const Icon(Icons.calendar_today),
                      ),
                      controller: TextEditingController(text: DateFormat('yyyy-MM-dd').format(_fromDate)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _selectDate(context, false),
                  child: AbsorbPointer(
                    child: TextField(
                      decoration: InputDecoration(
                        labelText: isThai ? 'ถึงวันที่' : 'To Date',
                        border: const OutlineInputBorder(),
                        suffixIcon: const Icon(Icons.calendar_today),
                      ),
                      controller: TextEditingController(text: DateFormat('yyyy-MM-dd').format(_toDate)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Row 2: Status Toggles
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          child: Row(
            children: _status.keys.map((statusKey) {
              final isSelected = _status[statusKey] ?? false;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(statusText[statusKey] ?? statusKey),
                  selected: isSelected,
                  onSelected: (bool selected) {
                    setState(() {
                      _status[statusKey] = selected;
                    });
                    _handleSearchList();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const Divider(),
        // List of Purchase Orders
        Expanded(
          child: ListView.builder(
            itemCount: _scList.length,
            itemBuilder: (context, index) {
              final po = _scList[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ListTile(
                  title: Text(po.code ?? '-'),
                  subtitle: Text(statusText[po.status] ?? po.status ?? ''),
                  trailing: IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: () async {
                      final items = await isar.stockCountItemList.where().filter().stock_count_IDEqualTo(po.id ?? '').and().not().statusEqualTo('Cancelled').findAll();
                      final logs = await isar.stockCountLogList.where().filter().stock_count_IDEqualTo(po.id ?? '').findAll();
                      
                      setState(() {
                        _currentSection = 'Detail';
                        _selectedSC = po;
                        _currentScItems = items;
                        _remarkController.text = logs.isNotEmpty ? (logs.last.remark ?? '') : '';
                      });
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAddSection() {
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
                            subtitle: Text(scAdjust ? '${_formatNumber(item.currentQuantity)}  ${details['unitName']}' : ''),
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
                                  if ((item.diffQuantity ?? 0.0) != 0) ...[
                                    Checkbox(
                                      value: item.selected,
                                      onChanged: (bool? value) {
                                        setState(() {
                                          item.selected = value ?? false;
                                        });
                                      },
                                    ),
                                  ],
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
                  child: Text(isThai ? 'เพิ่ม' : 'Add Item'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _remarkController,
                  decoration: InputDecoration(
                    labelText: isThai ? 'หมายเหตุ' : 'Remark',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isThai ? 'ปรับปรุงสินค้าขาดสต๊อก เป็น' : 'Update out-of-stock products to',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ToggleButtons(
                  isSelected: [_adjustOutType == 'Sold', _adjustOutType == 'Expense'],
                  onPressed: (int index) {
                    setState(() {
                      _adjustOutType = index == 0 ? 'Sold' : 'Expense';
                    });
                  },
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(isThai ? 'ขาย' : 'Sold'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(isThai ? 'ค่าใช้จ่าย' : 'Expense'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Footer fixed bottom
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[200],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: () => _processStockCount('Created'),
                        child: Text(isThai ? 'นับ' : 'Created'),
                      ),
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

  Future<Map<String, dynamic>> _getScItemDetails(StockCountItem item) async {
    final isar = Isar.getInstance()!;
    String productName = '';
    String unitName = '';

    if (item.stockType == 'merchandise_item') {
      final mi = await isar.merchandiseItemList.where().filter().idEqualTo(item.stockID ?? '').findFirst();
      productName = mi?.productName ?? '';
      unitName = mi?.unitName ?? '';
    } else {
      final mp = await isar.merchandisePackList.where().filter().idEqualTo(item.stockID ?? '').findFirst();
      if (mp != null) {
        final mi = await isar.merchandiseItemList.where().filter().idEqualTo(mp.merchandise_item_ID ?? '').findFirst();
        productName = mi?.productName ?? '';
        unitName = mp.packName ?? '';
      }
    }
    return {'productName': productName, 'unitName': unitName};
  }

  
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
    bool isDebug = true;
    String code = await GeneralServices.getDocumentCode('STOCK_COUNT');
    String scID = const Uuid().v4();
    
    final sc = StockCount()
      ..id = scID
      ..code = code
      ..storeType = 'shop_branch'
      ..storeID = _config.shop_branch_ID
      ..status = status
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    final scLog = StockCountLog()
      ..id = const Uuid().v4()
      ..stock_count_ID = scID
      ..status = status
      ..remark = _remarkController.text
      ..shop_user_ID = int.tryParse(_config.UserID ?? '0') ?? 0
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    await isar.writeTxn(() async {
      await isar.stockCountList.put(sc);
      await isar.stockCountLogList.put(scLog);

      if (isDebug) { 
        debugPrint('save StockCount ID: ${sc.id}, code: ${sc.code}, status: ${sc.status}');
      }
      
      for (var item in _currentScItems) {
        item.stock_count_ID = scID;
        item.status = status;
        item.lastUpdated = DateTime.now().toIso8601String();
        item.isDirty = true;
        await isar.stockCountItemList.put(item);

        if (isDebug) { 
          debugPrint('save StockCountItem seq: ${item.seq}, countQuantity: ${item.countQuantity}, diffQuantity: ${item.diffQuantity}');
        }
      }
    });

    if (status == 'Adjusted') {
      await _adjustStockCount(sc);
    }
    
    await SyncService.syncStockCount(_config);

    setState(() {
      _currentSection = 'List';
      _currentScItems.clear();
      _remarkController.clear();
    });
    
    await _handleSearchList();
  }

  Future<void> _updateStockCount(String status) async {
    bool isDebug = true;
    final sc = _selectedSC!;

    await isar.writeTxn(() async {
      for (var item in _currentScItems) {
        item.stock_count_ID = sc.id;
        item.status = status;
        item.lastUpdated = DateTime.now().toIso8601String();
        item.isDirty = true;
        await isar.stockCountItemList.put(item);

        if (isDebug) { 
          debugPrint('_updateStockCount save StockCountItem seq: ${item.seq}, countQuantity: ${item.countQuantity}, diffQuantity: ${item.diffQuantity}');
        }
      }
    });

    if (status == 'Adjusted') {
      await _adjustStockCount(sc);
    }
    
    await SyncService.syncStockCount(_config);

    setState(() {
      _currentSection = 'List';
      _currentScItems.clear();
      _remarkController.clear();
    });
    
    await _handleSearchList();
  }

  void _confirmDeleteItem(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isThai ? 'ยืนยันการลบ' : 'Confirm Delete'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isThai ? 'ยกเลิก' : 'Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _currentScItems[index].status = 'Cancelled';
                _currentScItems[index].isDirty = true;
                _currentScItems[index].lastUpdated = DateTime.now().toIso8601String();
              });
              Navigator.pop(context);
            },
            child: Text(isThai ? 'ตกลง' : 'OK'),
          ),
        ],
      ),
    );
  }

  Widget _buildAddItemSection() {
    return Column(
      children: [
        // Row 1: Search & Scanner
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.category),
                onPressed: () => _showCategorySection(),
              ),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: _handleSearch,
                  decoration: const InputDecoration(
                    hintText: 'Search...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: () => _openScanner(onScan: _handleScanCode),
              ),
            ],
          ),
        ),
        // Search Results
        if (_searchResult.isNotEmpty)
          Expanded(
            child: ListView.builder(
              itemCount: _searchResult.length,
              itemBuilder: (context, index) {
                final item = _searchResult[index];
                return ListTile(
                  title: Text(item.productName ?? ''),
                  subtitle: Text('Price: ${_formatNumber(item.price)}'),
                  onTap: () => _addToStockCountItem(item, null),
                );
              },
            ),
          ),

        // Item form if selected
        if (_selectedItem != null) ...[
          const SizedBox(height: 10),
          Text(
            _selectedItemName,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _unitPackList.map((up) {
                final pack = up['pack'] as MerchandisePack?;
                final int level = pack?.level ?? 0;
                final bool isSelected = _selectedUP == level;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isSelected ? Colors.green : Colors.grey,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _addToStockCountItem(_selectedItem!, pack),
                    child: Text(up['name'] ?? ''),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          Text(_labels['PleaseEntryNumberOfSticker'] ?? 'ป้อนจำนวนที่นับได้', style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle, size: 40),
                onPressed: () {
                  int val = int.tryParse(_countQuantityController.text) ?? 1;
                  if (val > 0) {
                    setState(() {
                      val--;
                      _countQuantityController.text = val.toString();
                    });
                  }
                },
              ),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _countQuantityController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 40),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle, size: 40),
                onPressed: () {
                  int val = int.tryParse(_countQuantityController.text) ?? 1;
                  setState(() {
                    val++;
                    _countQuantityController.text = val.toString();
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                onPressed: _stockCount,
                child: Text(_labels['Count'] ?? 'นับสต๊อก', style: const TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ],

      ],
    );
  }

  Widget _buildCategoryNode(Map<String, dynamic> category, int level) {
    final isar = Isar.getInstance()!;
    final subCategories = List<dynamic>.from(category['Sub'] ?? []);
    final hasSub = subCategories.isNotEmpty;
    final paddingLeft = 16.0 + (level * 16.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.black12)),
          ),
          child: Padding(
            padding: EdgeInsets.only(left: paddingLeft, top: 8.0, bottom: 8.0, right: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    category['CategoryName'] ?? '',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                FutureBuilder<int>(
                  future: isar.merchandiseItemList.where().filter().merchandise_category_IDEqualTo(category['ID']).count(),
                  builder: (context, snapshot) {
                    int count = snapshot.data ?? 0;
                    if (count > 0) {
                      return IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: () => _searchByCategory(category['ID'] ?? ''),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                ),
              ],
            ),
          ),
        ),
        if (hasSub)
          ...subCategories.map((sub) => _buildCategoryNode(Map<String, dynamic>.from(sub), level + 1)),
      ],
    );
  }

  Widget _buildCategorySection() {
    if (_categoriesNode.isEmpty) {
      return const Center(child: Text('ไม่มีข้อมูลหมวดหมู่สินค้า'));
    }
    return ListView.builder(
      itemCount: _categoriesNode.length,
      itemBuilder: (context, index) {
        final category = Map<String, dynamic>.from(_categoriesNode[index]);
        return _buildCategoryNode(category, 0);
      },
    );
  }

  Future<void> _searchByCategory(String categoryID) async {
    final isar = Isar.getInstance()!;
    final items = await isar.merchandiseItemList.where()
        .filter()
        .merchandise_category_IDEqualTo(categoryID)
        .findAll();
    
    setState(() {
      _searchResult = items;
    });
    Navigator.pop(context); // Close the bottom sheet
  }

  void _showCategorySection() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            children: [
              AppBar(
                title: Text(isThai ? 'หมวดหมู่สินค้า' : 'Category'),
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: _buildCategorySection(),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleSearch(String term) async {
    if (term.length >= 3) {
      final isar = Isar.getInstance()!;
      final results = await isar.merchandiseItemList.where()
         .filter()
         .barcodeContains(term, caseSensitive: false)
         .or()
         .productNameContains(term, caseSensitive: false)
         .findAll();
      
      setState(() {
         _searchResult = results;
      });
    } else {
      setState(() {
        _searchResult = [];
      });
    }
  }

  void _openScanner({required Function(String) onScan}) {
    final MobileScannerController scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            children: [
              AppBar(
                title: Text(isThai ? 'สแกนบาร์โค้ด' : 'Scan Barcode'),
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: MobileScanner(
                  controller: scannerController,
                  onDetect: (capture) {
                    final List<Barcode> barcodes = capture.barcodes;
                    if (barcodes.isNotEmpty) {
                      final String code = barcodes.first.rawValue ?? "";
                      if (code.isNotEmpty) {
                        onScan(code);
                        Navigator.pop(context);
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      scannerController.dispose();
    });
  }

  Future<void> _handleScanCode(String code) async {
    final isar = Isar.getInstance()!;
    var item = await isar.merchandiseItemList.where().filter().barcodeEqualTo(code).findFirst();
    if (item != null) {
      _addToStockCountItem(item, null);
      return;
    }
    
    var pack = await isar.merchandisePackList.where().filter().barcodeEqualTo(code).findFirst();
    if (pack != null) {
      var pItem = await isar.merchandiseItemList.where().filter().idEqualTo(pack.merchandise_item_ID ?? '').findFirst();
      if (pItem != null) {
         _addToStockCountItem(pItem, pack);
         return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not found')));
  }

  Future<void> _addToStockCountItem(MerchandiseItem item, MerchandisePack? pack) async {
    final isar = Isar.getInstance()!;
    int selectedUP = 0;
    List<Map<String, dynamic>> unitPackList = [{'name': item.unitName, 'pack': null}];

    final packList = await isar.merchandisePackList
        .where()
        .filter()
        .merchandise_item_IDEqualTo(item.id)
        .findAll();
    
    packList.sort((a, b) => (a.level ?? 0).compareTo(b.level ?? 0));

    for (var p in packList) {
      if (p.id == pack?.id) { selectedUP = p.level ?? 0; }
      unitPackList.add({'name': p.packName, 'pack': p});
    }

    setState(() {
      _selectedUP = selectedUP;
      _unitPackList = unitPackList;
      _selectedItem = item;
      _selectedPack = pack;
      _searchResult = [];
      
      if (pack != null) {
        _selectedItemName = '${pack.packName} (${item.productName})';
      } else {
        _selectedItemName = item.productName ?? '';
      }
    });
  }

  void _confirmCancelItem() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isThai ? 'ยืนยันการยกเลิก' : 'Confirm Cancel'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isThai ? 'ยกเลิก' : 'No'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedItem = null;
                _selectedPack = null;
                _showAddItem = false;
              });
              Navigator.pop(context);
            },
            child: Text(isThai ? 'ตกลง' : 'Yes'),
          ),
        ],
      ),
    );
  }

  Future<void> _stockCount() async {
    debugPrint('_stockCount _selectedItem.productName = ${_selectedItem?.productName} _selectedPack.packName = ${_selectedPack?.packName} ');

    if (_selectedItem == null && _selectedPack == null) return;

    String stockType = _selectedPack != null ? 'merchandise_pack' : 'merchandise_item';
    String stockID = _selectedPack != null ? (_selectedPack!.id ?? '') : (_selectedItem!.id ?? '');
    double countQuantity = double.tryParse(_countQuantityController.text) ?? 0.0;

    debugPrint('_stockCount stockType $stockType stockID $stockID countQuantity $countQuantity');

    final isar = Isar.getInstance()!;

    double currentQuantity = 0.0;
    double unitCost = 0.0;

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

    // if FIFO จะนับสต๊อกยังไง

    debugPrint('_stockCount ms.currentQuantity = ${ms?.currentQuantity} ');

    if (ms == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isThai ? 'ไม่มีสต๊อกสินค้า' : 'Stock not found'),
          backgroundColor: Colors.red,
        ));
      }
      return;
    } else { 
      currentQuantity = ms.currentQuantity ?? 0.0; 
      unitCost = ms.unitCost ?? 0.0;
    }

    double diffQuantity = countQuantity - currentQuantity ;

    debugPrint('_stockCount diffQuantity $diffQuantity = $countQuantity - $currentQuantity unitCost $unitCost');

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
      ..isDirty = true
      ..selected = true 
      ..currentQuantity = currentQuantity 
      ..unitCost = unitCost;

    debugPrint('_stockCount stockCountItem.id = ${stockCountItem.id} seq ${stockCountItem.seq}');

    setState(() {
      _currentScItems.add(stockCountItem);
      _selectedItem = null;
      _selectedPack = null;
      _showAddItem = false;
      _countQuantityController.text = '1';
    });
  }
/*
  Future<void> _startEditItem(int index) async {
    final poItem = _currentScItems[index];
    final isar = Isar.getInstance()!;
    MerchandiseItem? item;
    MerchandisePack? pack;

    if (poItem.stockType == 'merchandise_pack') {
      pack = await isar.merchandisePackList.where().filter().idEqualTo(poItem.stockID ?? '').findFirst();
      if (pack != null) {
        item = await isar.merchandiseItemList.where().filter().idEqualTo(pack.merchandise_item_ID ?? '').findFirst();
      }
    } else {
      item = await isar.merchandiseItemList.where().filter().idEqualTo(poItem.stockID ?? '').findFirst();
    }

    if (item == null) return;

    int selectedUP = 0;
    List<Map<String, dynamic>> unitPackList = [{'name': item.unitName, 'pack': null}];

    final packList = await isar.merchandisePackList
        .where()
        .filter()
        .merchandise_item_IDEqualTo(item.id)
        .findAll();
    
    packList.sort((a, b) => (a.level ?? 0).compareTo(b.level ?? 0));

    for (var p in packList) {
      if (p.id == pack?.id) { selectedUP = p.level ?? 0; }
      unitPackList.add({'name': p.packName, 'pack': p});
    }

    setState(() {
      _selectedUP = selectedUP;
      _unitPackList = unitPackList;
      _selectedItem = item;
      _selectedPack = pack;
      _searchResult = [];
      _editingItemIndex = index;
      _showEditItem = true;
      _showAddItem = false;
      
      if (pack != null) {
        _selectedItemName = '${pack.packName} (${item?.productName})';
      } else {
        _selectedItemName = item?.productName ?? '';
      }

      
      
      
      
    });
  }

  void _updateItem() {
    if (_selectedItem == null || _editingItemIndex == null) return;
    
    double itemAmt = double.tryParse(_itemAmountController.text) ?? 0.0;
    double rQty = double.tryParse(_receivedQuantityController.text) ?? 1.0;
    double oQty = double.tryParse(_orderQuantityController.text) ?? 1.0;
    double price = double.tryParse(_unitPriceController.text) ?? 0.0;
    
    double costAmount = itemAmt;

    String priceType = _settingValue['FOC_PRICE_TYPE'] ?? 'PriceNon';
    
    if ((priceType == 'PriceNon' || priceType == 'PriceIncluded') && _vatType == 'Excluded') {
      costAmount += (costAmount * _vatPercent / 100);
    } else if (priceType == 'PriceExcluded' && _vatType == 'Included') {
      costAmount = costAmount * 100 / (_vatPercent + 100);
    }

    double unitCost = rQty > 0 ? costAmount / rQty : 0.0;

    final existingItem = _currentScItems[_editingItemIndex!];
    existingItem.stockType = _selectedPack != null ? 'merchandise_pack' : 'merchandise_item';
    existingItem.stockID = _selectedPack?.id ?? _selectedItem?.id;
    
    
    
    
    
    existingItem.lastUpdated = DateTime.now().toIso8601String();
    existingItem.isDirty = true;

    setState(() {
      _selectedItem = null;
      _selectedPack = null;
      _showEditItem = false;
      _editingItemIndex = null;
      _recalculateTotals();
    });
  }

  Widget _buildEditItemSection() {
    return Column(
      children: [
        // Item form if selected
        if (_selectedItem != null) ...[
          // Row 2
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              _selectedItemName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          // Row 3
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
            child: Wrap(
              spacing: 8.0,
              children: _unitPackList.map((up) {
                final pack = up['pack'];
                final int level = pack?.level ?? 0;
                final bool isSelected = _selectedUP == level;
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isSelected ? Colors.blue : Colors.grey[300],
                    foregroundColor: isSelected ? Colors.white : Colors.black,
                  ),
                  onPressed: () => _addToStockCountItem(_selectedItem!, pack),
                  child: Text(up['name'] ?? ''),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          // Row 5
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.25,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () {
                      setState(() {
                        _showEditItem = false;
                        _editingItemIndex = null;
                        _selectedItem = null;
                        _selectedPack = null;
                      });
                    },
                    child: Text(isThai ? 'ยกเลิก' : 'Cancel', style: const TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                    onPressed: _updateItem,
                    child: Text(isThai ? 'บันทึก' : 'Save', style: const TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
*/
  Widget _buildDetailSection() {
    if (_selectedSC == null) return const Center(child: Text('No StockCount selected'));
    final sc = _selectedSC!;
    bool isEditable = (sc.status == 'Created');

    if (_showAddItem && isEditable) {
      return _buildAddItemSection();
    }

    final stockCountLogs = isar.stockCountLogList
        .filter()
        .stock_count_IDEqualTo(sc.id)
        .sortByLastUpdated()
        .findAllSync();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 0: Header
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[200],
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (sc.code ?? ''),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (isThai ? 'สถานะ: ' : 'Status: ') + (statusText[sc.status] ?? (sc.status ?? '')),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      ...stockCountLogs.map((scLog) {
                        final user = isar.userList.filter().idEqualTo(scLog.shop_user_ID).findFirstSync();
                        String title = '';
                        if (scLog.status == 'Created') {
                          title = isThai ? 'นับโดย' : 'Counted by';
                        } else if (scLog.status == 'Partial') {
                          title = isThai ? 'ปรับปรุงบางส่วนโดย' : 'Partial adjusted by';
                        } else if (scLog.status == 'Adjusted') {
                          title = isThai ? 'ปรับปรุงโดย' : 'Adjusted by';
                        } else {
                          title = isThai ? 'ยกเลิกโดย' : 'Cancelled by';
                        }
                        
                        String formattedDate = '';
                        if (scLog.lastUpdated != null) {
                          try {
                            // formattedDate = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(scLog.lastUpdated!).toLocal());
                            formattedDate = _formatDateTime(scLog.lastUpdated);
                          } catch (e) {
                            formattedDate = scLog.lastUpdated!;
                          }
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text('$title ${user?.name ?? ''} $formattedDate'),
                        );
                      }),
                    ],
                  ),
                ),
                // const SizedBox(height: 24),
                // Middle section: Item list
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _currentScItems.length,
                  itemBuilder: (context, index) {
                    final item = _currentScItems[index];
                    if (item.status == 'Cancelled') return const SizedBox.shrink();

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
                            subtitle: Text(scAdjust ? '${_formatNumber(item.currentQuantity)}  ${details['unitName']}' : ''),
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
                                  if ((item.diffQuantity ?? 0.0) != 0) ...[
                                    Checkbox(
                                      value: item.selected,
                                      onChanged: (bool? value) {
                                        setState(() {
                                          item.selected = value ?? false;
                                        });
                                      },
                                    ),
                                  ],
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
                if (isEditable)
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

                const SizedBox(height: 16),
                TextField(
                  controller: _remarkController,
                  decoration: InputDecoration(
                    labelText: isThai ? 'หมายเหตุ' : 'Remark',
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 2,
                  readOnly: !isEditable,
                ),

                if (isEditable) ...[
                  const SizedBox(height: 16),
                  Text(
                    isThai ? 'ปรับปรุงสินค้าขาดสต๊อก เป็น' : 'Update out-of-stock products to',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ToggleButtons(
                    isSelected: [_adjustOutType == 'Sold', _adjustOutType == 'Expense'],
                    onPressed: (int index) {
                      setState(() {
                        _adjustOutType = index == 0 ? 'Sold' : 'Expense';
                      });
                    },
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(isThai ? 'ขาย' : 'Sold'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(isThai ? 'ค่าใช้จ่าย' : 'Expense'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        // Footer fixed bottom Row 3
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey[200],
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: () {
                  if (sc.status == 'Created') {
                    return [
                      ElevatedButton(
                        onPressed: () => _updateStockCount('Created'),
                        child: Text(isThai ? 'บันทึก' : 'Save'),
                      ),
                      if (scAdjust)
                        ElevatedButton(
                          onPressed: () => _updateStockCount('Adjusted'),
                          child: Text(isThai ? 'ปรับปรุง' : 'Adjust'),
                        ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: _confirmDeleteStockCount,
                        child: Text(isThai ? 'ยกเลิก' : 'Cancelled', style: const TextStyle(color: Colors.white)),
                      ),
                    ];
                  } else if (sc.status == 'Adjusted') {
                    return [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: _confirmDeleteStockCount,
                        child: Text(isThai ? 'ยกเลิก' : 'Cancelled', style: const TextStyle(color: Colors.white)),
                      )
                    ];
                  }
                  return <Widget>[];
                }(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _adjustStockCount(StockCount sc) async {
    final isDebug = true;

    if (isDebug) { debugPrint('_adjustStockCount sc.code: ${sc.code}, sc.status: ${sc.status}'); }

    String status = sc.status ?? '';

    for (var stockCountItem in _currentScItems) {
      if (stockCountItem.selected) {
        if ((stockCountItem.diffQuantity ?? 0.0) != 0.0) {
          if (await createStockAdjustItem(stockCountItem)) {
            if (status == 'Created') { status = 'Adjusted'; }
          }
        }
      } else if ((stockCountItem.diffQuantity ?? 0.0) != 0.0 && status == 'Adjusted') {
        status = 'Partial';
      }
    }

    if (isDebug) { debugPrint('_adjustStockCount new status: $status, sc.status: ${sc.status}'); }

    if (status != sc.status) {
      sc.status = status;
      sc.lastUpdated = DateTime.now().toIso8601String();
      sc.isDirty = true;

      final scLog = StockCountLog()
        ..id = const Uuid().v4()
        ..stock_count_ID = sc.id
        ..status = status
        ..remark = _remarkController.text
        ..shop_user_ID = int.tryParse(_config.UserID ?? '0') ?? 0
        ..lastUpdated = DateTime.now().toIso8601String()
        ..isDirty = true;

      await isar.writeTxn(() async {
        await isar.stockCountList.put(sc);
        await isar.stockCountLogList.put(scLog);
      });

      if (isDebug) { debugPrint('_adjustStockCount updated sc.code: ${sc.code}, sc.status: ${sc.status}, sc.lastUpdated: ${sc.lastUpdated}, sc.isDirty: ${sc.isDirty}'); }
    }
  }

  Future<bool> createStockAdjustItem(StockCountItem stockCountItem) async {
    debugPrint('createStockAdjustItem stockCountItem.id = ${stockCountItem.id}');

    var ms = await isar.merchandiseStockList
        .filter()
        .storeTypeEqualTo('shop_branch')
        .and()
        .storeIDEqualTo(int.tryParse(widget.config.shop_branch_ID ?? '0') ?? 0)
        .and()
        .stockTypeEqualTo(stockCountItem.stockType ?? '')
        .and()
        .stockIDEqualTo(stockCountItem.stockID ?? '')
        .findFirst();

    if (ms == null) {
      debugPrint('createStockAdjustItem ms is null');
      return false;
    } else {
      debugPrint('createStockAdjustItem ms id = ${ms?.id} unitCost ${ms?.unitCost}');

      String adjustType = ((stockCountItem.diffQuantity ?? 0.0) > 0) ? 'In' : _adjustOutType;

      var sa = await isar.stockAdjustList
          .filter()
          .stock_count_IDEqualTo(stockCountItem.stock_count_ID ?? '')
          .and()
          .adjustTypeEqualTo(adjustType)
          .findFirst();

      if (sa == null) {
        String code = await GeneralServices.getDocumentCode('STOCK_ADJUST');
        String saID = const Uuid().v4();

        sa = StockAdjust() 
          ..id = saID
          ..code = code
          ..stock_count_ID = stockCountItem.stock_count_ID
          ..adjustType = adjustType 
          ..status = 'Adjusted'
          ..lastUpdated = DateTime.now().toIso8601String()
          ..isDirty = true;

        final saLog = StockAdjustLog()
          ..id = const Uuid().v4()
          ..stock_adjust_ID = saID
          ..status = 'Adjusted'
          ..remark = _remarkController.text
          ..shop_user_ID = int.tryParse(_config.UserID ?? '0') ?? 0
          ..lastUpdated = DateTime.now().toIso8601String()
          ..isDirty = true;

        await isar.writeTxn(() async {
          await isar.stockAdjustList.put(sa!);
          await isar.stockAdjustLogList.put(saLog);
        });
      }

      ms.currentQuantity = (ms.currentQuantity ?? 0) + (stockCountItem.diffQuantity ?? 0.0);
      ms.availableQuantity = (ms.availableQuantity ?? 0) + (stockCountItem.diffQuantity ?? 0.0);
      ms.lastUpdated = DateTime.now().toIso8601String();
      ms.isDirty = true;

      final saItem = StockAdjustItem()
        ..id = const Uuid().v4()
        ..stock_adjust_ID = sa!.id
        ..stock_count_item_ID = stockCountItem.id
        ..unitCost = ms.unitCost
        ..adjustQuantity = stockCountItem.diffQuantity 
        ..currentQuantity = ms.currentQuantity 
        ..status = 'Adjusted'
        ..lastUpdated = DateTime.now().toIso8601String()
        ..isDirty = true;

      debugPrint('createStockAdjustItem saItem id = ${saItem.id} stock_adjust_ID = ${saItem.stock_adjust_ID} stock_count_item_ID = ${saItem.stock_count_item_ID} unitCost = ${saItem.unitCost} adjustQuantity = ${saItem.adjustQuantity} currentQuantity = ${saItem.currentQuantity}');

      await isar.writeTxn(() async {
        await isar.stockAdjustItemList.put(saItem);
        await isar.merchandiseStockList.put(ms);
      });
      
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isThai ? 'นับสต๊อก' : 'Stock Count'),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.home),
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (context) => PPosScreen(config: _config),
                ),
                (route) => false,
              );
            },
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.list_bullet),
            onPressed: () {
              setState(() {
                _currentSection = 'List';
              });
            },
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.refresh),
            onPressed: () async {
              await SyncService.syncPurchaseOrder(_config);
              _handleSearchList();
            },
          ),
          if (scCreate || scFull)
            IconButton(
              icon: const Icon(CupertinoIcons.add),
              onPressed: () {
                setState(() {
                  _currentSection = 'Add';
                });
              },
            ),
        ],
      ),
      body: _currentSection == 'List'
          ? _buildListSection()
          : _currentSection == 'Add'
              ? _buildAddSection()
              : _buildDetailSection(),
    );
  }
}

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
