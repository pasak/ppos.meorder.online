import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';

class MerchandisePackScreen extends StatefulWidget {
  final EnvConfig config;
  final Map<String, dynamic> item;

  const MerchandisePackScreen({super.key, required this.config, required this.item});

  @override
  State<MerchandisePackScreen> createState() => _MerchandisePackScreenState();
}

class _MerchandisePackScreenState extends State<MerchandisePackScreen> {
  bool get isThai => widget.config.language == 'th';
  bool _isLoading = false;
  List<Map<String, dynamic>> _merchandisePacks = [];
  List<String> _packNameList = ['แพ็ค', 'แพ็คใหญ่', 'ลัง', 'ถาด', 'ห่อ'];
  String _parentName = '';
  String _error = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchMerchandisePacks();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_MERCHANDISE_PACK');
      if (mounted) {
        setState(() {
          canCreate = mp?.canCreate == 'Y';
          canUpdate = mp?.canUpdate == 'Y';
          canDelete = mp?.canDelete == 'Y';
        });
      }
    }
  }

  Future<void> _fetchMerchandisePacks() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final packs = await isar.merchandisePackList
          .filter()
          .merchandise_item_IDEqualTo(widget.item['ID'])
          .isActiveEqualTo('Y')
          .findAll();

      final List<Map<String, dynamic>> packsMap = packs.map((e) => {
        'ID': e.id,
        'Barcode': e.barcode,
        'merchandise_item_ID': e.merchandise_item_ID,
        'Level': e.level,
        'Quantity': e.quantity,
        'PackName': e.packName,
        'Price': e.price,
        'localPicture': e.localPicture,
      }).toList();
      
      packsMap.sort((a, b) => (a['Level'] ?? 1).compareTo(b['Level'] ?? 1));

      setState(() {
        _merchandisePacks = packsMap;
        _parentName = widget.item['ProductName'] ?? widget.item['ID'] ?? (isThai ? 'แพ็คสินค้า' : 'Merchandise Pack');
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

  Future<void> _saveMerchandisePack(Map<String, dynamic> payload) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        MerchandisePack? pack;
        final id = payload['ID'];
        if (id != null && id.toString().isNotEmpty) {
          pack = await isar.merchandisePackList.filter().idEqualTo(id).findFirst();
        }
        
        pack ??= MerchandisePack()
          ..id = const Uuid().v4()
          ..isActive = 'Y';
        
        pack.barcode = payload['Barcode'];
        pack.merchandise_item_ID = payload['merchandise_item_ID'];
        pack.level = payload['Level'];
        pack.quantity = payload['Quantity'] is int ? payload['Quantity'] : int.tryParse(payload['Quantity'].toString()) ?? 1;
        pack.packName = payload['PackName'];
        pack.price = double.tryParse(payload['Price'].toString()) ?? 0;
        pack.localPicture = payload['localPicture'];
        pack.isDirty = true;
        pack.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.merchandisePackList.put(pack);
      });
      
      await SyncService.syncMaster(widget.config);

      await _fetchMerchandisePacks();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  Future<void> _deleteMerchandisePack(var id) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        final pack = await isar.merchandisePackList.filter().idEqualTo(id).findFirst();
        if (pack != null) {
          pack.isActive = 'N';
          pack.isDirty = true;
          pack.lastUpdated = DateTime.now().toIso8601String();
          await isar.merchandisePackList.put(pack);
        }
      });
      
      await SyncService.syncMaster(widget.config);

      await _fetchMerchandisePacks();
    } catch (e) {
      setState(() { _error = 'Error deleting data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _confirmDelete(Map<String, dynamic> pack) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isThai ? 'ยืนยันการลบ' : 'Confirm Delete'),
          content: Text(isThai 
            ? 'คุณต้องการลบแพ็ค "${pack['PackName'] ?? pack['ID']}" ใช่หรือไม่?' 
            : 'Are you sure you want to delete pack "${pack['PackName'] ?? pack['ID']}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(isThai ? 'ยกเลิก' : 'Cancel', style: const TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteMerchandisePack(pack['ID']);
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

  int _calculateEAN13CheckDigit(String code) {
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      sum += int.parse(code[i]) * (i % 2 == 0 ? 1 : 3);
    }
    return (10 - (sum % 10)) % 10;
  }

  String _generatePackBarcode(String? bottleBarcode, int packSize) {
    if (bottleBarcode == null || bottleBarcode.length < 12) return "";
    const String prefix = "2";
    final String size = packSize.toString().padLeft(2, '0');
    final String midSection = bottleBarcode.substring(3, 12);
    final String base = prefix + size + midSection;
    return base + _calculateEAN13CheckDigit(base).toString();
  }

  Future<void> _showEditDialog({Map<String, dynamic>? pack}) async {
    final bool isAdd = pack == null;
    
    String? localPicture = pack?['localPicture']?.toString();

    if (localPicture != null && localPicture.isNotEmpty && !localPicture.contains('/')) {
      final docDir = await getApplicationDocumentsDirectory();
      localPicture = '${docDir.path}/$localPicture';
    }
    
    String unitName = widget.item['UnitName']?.toString() ?? '';

    int currentLevel = 1;
    if (pack != null) {
      currentLevel = pack['Level'] is int ? pack['Level'] : int.tryParse(pack['Level']?.toString() ?? '1') ?? 1;
    } else {
      currentLevel = _merchandisePacks.length + 1;
    }
    
    if (currentLevel > 1) {
      try {
        final prevPack = _merchandisePacks.firstWhere((p) {
          final pLevel = p['Level'] is int ? p['Level'] : int.tryParse(p['Level']?.toString() ?? '1') ?? 1;
          return pLevel == currentLevel - 1;
        });
        unitName = prevPack['PackName']?.toString() ?? '';
      } catch (e) {
        if (_merchandisePacks.isNotEmpty) {
          unitName = _merchandisePacks.last['PackName']?.toString() ?? '';
        }
      }
    }

    final TextEditingController barcodeController = TextEditingController(text: pack?['Barcode']?.toString() ?? '');
    final TextEditingController levelController = TextEditingController(text: pack?['Level']?.toString() ?? (_merchandisePacks.length + 1).toString());
    final TextEditingController quantityController = TextEditingController(text: pack?['Quantity']?.toString() ?? '1');
    final TextEditingController nameController = TextEditingController(text: pack?['PackName']?.toString() ?? '');
    final TextEditingController priceController = TextEditingController(text: pack?['Price']?.toString() ?? '0');
    
    int lastQty = int.tryParse(quantityController.text) ?? 0;

    void handleChangeQuantity(String newQtyStr) {
      final int newQty = int.tryParse(newQtyStr) ?? 0;
      final int oldQty = lastQty;
      lastQty = newQty; 
      
      final String? bottleBarcode = widget.item['Barcode']?.toString();
      
      if (newQty > 0 && bottleBarcode != null) {
        final String currentCalculatedBarcode = oldQty > 0 ? _generatePackBarcode(bottleBarcode, oldQty) : "";
        final String currentBarcodeText = barcodeController.text;
        
        if (currentBarcodeText.isEmpty || currentBarcodeText == currentCalculatedBarcode) {
          final String calculatedBarcode = _generatePackBarcode(bottleBarcode, newQty);
          barcodeController.text = calculatedBarcode;
        }
      }
    }
    
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(isAdd ? (isThai ? 'เพิ่มแพ็ค' : 'Add Pack') : (isThai ? 'แก้ไขแพ็ค' : 'Edit Pack')),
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
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: levelController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isThai ? 'Level (ระดับแพ็ค)' : 'Level',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: priceController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isThai ? 'Price (ราคาขาย)' : 'Price',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: quantityController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isThai ? 'จำนวน' : 'Quantity',
                            ),
                            onChanged: handleChangeQuantity,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: Text(
                              '$unitName = 1',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: nameController,
                                  decoration: InputDecoration(
                                    labelText: isThai ? 'หน่วยนับ' : 'Unit',
                                  ),
                                ),
                              ),
                              if (_packNameList.isNotEmpty)
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.arrow_drop_down),
                                  onSelected: (String value) {
                                    setStateDialog(() {
                                      nameController.text = value;
                                    });
                                  },
                                  itemBuilder: (BuildContext context) {
                                    return _packNameList.map((String unit) {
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

                    final payload = {
                      'Barcode': barcodeController.text,
                      'merchandise_item_ID': widget.item['ID'],
                      'Level': int.tryParse(levelController.text) ?? 1,
                      'Quantity': num.tryParse(quantityController.text) ?? 1,
                      'PackName': nameController.text,
                      'Price': num.tryParse(priceController.text) ?? 0,
                      'localPicture': savedPictureName,
                    };
                    if (!isAdd) {
                      payload['ID'] = pack['ID'];
                    }
                    _saveMerchandisePack(payload);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_parentName.isNotEmpty 
          ? (isThai ? 'แพ็ค: $_parentName' : 'Pack: $_parentName') 
          : (isThai ? 'แพ็คสินค้า' : 'Merchandise Pack')),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.refresh),
            onPressed: _fetchMerchandisePacks,
          ),
          IconButton(
            icon: Icon(CupertinoIcons.add, color: canCreate ? Colors.blue : Colors.grey, size: 20),
            onPressed: canCreate ? () => _showEditDialog() : null,
            tooltip: isThai ? 'เพิ่มแพ็ค' : 'Add Pack',
          ),

        ],
      ),
      body: _isLoading && _merchandisePacks.isEmpty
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
                    onRefresh: _fetchMerchandisePacks,
                    child: _merchandisePacks.isEmpty
                        ? ListView(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(32.0),
                                child: Center(child: Text(isThai ? 'ไม่มีข้อมูลแพ็ค' : 'No Pack Data')),
                              )
                            ],
                          )
                        : ListView.builder(
                            itemCount: _merchandisePacks.length,
                            itemBuilder: (context, index) {
                              final pack = Map<String, dynamic>.from(_merchandisePacks[index]);
                              
                              String unitName = widget.item['UnitName']?.toString() ?? '';
                              final currentLevel = pack['Level'] is int ? pack['Level'] : int.tryParse(pack['Level']?.toString() ?? '1') ?? 1;
                              if (currentLevel > 1) {
                                try {
                                  final prevPack = _merchandisePacks.firstWhere((p) {
                                    final pLevel = p['Level'] is int ? p['Level'] : int.tryParse(p['Level']?.toString() ?? '1') ?? 1;
                                    return pLevel == currentLevel - 1;
                                  });
                                  unitName = prevPack['PackName']?.toString() ?? '';
                                } catch (e) {
                                  if (index > 0) {
                                    unitName = _merchandisePacks[index - 1]['PackName']?.toString() ?? '';
                                  }
                                }
                              }
                              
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
                                                Text('${pack['PackName'] ?? '-'} ${pack['Quantity']} $unitName', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                                const SizedBox(height: 4),
                                                Text('Barcode: ${pack['Barcode']}'),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text('${pack['Price']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),

                                              if (pack['StockCount'] != null && pack['StockCount'] > 0) ...[
                                                const SizedBox(height: 4),
                                                Text(isThai ? 'สต๊อก : ${pack['StockCount']}' : 'Stock: ${pack['StockCount']}', style: const TextStyle(color: Colors.black)),
                                              ]
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Picture Row
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        IconButton(
                                          icon: Icon(Icons.edit, color: canUpdate ? Colors.blue : Colors.grey, size: 20),
                                          onPressed: canUpdate ? () => _showEditDialog(pack: pack) : null,
                                        ),
                                        IconButton(
                                          icon: Icon(Icons.delete, color: canDelete ? Colors.red : Colors.grey, size: 20),
                                          onPressed: canDelete ? () => _confirmDelete(pack) : null,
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
    );
  }
}
