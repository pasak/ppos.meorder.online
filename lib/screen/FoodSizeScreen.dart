import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';

class FoodSizeScreen extends StatefulWidget {
  final EnvConfig config;
  final String foodCategoryID;
  const FoodSizeScreen({super.key, required this.config, required this.foodCategoryID});

  @override
  State<FoodSizeScreen> createState() => _FoodSizeScreenState();
}

class _FoodSizeScreenState extends State<FoodSizeScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<FoodSize> _foodSizes = [];
  String _error = '';
  String _foodCategorieName = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _getFoodCategoryName();
    _fetchFoodSizes();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_SIZE');
      
      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          canCreate = (mp?.canCreate ?? 'N') == 'Y';
          canUpdate = (mp?.canUpdate ?? 'N') == 'Y';
          canDelete = (mp?.canDelete ?? 'N') == 'Y';
        });
      }
    }
  }

  Future<void> _getFoodCategoryName() async {
    final isar = Isar.getInstance()!;
    final foodCategory = await isar.foodCategoryList.filter()
        .idEqualTo(widget.foodCategoryID)
        .findFirst();
    setState(() {
      _foodCategorieName = isThai ? foodCategory?.thaiName ?? '' : foodCategory?.englishName ?? '';
    });
  }

  Future<void> _fetchFoodSizes() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawData = await isar.foodSizeList.filter()
          .isActiveEqualTo(isActiveStr)
          .parentTypeEqualTo('food_category')
          .parentIDEqualTo(widget.foodCategoryID)
          .findAll();
      
      setState(() {
        _foodSizes = rawData;
        _foodSizes.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
      });
    } catch (e) {
      setState(() {
        _error = 'Error loading data: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _saveFoodSize(FoodSize? size, Map<String, dynamic> data) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        FoodSize? target;
        if (size != null) {
          target = await isar.foodSizeList.filter().idEqualTo(size.id).findFirst();
        }
        
        target ??= FoodSize()
          ..id = const Uuid().v4()
          ..parentType = 'food_category'
          ..parentID = widget.foodCategoryID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.kitchenName = data['kitchenName'];
        target.seq = data['seq'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.foodSizeList.put(target);
      });

      await SyncService.syncMaster(widget.config);

      await _fetchFoodSizes();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _showEditDialog({FoodSize? size}) {
    final thaiNameCtrl = TextEditingController(text: size?.thaiName ?? '');
    final englishNameCtrl = TextEditingController(text: size?.englishName ?? '');
    final kitchenNameCtrl = TextEditingController(text: size?.kitchenName ?? '');
    final seqCtrl = TextEditingController(text: size?.seq?.toString() ?? '1');
    
    bool isActive = (size?.isActive ?? 'Y') == 'Y';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(size == null ? (isThai ? 'เพิ่มขนาดอาหาร' : 'Add Food Size') : (isThai ? 'แก้ไขขนาดอาหาร' : 'Edit Food Size')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: seqCtrl, 
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: isThai? 'ลำดับ' : 'Sequence', border: const OutlineInputBorder())
                    ),
                    const SizedBox(height: 8),
                    TextField(controller: thaiNameCtrl, decoration: InputDecoration(labelText: isThai? 'ชื่อภาษาไทย' : 'Thai Name', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: englishNameCtrl, decoration: InputDecoration(labelText: isThai? 'ชื่อภาษาอังกฤษ' : 'English Name', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: kitchenNameCtrl, decoration: InputDecoration(labelText: isThai? 'ชื่อสำหรับแสดงที่ครัว' : 'Kitchen Name', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: Text(isThai ? 'ให้บริการ' : 'Served'),
                      value: isActive,
                      onChanged: (val) {
                        setStateDialog(() { isActive = val; });
                      },
                    )
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(isThai ? 'ยกเลิก' : 'Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _saveFoodSize(size, {
                      'thaiName': thaiNameCtrl.text.trim(),
                      'englishName': englishNameCtrl.text.trim(),
                      'kitchenName': kitchenNameCtrl.text.trim(),
                      'seq': int.tryParse(seqCtrl.text.trim()) ?? 1,
                      'isActive': isActive ? 'Y' : 'N',
                    });
                  },
                  child: Text(isThai ? 'บันทึก' : 'Save'),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showStatusChangeConfirmDialog(FoodSize size, String newStatus) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(newStatus == 'N' 
            ? (isThai ? 'ยืนยันการลบ' : 'Confirm delete')
            : (isThai ? 'ยืนยันการกู้คืน' : 'Confirm undelete')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isThai ? 'ยกเลิก' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _saveFoodSize(size, {
                'thaiName': size.thaiName,
                'englishName': size.englishName,
                'kitchenName': size.kitchenName,
                'seq': size.seq,
                'isActive': newStatus,
              });
            },
            child: Text(isThai ? 'ยืนยัน' : 'Confirm'),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.home, color: Colors.black),
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => PPosScreen(config: widget.config)),
                      (Route<dynamic> route) => false,
                    );
                  },
                ),
                GeneralServices.getAdminPopupMenuButton(context, widget.config, _adminMenuList, isThai),
                if (canCreate)
                  IconButton(
                    icon: Icon(CupertinoIcons.add, color: canCreate ? Colors.black : Colors.grey),
                    onPressed: (canCreate) ? () => _showEditDialog() : null,
                    tooltip: isThai ? 'เพิ่มขนาดอาหาร' : 'Add Food Size',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchFoodSizes();
                  },
                  tooltip: isThai ? 'ให้บริการ' : 'Served',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchFoodSizes();
                  },
                  tooltip: isThai ? 'ไม่ให้บริการ' : 'UnServed',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                    isThai ? 'ขนาด ของหมวดหมู่อาหาร ${_foodCategorieName}' : 'Size of food category ${_foodCategorieName}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ]
            ),
            Row(
              children: [
                Text(
                  activeSelected 
                      ? (isThai ? 'สถานะ: ให้บริการ' : 'Status: Served') 
                      : (isThai ? 'สถานะ: ไม่ให้บริการ' : 'Status: UnServed'),
                  style: const TextStyle(fontSize: 20, color: Colors.black),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          _buildTopHeader(),
          Expanded(
            child: _isLoading && _foodSizes.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      if (_error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(_error, style: const TextStyle(color: Colors.red)),
                        ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _fetchFoodSizes,
                          child: _foodSizes.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลขนาดอาหาร' : 'No Food Sizes')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _foodSizes.length,
                                  itemBuilder: (context, index) {
                                    final size = _foodSizes[index];
                                    final title = isThai ? (size.thaiName ?? '') : (size.englishName ?? '');
                                    final isActive = size.isActive == 'Y';
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(title.isNotEmpty ? title : 'No Name'),
                                        subtitle: Text(isThai ? 'ลำดับ: ${size.seq ?? 0}' : 'Sequence: ${size.seq ?? 0}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(size: size),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(size, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(size, 'Y'),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
