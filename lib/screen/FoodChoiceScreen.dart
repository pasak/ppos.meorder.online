import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';

class FoodChoiceScreen extends StatefulWidget {
  final EnvConfig config;
  final String parentType;
  final String parentID;
  const FoodChoiceScreen({super.key, required this.config, required this.parentType, required this.parentID});

  @override
  State<FoodChoiceScreen> createState() => _FoodChoiceScreenState();
}

class _FoodChoiceScreenState extends State<FoodChoiceScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<FoodSize> _foodSizes = [];
  List<FoodChoice> _foodChoices = [];
  String _error = '';
  String _title = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _getTitle();
    _fetchFoodSizes();
    _fetchFoodChoices();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      // Assuming FO_FOOD_CHOICE or similar, if not fallback to FO_FOOD_ITEM
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_CHOICE');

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

  Future<void> _getTitle() async {
    final isar = Isar.getInstance()!;
    if (widget.parentType == 'food_item') {
      final parent = await isar.foodItemList.filter().idEqualTo(widget.parentID).findFirst();
      if (parent != null) {
        setState(() {
          _title = isThai ? 'ตัวเลือก ของรายการอาหาร ' + (parent.thaiName ?? '')
                          : 'Choice of item ' + (parent.englishName ?? '');
        });
      }
    } else {
      final parent = await isar.foodOptionList.filter().idEqualTo(widget.parentID).findFirst();
      if (parent != null) {
        setState(() {
          _title = isThai ? 'ตัวเลือก ของกลุ่มตัวเลือก ' + (parent.thaiName ?? '')
                          : 'Choice of group ' + (parent.englishName ?? '');
        });
      }
    }
  }

  Future<void> _fetchFoodSizes() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      String? categoryID;
      
      if (widget.parentType == 'food_item') {
        final item = await isar.foodItemList.filter().idEqualTo(widget.parentID).findFirst();
        categoryID = item?.food_category_ID;
      } else {
        final option = await isar.foodOptionList.filter().idEqualTo(widget.parentID).findFirst();
        if (option != null) {
          final item = await isar.foodItemList.filter().idEqualTo(option.food_item_ID).findFirst();
          categoryID = item?.food_category_ID;
        }
      }

      if (categoryID != null) {
        final rawData = await isar.foodSizeList.filter()
            .isActiveEqualTo(isActiveStr)
            .parentTypeEqualTo('food_category')
            .parentIDEqualTo(categoryID)
            .findAll();
        
        setState(() {
          _foodSizes = rawData;
          _foodSizes.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
        });
      }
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

  Future<void> _fetchFoodChoices() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawData = await isar.foodChoiceList.filter()
          .isActiveEqualTo(isActiveStr)
          .parentTypeEqualTo(widget.parentType)
          .parentIDEqualTo(widget.parentID)
          .findAll();
      
      for (var item in rawData) {
        item.sizes = await isar.foodChoiceSizeList.filter().food_choice_IDEqualTo(item.id).findAll();
        for (var itemSize in item.sizes!) {
          final foodSize = await isar.foodSizeList.filter().idEqualTo(itemSize.food_size_ID).findFirst();
          if (foodSize != null) {
            itemSize.name = isThai ? foodSize.thaiName : foodSize.englishName;
            itemSize.priceText = itemSize.price! == itemSize.price!.toInt() 
              ? itemSize.price!.toInt().toString() 
              : itemSize.price!.toString();
          }
        }
      }

      setState(() {
        _foodChoices = rawData;
        _foodChoices.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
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

  Future<void> _saveFoodChoice(FoodChoice? item, Map<String, dynamic> data, {Map<String, dynamic>? sizeData}) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        FoodChoice? target;
        if (item != null) {
          target = await isar.foodChoiceList.filter().idEqualTo(item.id).findFirst();
        }
        
        target ??= FoodChoice()
          ..id = const Uuid().v4()
          ..parentType = widget.parentType
          ..parentID = widget.parentID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.kitchenName = data['kitchenName'];
        target.seq = data['seq'];
        target.price = data['price'];
        target.currency_ID = 'THB';
        target.isServeTable = data['isServeTable'];
        target.isTakeAway = data['isTakeAway'];
        target.isDelivery = data['isDelivery'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.foodChoiceList.put(target);

        if (sizeData != null && _foodSizes.isNotEmpty) {
          for (var foodSize in _foodSizes) {
            bool isChecked = sizeData['active_${foodSize.id}'] ?? false;
            String priceStr = sizeData['price_${foodSize.id}'] ?? '';
            double sizePrice = double.tryParse(priceStr) ?? 0;
            
            FoodChoiceSize? itemSize;
            if (item != null && item.sizes != null) {
              try {
                itemSize = item.sizes!.firstWhere((element) => element.food_size_ID == foodSize.id);
              } catch (e) {}
            }

            if (isChecked) {
              if (itemSize == null) {
                final newItemSize = FoodChoiceSize()
                  ..id = const Uuid().v4()
                  ..food_choice_ID = target.id
                  ..food_size_ID = foodSize.id
                  ..price = sizePrice
                  ..isActive = 'Y'
                  ..isDirty = true
                  ..lastUpdated = DateTime.now().toIso8601String();
                await isar.foodChoiceSizeList.put(newItemSize);
              } else {
                itemSize.price = sizePrice;
                itemSize.isActive = 'Y';
                itemSize.isDirty = true;
                itemSize.lastUpdated = DateTime.now().toIso8601String();
                await isar.foodChoiceSizeList.put(itemSize);
              }
            } else {
              if (itemSize != null) {
                itemSize.isActive = 'N';
                itemSize.isDirty = true;
                itemSize.lastUpdated = DateTime.now().toIso8601String();
                await isar.foodChoiceSizeList.put(itemSize);
              }
            }
          }
        }
      });

      await SyncService.syncMaster(widget.config);
      await _fetchFoodChoices();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  Future<void> _showEditDialog({FoodChoice? item}) async {
    final thaiNameCtrl = TextEditingController(text: item?.thaiName ?? '');
    final englishNameCtrl = TextEditingController(text: item?.englishName ?? '');
    final kitchenNameCtrl = TextEditingController(text: item?.kitchenName ?? '');
    String priceText = '0';
    if (item?.price != null) {
      priceText = item!.price! == item!.price!.toInt() 
          ? item!.price!.toInt().toString() 
          : item!.price!.toString();
    }
    final priceCtrl = TextEditingController(text: priceText);
    final seqCtrl = TextEditingController(text: item?.seq?.toString() ?? '1');
    
    bool isActive = (item?.isActive ?? 'Y') == 'Y';
    bool isServeTable = (item?.isServeTable ?? 'Y') == 'Y';
    bool isTakeAway = (item?.isTakeAway ?? 'Y') == 'Y';
    bool isDelivery = (item?.isDelivery ?? 'N') == 'Y';

    Map<String, TextEditingController> sizePriceCtrls = {};
    Map<String, bool> sizeActiveMap = {};

    if (_foodSizes.isNotEmpty) {
      for (var foodSize in _foodSizes) {
        FoodChoiceSize? itemSize;
        if (item != null && item.sizes != null) {
          try {
            itemSize = item.sizes!.firstWhere((element) => element.food_size_ID == foodSize.id);
          } catch (e) {}
        }
        
        String pText = '';
        if (itemSize != null && itemSize.price != null) {
          pText = itemSize.price! == itemSize.price!.toInt()
              ? itemSize.price!.toInt().toString()
              : itemSize.price!.toString();
        }
        
        sizePriceCtrls[foodSize.id!] = TextEditingController(text: pText);
        sizeActiveMap[foodSize.id!] = (itemSize?.isActive == 'Y');
      }
    }

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(item == null ? (isThai ? 'เพิ่มตัวเลือก' : 'Add Choice') : (isThai ? 'แก้ไขตัวเลือก' : 'Edit Choice')),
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
                    TextField(
                      controller: priceCtrl, 
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: isThai? 'ราคา' : 'Price', border: const OutlineInputBorder())
                    ),
                    // Price by Size
                    if (_foodSizes.isNotEmpty) ...[
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Text(isThai ? 'ราคาตามขนาด' : 'Price by size', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      ..._foodSizes.map((foodSize) {
                        return Row(
                          children: [
                            Checkbox(
                              value: sizeActiveMap[foodSize.id],
                              onChanged: (val) {
                                setStateDialog(() { sizeActiveMap[foodSize.id!] = val ?? false; });
                              },
                            ),
                            Expanded(
                              child: Text(isThai ? '${foodSize.thaiName ?? ''} ราคา ' : '${foodSize.englishName ?? ''} price '),
                            ),
                            SizedBox(
                              width: 100,
                              child: TextField(
                                controller: sizePriceCtrls[foodSize.id],
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(border: OutlineInputBorder()),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],

                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: Text(isThai ? 'ทานที่ร้าน' : 'Serve Table'),
                      value: isServeTable,
                      onChanged: (val) {
                        setStateDialog(() { isServeTable = val; });
                      },
                    ),
                    SwitchListTile(
                      title: Text(isThai ? 'กลับบ้าน' : 'Take Away'),
                      value: isTakeAway,
                      onChanged: (val) {
                        setStateDialog(() { isTakeAway = val; });
                      },
                    ),
                    SwitchListTile(
                      title: Text(isThai ? 'เดลิเวอรี่' : 'Delivery'),
                      value: isDelivery,
                      onChanged: (val) {
                        setStateDialog(() { isDelivery = val; });
                      },
                    ),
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
                  onPressed: () async {
                    if (context.mounted) {
                      Navigator.pop(context);
                      
                      Map<String, dynamic> sizeData = {};
                      for (var foodSize in _foodSizes) {
                        sizeData['active_${foodSize.id}'] = sizeActiveMap[foodSize.id];
                        sizeData['price_${foodSize.id}'] = sizePriceCtrls[foodSize.id]?.text;
                      }

                      _saveFoodChoice(item, {
                        'thaiName': thaiNameCtrl.text.trim(),
                        'englishName': englishNameCtrl.text.trim(),
                        'kitchenName': kitchenNameCtrl.text.trim(),
                        'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                        'seq': int.tryParse(seqCtrl.text.trim()) ?? 1,
                        'isServeTable': isServeTable ? 'Y' : 'N',
                        'isTakeAway': isTakeAway ? 'Y' : 'N',
                        'isDelivery': isDelivery ? 'Y' : 'N',
                        'isActive': isActive ? 'Y' : 'N',
                      }, sizeData: sizeData);
                    }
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

  void _showStatusChangeConfirmDialog(FoodChoice item, String newStatus) {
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
              _saveFoodChoice(item, {
                'thaiName': item.thaiName,
                'englishName': item.englishName,
                'kitchenName': item.kitchenName,
                'price': item.price,
                'seq': item.seq,
                'isServeTable': item.isServeTable,
                'isTakeAway': item.isTakeAway,
                'isDelivery': item.isDelivery,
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
                    tooltip: isThai ? 'เพิ่มตัวเลือก' : 'Add Choice',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchFoodChoices();
                  },
                  tooltip: isThai ? 'ให้บริการ' : 'Served',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchFoodChoices();
                  },
                  tooltip: isThai ? 'ไม่ให้บริการ' : 'UnServed',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                    _title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ]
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
            child: _isLoading && _foodChoices.isEmpty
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
                          onRefresh: _fetchFoodChoices,
                          child: _foodChoices.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลตัวเลือก' : 'No Choices')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _foodChoices.length,
                                  itemBuilder: (context, index) {
                                    final item = _foodChoices[index];
                                    final title = isThai ? (item.thaiName ?? '') : (item.englishName ?? '');
                                    final isActive = item.isActive == 'Y';
                                    
                                    String priceText = '0';
                                    if ((item.sizes == null || item.sizes!.isEmpty) && item.price != null) {
                                      priceText = item.price! == item.price!.toInt()
                                          ? item.price!.toInt().toString()
                                          : item.price!.toString();
                                    } else {
                                      priceText = '';
                                      if (item.sizes != null) {
                                        for (var itemSize in item.sizes!) {
                                          if (itemSize.isActive == 'Y') {
                                            if (priceText != '') { priceText = priceText + ', '; }
                                            priceText = priceText + '${itemSize.name ?? ''} ${itemSize.priceText ?? ''}';
                                          }
                                        }
                                      }
                                    }

                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(title.isNotEmpty ? title : 'No Name'),
                                        subtitle: Text(isThai ? 'ราคา: $priceText' : 'Price: $priceText'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(item: item),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(item, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(item, 'Y'),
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
