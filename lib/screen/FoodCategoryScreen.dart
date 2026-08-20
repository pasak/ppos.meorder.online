import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:meorder_ppos/screen/FoodSizeScreen.dart';
import 'package:meorder_ppos/screen/FoodItemScreen.dart';

class FoodCategoryScreen extends StatefulWidget {
  final EnvConfig config;
  const FoodCategoryScreen({super.key, required this.config});

  @override
  State<FoodCategoryScreen> createState() => _FoodCategoryScreenState();
}

class _FoodCategoryScreenState extends State<FoodCategoryScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<FoodCategory> _foodCategories = [];
  String _error = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  bool canReadSize = false;
  bool canReadItem = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchFoodCategories();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_CATEGORY');
      final mpSize = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_SIZE');
      final mpItem = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_ITEM');
      
      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          canCreate = (mp?.canCreate ?? 'N') == 'Y';
          canUpdate = (mp?.canUpdate ?? 'N') == 'Y';
          canDelete = (mp?.canDelete ?? 'N') == 'Y';
          canReadSize = (mpSize?.canCreate ?? 'N') == 'Y';
          canReadItem = (mpItem?.canCreate ?? 'N') == 'Y';
        });
      }
    }
  }

  Future<void> _fetchFoodCategories() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawData = await isar.foodCategoryList.filter().isActiveEqualTo(isActiveStr).findAll();
      
      setState(() {
        _foodCategories = rawData;
        _foodCategories.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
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

  Future<void> _saveFoodCategory(FoodCategory? category, Map<String, dynamic> data) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        FoodCategory? target;
        if (category != null) {
          target = await isar.foodCategoryList.filter().idEqualTo(category.id).findFirst();
        }
        
        target ??= FoodCategory()
          ..id = const Uuid().v4()
          ..parentType = 'shop'
          ..parentID = widget.config.shop_ID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.seq = data['seq'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.foodCategoryList.put(target);
      });

      await SyncService.syncMaster(widget.config);

      await _fetchFoodCategories();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _showEditDialog({FoodCategory? category}) {
    final thaiNameCtrl = TextEditingController(text: category?.thaiName ?? '');
    final englishNameCtrl = TextEditingController(text: category?.englishName ?? '');
    final seqCtrl = TextEditingController(text: category?.seq?.toString() ?? '1');
    
    bool isActive = (category?.isActive ?? 'Y') == 'Y';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(category == null ? (isThai ? 'เพิ่มหมวดหมู่อาหาร' : 'Add Food Category') : (isThai ? 'แก้ไขหมวดหมู่อาหาร' : 'Edit Food Category')),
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
                    _saveFoodCategory(category, {
                      'thaiName': thaiNameCtrl.text.trim(),
                      'englishName': englishNameCtrl.text.trim(),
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

  void _showStatusChangeConfirmDialog(FoodCategory category, String newStatus) {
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
              _saveFoodCategory(category, {
                'thaiName': category.thaiName,
                'englishName': category.englishName,
                'seq': category.seq,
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
                    tooltip: isThai ? 'เพิ่มหมวดหมู่อาหาร' : 'Add Food Category',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchFoodCategories();
                  },
                  tooltip: isThai ? 'ให้บริการ' : 'Served',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchFoodCategories();
                  },
                  tooltip: isThai ? 'ไม่ให้บริการ' : 'UnServed',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  isThai ? 'หมวดหมู่อาหาร ' : 'Food Category ',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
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
            child: _isLoading && _foodCategories.isEmpty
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
                          onRefresh: _fetchFoodCategories,
                          child: _foodCategories.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลหมวดหมู่อาหาร' : 'No Food Categories')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _foodCategories.length,
                                  itemBuilder: (context, index) {
                                    final category = _foodCategories[index];
                                    final title = isThai ? (category.thaiName ?? '') : (category.englishName ?? '');
                                    final isActive = category.isActive == 'Y';
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(title.isNotEmpty ? title : 'No Name'),
                                        subtitle: Text(isThai ? 'ลำดับ: ${category.seq ?? 0}' : 'Sequence: ${category.seq ?? 0}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canReadSize)
                                                IconButton(
                                                  icon: const Icon(CupertinoIcons.resize, color: Colors.orange),
                                                  onPressed: () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) => FoodSizeScreen(config: widget.config, foodCategoryID: category.id!),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              if (canReadItem)
                                                IconButton(
                                                  icon: const Icon(CupertinoIcons.list_bullet, color: Colors.purple),
                                                  onPressed: () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) => FoodItemScreen(config: widget.config, foodCategoryID: category.id!),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(category: category),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(category, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(category, 'Y'),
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
