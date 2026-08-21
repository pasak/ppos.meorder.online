import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:path_provider/path_provider.dart';
import 'package:meorder_ppos/screen/FoodOptionScreen.dart';
import 'package:meorder_ppos/screen/FoodChoiceScreen.dart';
class FoodItemScreen extends StatefulWidget {
  final EnvConfig config;
  final String foodCategoryID;
  const FoodItemScreen({super.key, required this.config, required this.foodCategoryID});

  @override
  State<FoodItemScreen> createState() => _FoodItemScreenState();
}

class _FoodItemScreenState extends State<FoodItemScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<FoodSize> _foodSizes = [];
  List<FoodItem> _foodItems = [];
  String _error = '';
  String _foodCategorieName = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;
  bool canReadOption = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _getFoodCategoryName();
    _fetchFoodSizes();
    _fetchFoodItems();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_ITEM');
      final mpOption = await GeneralServices.getRoleMasterPermission(roleID, 'FO_FOOD_OPTION');

      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          canCreate = (mp?.canCreate ?? 'N') == 'Y';
          canUpdate = (mp?.canUpdate ?? 'N') == 'Y';
          canDelete = (mp?.canDelete ?? 'N') == 'Y';
          canReadOption = (mpOption?.canRead ?? 'N') == 'Y';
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

  Future<void> _fetchFoodItems() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawData = await isar.foodItemList.filter()
          .isActiveEqualTo(isActiveStr)
          .food_category_IDEqualTo(widget.foodCategoryID)
          .findAll();
      
      for (var item in rawData) {
        item.sizes = await isar.foodItemSizeList.filter().food_item_IDEqualTo(item.id).findAll();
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
        _foodItems = rawData;
        _foodItems.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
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

  Future<void> _saveFoodItem(FoodItem? item, Map<String, dynamic> data, {Map<String, dynamic>? sizeData}) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        FoodItem? target;
        if (item != null) {
          target = await isar.foodItemList.filter().idEqualTo(item.id).findFirst();
        }
        
        target ??= FoodItem()
          ..id = const Uuid().v4()
          ..food_category_ID = widget.foodCategoryID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.kitchenName = data['kitchenName'];
        target.seq = data['seq'];
        target.price = data['price'];
        target.currency_ID = 'THB';
        target.localPicture = data['localPicture'];
        target.isRecommend = data['isRecommend'];
        target.isServeTable = data['isServeTable'];
        target.isTakeAway = data['isTakeAway'];
        target.isDelivery = data['isDelivery'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.foodItemList.put(target);

        if (sizeData != null && _foodSizes.isNotEmpty) {
          for (var foodSize in _foodSizes) {
            bool isChecked = sizeData['active_${foodSize.id}'] ?? false;
            String priceStr = sizeData['price_${foodSize.id}'] ?? '';
            double sizePrice = double.tryParse(priceStr) ?? 0;
            
            FoodItemSize? itemSize;
            if (item != null && item.sizes != null) {
              try {
                itemSize = item.sizes!.firstWhere((element) => element.food_size_ID == foodSize.id);
              } catch (e) {}
            }

            if (isChecked) {
              if (itemSize == null) {
                final newItemSize = FoodItemSize()
                  ..id = const Uuid().v4()
                  ..food_item_ID = target.id
                  ..food_size_ID = foodSize.id
                  ..price = sizePrice
                  ..isActive = 'Y'
                  ..isDirty = true
                  ..lastUpdated = DateTime.now().toIso8601String();
                await isar.foodItemSizeList.put(newItemSize);
              } else {
                itemSize.price = sizePrice;
                itemSize.isActive = 'Y';
                itemSize.isDirty = true;
                itemSize.lastUpdated = DateTime.now().toIso8601String();
                await isar.foodItemSizeList.put(itemSize);
              }
            } else {
              if (itemSize != null) {
                itemSize.isActive = 'N';
                itemSize.isDirty = true;
                itemSize.lastUpdated = DateTime.now().toIso8601String();
                await isar.foodItemSizeList.put(itemSize);
              }
            }
          }
        }
      });

      await SyncService.syncMaster(widget.config);

      await _fetchFoodItems();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  Future<void> _showEditDialog({FoodItem? item}) async {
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
    bool isRecommend = (item?.isRecommend ?? 'N') == 'Y';
    bool isServeTable = (item?.isServeTable ?? 'Y') == 'Y';
    bool isTakeAway = (item?.isTakeAway ?? 'Y') == 'Y';
    bool isDelivery = (item?.isDelivery ?? 'N') == 'Y';

    Map<String, TextEditingController> sizePriceCtrls = {};
    Map<String, bool> sizeActiveMap = {};

    if (_foodSizes.isNotEmpty) {
      for (var foodSize in _foodSizes) {
        FoodItemSize? itemSize;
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

    String? localPicture = item?.localPicture;

    if (localPicture != null && localPicture.isNotEmpty && !localPicture.contains('/')) {
      final docDir = await getApplicationDocumentsDirectory();
      localPicture = '${docDir.path}/$localPicture';
    }

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(item == null ? (isThai ? 'เพิ่มรายการอาหาร' : 'Add Food Item') : (isThai ? 'แก้ไขรายการอาหาร' : 'Edit Food Item')),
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(isThai ? 'รูปภาพ' : 'Picture'),
                        ),
                        if (localPicture != null && localPicture!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Image.file(
                              File(localPicture!),
                              height: 100,
                            ),
                          ),
                        ElevatedButton(
                          onPressed: () async {
                            final ImagePicker picker = ImagePicker();
                            final XFile? image = await picker.pickImage(source: ImageSource.camera);
                            if (image != null) {
                              setStateDialog(() {
                                localPicture = image.path;
                              });
                            }
                          },
                          child: Text(isThai ? 'ถ่ายรูป' : 'Take Photo'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: Text(isThai ? 'แนะนำ' : 'Recommend'),
                      value: isRecommend,
                      onChanged: (val) {
                        setStateDialog(() { isRecommend = val; });
                      },
                    ),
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
                    String? savedPictureName = localPicture;
                    if (localPicture != null && localPicture!.isNotEmpty) {
                      final docDir = await getApplicationDocumentsDirectory();
                      final fileName = localPicture!.split('/').last;
                      final savedPath = '${docDir.path}/$fileName';
                      if (localPicture != savedPath) {
                        try {
                          await File(localPicture!).copy(savedPath);
                        } catch (e) {
                          debugPrint('Error copying image: $e');
                        }
                      }
                      savedPictureName = fileName;
                    }

                    if (context.mounted) {
                      Navigator.pop(context);
                      
                      Map<String, dynamic> sizeData = {};
                      for (var foodSize in _foodSizes) {
                        sizeData['active_${foodSize.id}'] = sizeActiveMap[foodSize.id];
                        sizeData['price_${foodSize.id}'] = sizePriceCtrls[foodSize.id]?.text;
                      }

                      _saveFoodItem(item, {
                        'thaiName': thaiNameCtrl.text.trim(),
                        'englishName': englishNameCtrl.text.trim(),
                        'kitchenName': kitchenNameCtrl.text.trim(),
                        'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                        'seq': int.tryParse(seqCtrl.text.trim()) ?? 1,
                        'localPicture': savedPictureName,
                        'isRecommend': isRecommend ? 'Y' : 'N',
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

  void _showStatusChangeConfirmDialog(FoodItem item, String newStatus) {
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
              _saveFoodItem(item, {
                'thaiName': item.thaiName,
                'englishName': item.englishName,
                'kitchenName': item.kitchenName,
                'price': item.price,
                'seq': item.seq,
                'localPicture': item.localPicture,
                'isRecommend': item.isRecommend,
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
                    tooltip: isThai ? 'เพิ่มรายการอาหาร' : 'Add Food Item',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchFoodItems();
                  },
                  tooltip: isThai ? 'ให้บริการ' : 'Served',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchFoodItems();
                  },
                  tooltip: isThai ? 'ไม่ให้บริการ' : 'UnServed',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                    isThai ? 'รายการ ของหมวดหมู่อาหาร ${_foodCategorieName}' : 'Food Items of category ${_foodCategorieName}',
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
            child: _isLoading && _foodItems.isEmpty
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
                          onRefresh: _fetchFoodItems,
                          child: _foodItems.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลรายการอาหาร' : 'No Food Items')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _foodItems.length,
                                  itemBuilder: (context, index) {
                                    final item = _foodItems[index];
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
                                        subtitle: Text(priceText),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canReadOption)
                                                IconButton(
                                                  icon: const Icon(CupertinoIcons.square_list, color: Colors.purple),
                                                  onPressed: () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) => FoodOptionScreen(config: widget.config, foodItemID: item.id!),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              IconButton(
                                                icon: const Icon(CupertinoIcons.list_number, color: Colors.orange),
                                                onPressed: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) => FoodChoiceScreen(config: widget.config, parentType: 'food_item', parentID: item.id!),
                                                    ),
                                                  );
                                                },
                                              ),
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
