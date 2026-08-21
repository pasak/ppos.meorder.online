import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:meorder_ppos/screen/FoodChoiceScreen.dart';
class FoodOptionScreen extends StatefulWidget {
  final EnvConfig config;
  final String foodItemID;
  const FoodOptionScreen({super.key, required this.config, required this.foodItemID});

  @override
  State<FoodOptionScreen> createState() => _FoodOptionScreenState();
}

class _FoodOptionScreenState extends State<FoodOptionScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<FoodOption> _foodOptions = [];
  String _error = '';
  String _foodItemName = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _getFoodItemName();
    _fetchFoodOptions();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_OPTION');
      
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

  Future<void> _getFoodItemName() async {
    final isar = Isar.getInstance()!;
    final foodItem = await isar.foodItemList.filter()
        .idEqualTo(widget.foodItemID)
        .findFirst();
    setState(() {
      _foodItemName = isThai ? foodItem?.thaiName ?? '' : foodItem?.englishName ?? '';
    });
  }

  Future<void> _fetchFoodOptions() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawData = await isar.foodOptionList.filter()
          .isActiveEqualTo(isActiveStr)
          .food_item_IDEqualTo(widget.foodItemID)
          .findAll();
      
      setState(() {
        _foodOptions = rawData;
        _foodOptions.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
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

  Future<void> _saveFoodOption(FoodOption? option, Map<String, dynamic> data) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        FoodOption? target;
        if (option != null) {
          target = await isar.foodOptionList.filter().idEqualTo(option.id).findFirst();
        }
        
        target ??= FoodOption()
          ..id = const Uuid().v4()
          ..food_item_ID = widget.foodItemID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.seq = data['seq'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.foodOptionList.put(target);
      });

      await SyncService.syncMaster(widget.config);

      await _fetchFoodOptions();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _showEditDialog({FoodOption? option}) {
    final thaiNameCtrl = TextEditingController(text: option?.thaiName ?? '');
    final englishNameCtrl = TextEditingController(text: option?.englishName ?? '');
    final seqCtrl = TextEditingController(text: option?.seq?.toString() ?? '1');
    
    bool isActive = (option?.isActive ?? 'Y') == 'Y';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(option == null ? (isThai ? 'เพิ่มกลุ่มตัวเลือก' : 'Add Option') : (isThai ? 'แก้ไขกลุ่มตัวเลือก' : 'Edit Option')),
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
                    _saveFoodOption(option, {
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

  void _showStatusChangeConfirmDialog(FoodOption option, String newStatus) {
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
              _saveFoodOption(option, {
                'thaiName': option.thaiName,
                'englishName': option.englishName,
                'seq': option.seq,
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
                    tooltip: isThai ? 'เพิ่มกลุ่มตัวเลือก' : 'Add Option',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchFoodOptions();
                  },
                  tooltip: isThai ? 'ให้บริการ' : 'Served',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchFoodOptions();
                  },
                  tooltip: isThai ? 'ไม่ให้บริการ' : 'UnServed',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  isThai ? 'กลุ่มตัวเลือก ของ $_foodItemName' : 'Options for $_foodItemName',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  activeSelected 
                      ? (isThai ? 'สถานะ: ให้บริการ' : 'Status: Served') 
                      : (isThai ? 'สถานะ: ไม่ให้บริการ' : 'Status: UnServed'),
                  style: const TextStyle(fontSize: 16, color: Colors.black),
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
            child: _isLoading && _foodOptions.isEmpty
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
                          onRefresh: _fetchFoodOptions,
                          child: _foodOptions.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลตัวเลือก' : 'No Options')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _foodOptions.length,
                                  itemBuilder: (context, index) {
                                    final option = _foodOptions[index];
                                    final title = isThai ? (option.thaiName ?? '') : (option.englishName ?? '');
                                    final isActive = option.isActive == 'Y';
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(title.isNotEmpty ? title : 'No Name'),
                                        subtitle: Text(isThai ? 'ลำดับ: ${option.seq ?? 0}' : 'Sequence: ${option.seq ?? 0}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              IconButton(
                                                icon: const Icon(CupertinoIcons.list_number, color: Colors.orange),
                                                onPressed: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) => FoodChoiceScreen(config: widget.config, parentType: 'food_option', parentID: option.id!),
                                                    ),
                                                  );
                                                },
                                              ),
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(option: option),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(option, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(option, 'Y'),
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
