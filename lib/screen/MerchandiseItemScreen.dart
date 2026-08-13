import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:path_provider/path_provider.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/screen/MerchandisePackScreen.dart';

class MerchandiseItemScreen extends StatefulWidget {
  final EnvConfig config;
  final Map<String, dynamic> category;

  const MerchandiseItemScreen({super.key, required this.config, required this.category});

  @override
  State<MerchandiseItemScreen> createState() => _MerchandiseItemScreenState();
}

class _MerchandiseItemScreenState extends State<MerchandiseItemScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<Map<String, dynamic>> _merchandiseItems = [];
  List<String> _unitNameList = [];
  String _parentName = '';
  String _error = '';
  
  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;
  bool canReadPack = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchMerchandiseItems();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_MERCHANDISE_ITEM');
      final mpPack = await GeneralServices.getRoleMasterPermission(roleID, 'FO_MERCHANDISE_PACK');
      
      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          canCreate = mp?.canCreate == 'Y';
          canUpdate = mp?.canUpdate == 'Y';
          canDelete = mp?.canDelete == 'Y';
          canReadPack = mpPack?.canRead == 'Y';
        });
      }
    }
  }

  Future<void> _fetchMerchandiseItems() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final items = await isar.merchandiseItemList
          .filter()
          .merchandise_category_IDEqualTo(widget.category['ID'])
          .isActiveEqualTo('Y')
          .findAll();

      final List<Map<String, dynamic>> itemsMap = items.map((e) => {
        'ID': e.id,
        'Barcode': e.barcode,
        'ProductName': e.productName,
        'Price': e.price,
        'UnitName': e.unitName,
        'Tax': e.tax,
        'localPicture': e.localPicture,
      }).toList();

      final Set<String> units = {};
      for (var item in itemsMap) {
        if (item['UnitName'] != null && item['UnitName'].toString().trim().isNotEmpty) {
          units.add(item['UnitName'].toString().trim());
        }
      }

      setState(() {
        _merchandiseItems = itemsMap;
        _parentName = widget.category['CategoryName'] ?? (isThai ? 'สินค้า' : 'Merchandise');
        _unitNameList = ['ขวด', 'ซอง', 'กล่อง', 'กระป๋อง', 'ชิ้น'];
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

  Future<void> _saveMerchandiseItem(Map<String, dynamic> payload) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        MerchandiseItem? item;
        final id = payload['ID'];
        if (id != null && id.toString().isNotEmpty) {
          item = await isar.merchandiseItemList.filter().idEqualTo(id).findFirst();
        }
        
        item ??= MerchandiseItem()
          ..id = const Uuid().v4()
          ..isActive = 'Y';
        
        item.barcode = payload['Barcode'];
        item.merchandise_category_ID = payload['merchandise_category_ID'];
        item.productName = payload['ProductName'];
        item.price = double.tryParse(payload['Price'].toString()) ?? 0;
        item.unitName = payload['UnitName'];
        item.tax = payload['Tax'];
        item.localPicture = payload['localPicture'];
        item.isDirty = true;
        item.lastUpdated = DateTime.now().toIso8601String();
        
        debugPrint('_saveMerchandiseItem before save item.id = ${item.id}, item.localPicture = ${item.localPicture}');
        
        await isar.merchandiseItemList.put(item);
        
        final savedId = item.id;
        item = await isar.merchandiseItemList.filter().idEqualTo(savedId).findFirst();

        if (payload['minimiumStockType'] != null || payload['orderStockType'] != null) {
          MerchandisePurchase? mp;
          if (savedId != null && savedId.toString().isNotEmpty) {
             mp = await isar.merchandisePurchaseList.filter().merchandise_item_IDEqualTo(savedId).findFirst();
          }
          if (mp == null) {
             mp = MerchandisePurchase()
               ..id = const Uuid().v4()
               ..merchandise_item_ID = savedId
               ..storeType = 'shop_branch'
               ..storeID = int.tryParse(widget.config.shop_branch_ID ?? '');
          }
          mp.supplier_ID = payload['supplier_ID'];
          mp.minimiumQuantity = double.tryParse(payload['minimiumQuantity']?.toString() ?? '0') ?? 0;
          mp.minimiumStockType = payload['minimiumStockType'];
          mp.minimiumStockID = payload['minimiumStockID'];
          mp.orderQuantity = double.tryParse(payload['orderQuantity']?.toString() ?? '0') ?? 0;
          mp.orderStockType = payload['orderStockType'];
          mp.orderStockID = payload['orderStockID'];
          mp.isDirty = true;
          mp.lastUpdated = DateTime.now().toIso8601String();
          await isar.merchandisePurchaseList.put(mp);
        }

        debugPrint('_saveMerchandiseItem after save item.id = ${item?.id}, item.localPicture = ${item?.localPicture}');
      });

      await SyncService.syncMaster(widget.config);

      await _fetchMerchandiseItems();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  Future<void> _deleteMerchandiseItem(var id) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        final item = await isar.merchandiseItemList.filter().idEqualTo(id).findFirst();
        if (item != null) {
          item.isActive = 'N';
          item.isDirty = true;
          item.lastUpdated = DateTime.now().toIso8601String();
          await isar.merchandiseItemList.put(item);
        }
      });

      await SyncService.syncMaster(widget.config);

      await _fetchMerchandiseItems();
    } catch (e) {
      setState(() { _error = 'Error deleting data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _confirmDelete(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isThai ? 'ยืนยันการลบ' : 'Confirm Delete'),
          content: Text(isThai 
            ? 'คุณต้องการลบสินค้า "${item['ProductName'] ?? item['ID']}" ใช่หรือไม่?' 
            : 'Are you sure you want to delete "${item['ProductName'] ?? item['ID']}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(isThai ? 'ยกเลิก' : 'Cancel', style: const TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteMerchandiseItem(item['ID']);
              },
              child: Text(isThai ? 'ลบ' : 'Delete', style: const TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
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
                        Navigator.pop(context); // Close scanner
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

  Future<void> _showEditDialog({Map<String, dynamic>? item}) async {
    final bool isAdd = item == null;
    
    final TextEditingController barcodeController = TextEditingController(text: item?['Barcode']?.toString() ?? '');
    final TextEditingController nameController = TextEditingController(text: item?['ProductName']?.toString() ?? '');
    final TextEditingController priceController = TextEditingController(text: item?['Price']?.toString() ?? '');
    final TextEditingController unitController = TextEditingController(text: item?['UnitName']?.toString() ?? '');
    String? localPicture = item?['localPicture']?.toString();

    if (localPicture != null && localPicture.isNotEmpty && !localPicture.contains('/')) {
      final docDir = await getApplicationDocumentsDirectory();
      localPicture = '${docDir.path}/$localPicture';
    }

    debugPrint('_showEditDialog localPicture : $localPicture');
    
    final TextEditingController minQuantityController = TextEditingController();
    final TextEditingController orderQuantityController = TextEditingController();

    MerchandisePurchase? mp;
    List<Map<String, dynamic>> minUnitPackList = [];
    List<Map<String, dynamic>> orderUnitPackList = [];
    Map<String, dynamic>? selectedMinUnitPack;
    Map<String, dynamic>? selectedOrderUnitPack;
    List<Supplier> supplierList = [];
    Supplier? selectedSupplier;

    if (!isAdd) {
      final isar = Isar.getInstance()!;
      supplierList = await isar.supplierList.where().findAll();
      mp = await isar.merchandisePurchaseList
          .filter()
          .merchandise_item_IDEqualTo(item?['ID'])
          .findFirst();

      if (mp == null) {
         mp = MerchandisePurchase()
          ..id = const Uuid().v4()
          ..merchandise_item_ID = item?['ID']
          ..storeType = 'shop_branch'
          ..storeID = int.tryParse(widget.config.shop_branch_ID ?? '');
      }

      double minQ = mp.minimiumQuantity ?? 0;
      minQuantityController.text = minQ == minQ.toInt() ? minQ.toInt().toString() : minQ.toString();

      double orderQ = mp.orderQuantity ?? 0;
      orderQuantityController.text = orderQ == orderQ.toInt() ? orderQ.toInt().toString() : orderQ.toString();

      bool selected = (mp.minimiumStockType == 'merchandise_item');
      minUnitPackList = [
        {'name': item?['UnitName'] ?? '', 'stockType': 'merchandise_item', 'stockID': item?['ID'], 'selected': selected}
      ];

      selected = (mp.orderStockType == 'merchandise_item');
      orderUnitPackList = [
        {'name': item?['UnitName'] ?? '', 'stockType': 'merchandise_item', 'stockID': item?['ID'], 'selected': selected}
      ];

      final packList = await isar.merchandisePackList
          .filter()
          .merchandise_item_IDEqualTo(item?['ID'])
          .findAll();
      
      packList.sort((a, b) => (a.level ?? 0).compareTo(b.level ?? 0));

      for (var p in packList) {
        bool selectedMin = (mp.minimiumStockType == 'merchandise_pack' && mp.minimiumStockID == p.id);
        minUnitPackList.add({'name': p.packName, 'stockType': 'merchandise_pack', 'stockID': p.id, 'selected': selectedMin});

        bool selectedOrder = (mp.orderStockType == 'merchandise_pack' && mp.orderStockID == p.id);
        orderUnitPackList.add({'name': p.packName, 'stockType': 'merchandise_pack', 'stockID': p.id, 'selected': selectedOrder});
      }
      
      selectedMinUnitPack = minUnitPackList.firstWhere((e) => e['selected'] == true, orElse: () => minUnitPackList.first);
      selectedOrderUnitPack = orderUnitPackList.firstWhere((e) => e['selected'] == true, orElse: () => orderUnitPackList.first);

      if (mp.supplier_ID != null) {
        try {
          selectedSupplier = supplierList.firstWhere((s) => s.id == mp!.supplier_ID);
        } catch (e) {
          if (supplierList.isNotEmpty) selectedSupplier = supplierList.first;
        }
      } else if (supplierList.isNotEmpty) {
        selectedSupplier = supplierList.first;
      }
    }

    bool isTax = item?['Tax'] != 'N'; // default checked = V

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {

            return AlertDialog(
              title: Text(isAdd 
                ? (isThai ? 'เพิ่มสินค้า' : 'Add Item') 
                : (isThai ? 'แก้ไขสินค้า' : 'Edit Item')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: barcodeController,
                            decoration: const InputDecoration(
                              labelText: 'Barcode',
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.qr_code_scanner),
                          color: Colors.blue,
                          onPressed: () {
                            _openScanner(onScan: (code) {
                              setStateDialog(() {
                                barcodeController.text = code;
                              });
                            });
                          },
                        ),
                      ],
                    ),
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: isThai ? 'ชื่อสินค้า' : 'Item Name',
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isThai ? 'ราคา' : 'Price',
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: unitController,
                                  decoration: InputDecoration(
                                    labelText: isThai ? 'หน่วยนับ' : 'Unit',
                                  ),
                                ),
                              ),
                              if (_unitNameList.isNotEmpty)
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.arrow_drop_down),
                                  onSelected: (String value) {
                                    setStateDialog(() {
                                      unitController.text = value;
                                    });
                                  },
                                  itemBuilder: (BuildContext context) {
                                    return _unitNameList.map((String unit) {
                                      return PopupMenuItem<String>(
                                        value: unit,
                                        child: Text(unit),
                                      );
                                    }).toList();
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                    CheckboxListTile(
                      title: Text(isThai ? 'ภาษี' : 'Tax'),
                      value: isTax,
                      onChanged: (bool? value) {
                        setStateDialog(() {
                          isTax = value ?? true;
                        });
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                    if (!isAdd) ...[
                      const SizedBox(height: 8),
                      // Supplier Row
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isThai ? 'ผู้จำหน่าย' : 'Supplier'),
                          DropdownButton<Supplier>(
                            isExpanded: true,
                            value: selectedSupplier,
                            items: supplierList.map((Supplier s) {
                              return DropdownMenuItem<Supplier>(
                                value: s,
                                child: Text(isThai ? (s.thaiName ?? '') : (s.englishName ?? '')),
                              );
                            }).toList(),
                            onChanged: (newValue) {
                              setStateDialog(() {
                                selectedSupplier = newValue;
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Purchase Point Row
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isThai ? 'จุดสั่งซื้อ' : 'purchase point'),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: minQuantityController,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButton<Map<String, dynamic>>(
                                  isExpanded: true,
                                  value: selectedMinUnitPack,
                                  items: minUnitPackList.map((Map<String, dynamic> value) {
                                    return DropdownMenuItem<Map<String, dynamic>>(
                                      value: value,
                                      child: Text(value['name']?.toString() ?? ''),
                                    );
                                  }).toList(),
                                  onChanged: (newValue) {
                                    setStateDialog(() {
                                      selectedMinUnitPack = newValue;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Purchase Quantity Row
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isThai ? 'จำนวนสั่งซื้อ' : 'purchase quantity'),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: orderQuantityController,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButton<Map<String, dynamic>>(
                                  isExpanded: true,
                                  value: selectedOrderUnitPack,
                                  items: orderUnitPackList.map((Map<String, dynamic> value) {
                                    return DropdownMenuItem<Map<String, dynamic>>(
                                      value: value,
                                      child: Text(value['name']?.toString() ?? ''),
                                    );
                                  }).toList(),
                                  onChanged: (newValue) {
                                    setStateDialog(() {
                                      selectedOrderUnitPack = newValue;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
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

                    final taxValue = isTax ? 'V' : 'N';
                    final payload = {
                      'ID': item?['ID'],
                      'Barcode': barcodeController.text,
                      'merchandise_category_ID': widget.category['ID'],
                      'ProductName': nameController.text,
                      'Price': num.tryParse(priceController.text) ?? 0,
                      'UnitName': unitController.text,
                      'Tax': taxValue,
                      'localPicture': savedPictureName,
                      if (!isAdd) 'supplier_ID': selectedSupplier?.id,
                      if (!isAdd) 'minimiumQuantity': minQuantityController.text,
                      if (!isAdd) 'minimiumStockType': selectedMinUnitPack?['stockType'],
                      if (!isAdd) 'minimiumStockID': selectedMinUnitPack?['stockID'],
                      if (!isAdd) 'orderQuantity': orderQuantityController.text,
                      if (!isAdd) 'orderStockType': selectedOrderUnitPack?['stockType'],
                      if (!isAdd) 'orderStockID': selectedOrderUnitPack?['stockID'],
                    };
                    _saveMerchandiseItem(payload);
                    if (context.mounted) {
                      Navigator.pop(context);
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

  Widget _buildTopHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(CupertinoIcons.arrow_left, color: Colors.black),
              onPressed: () => Navigator.pop(context),
            ),
            Expanded(
              child: Text(
                _parentName.isNotEmpty ? _parentName : (isThai ? 'สินค้า' : 'Merchandise Items'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            GeneralServices.getAdminPopupMenuButton(context, widget.config, _adminMenuList, isThai),
            if (canCreate)
              IconButton(
                icon: const Icon(CupertinoIcons.add, color: Colors.black),
                onPressed: () => _showEditDialog(),
                tooltip: isThai ? 'เพิ่มสินค้า' : 'Add Item',
              ),
            IconButton(
              icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
              onPressed: _fetchMerchandiseItems,
              tooltip: isThai ? 'รีเฟรช' : 'Refresh',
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
            child: _isLoading && _merchandiseItems.isEmpty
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
                          onRefresh: _fetchMerchandiseItems,
                          child: _merchandiseItems.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลสินค้า' : 'No Merchandise Items')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _merchandiseItems.length,
                                  itemBuilder: (context, index) {
                                    final item = _merchandiseItems[index];
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: Column(
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.all(12.0),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(item['ProductName'] ?? '-', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                                      const SizedBox(height: 4),
                                                      Text('Barcode: ${item['Barcode']}'),
                                                    ],
                                                  ),
                                                ),
                                                Column(
                                                  crossAxisAlignment: CrossAxisAlignment.end,
                                                  children: [
                                                    Text('${item['Price']} : ${item['UnitName']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            children: [
                                              TextButton.icon(
                                                icon: Icon(Icons.layers, color: canReadPack ? Colors.black : Colors.grey, size: 20),
                                                label: const Text('แพ็ค', style: TextStyle(color: Colors.black)),
                                                onPressed: (canReadPack) ? () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(builder: (context) => MerchandisePackScreen(config: widget.config, item: item)),
                                                  );
                                                } : null,
                                              ),

                                              IconButton(
                                                icon: Icon(Icons.edit, color: canUpdate ? Colors.blue : Colors.grey, size: 20),
                                                onPressed: (canUpdate) ? () => _showEditDialog(item: item) : null,
                                              ),
                                              IconButton(
                                                icon: Icon(Icons.delete, color: canDelete ? Colors.red : Colors.grey, size: 20),
                                                onPressed: (canDelete) ? () => _confirmDelete(item) : null,
                                              ),
                                            ],
                                          ),
                                        ],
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
