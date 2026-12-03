import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';

class DocumentTemplateScreen extends StatefulWidget {
  final EnvConfig config;
  const DocumentTemplateScreen({super.key, required this.config});

  @override
  State<DocumentTemplateScreen> createState() => _DocumentTemplateScreenState();
}

class _DocumentTemplateScreenState extends State<DocumentTemplateScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<DocumentTemplate> _documentTemplates = [];
  String _error = '';

  bool canCreate = true;
  bool canUpdate = true;
  bool canDelete = true;

  bool activeSelected = true;

  String _printerModel = 'Sunmi V series';
  final List<String> printerModelList = ['Sunmi V series', 'Xprinter N160ii'];

  Map<String, String> get fieldList => {
        'KitchenItem': isThai ? 'รายการในใบสั่งทำอาหาร' : 'Kitchen Order Item',
        'FoodOrder.Number': isThai ? 'หมายเลขใบสั่งอาหาร' : 'Food Order Number',
        'config.ShopName': isThai ? 'ชื่อร้าน' : 'Shop Name',
        'config.BranchName': isThai ? 'ชื่อสาขา' : 'Branch Name',
        'config.Address': isThai ? 'ที่อยู่' : 'Address',
        'config.Telephone': isThai ? 'โทรศัพท์' : 'Telephone',
        'config.TaxID': isThai ? 'เลขประจำตัวผุ้เสียภาษี' : 'Tax ID',
        'config.PosID': isThai ? 'หมายเลขเครื่อง POS' : 'POS ID',
        'Receipt.code': isThai ? 'หมายเลขใบเสร็จรับเงิน' : 'Receipt code',
        'Receipt.DMT': isThai ? 'วันที่ แบบ วัน/เดือน/พ.ศ.' : 'Date in format day/month/B.E. year',
        'Receipt.DME': isThai ? 'วันที่ แบบ วัน/เดือน/ค.ศ.' : 'Date in format day/month/A.D. year',
        'Receipt.TMD': isThai ? 'วันที่ แบบ พ.ศ.-เดือน-วัน' : 'Date in format B.E. year-month-day',
        'Receipt.EMD': isThai ? 'วันที่ แบบ ค.ศ.-เดือน-วัน' : 'Date in format A.D. year-month-day',
        'Receipt.HMS': isThai ? 'เวลา แบบ ชั่วโมง:นาที:วินาที' : 'Time in format hour:minute:second',
        'Receipt.HM': isThai ? 'เวลา แบบ ชั่วโมง:นาที' : 'Time in format hour:minute',
        'ReceiptItem': isThai ? 'รายการในใบเสร็จรับเงิน' : 'Receipt Item',
      };

  Map<String, String> get alignmentList => {
        'Left': isThai ? 'ซ้าย' : 'Left',
        'Center': isThai ? 'กลาง' : 'Center',
        'Right': isThai ? 'ขวา' : 'Right',
        'Full': isThai ? 'เต็ม' : 'Full',
      };

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchDocumentTemplate();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_DOCUMENT_TEMPLATE');
      
      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          if (mp != null) {
            canCreate = (mp.canCreate ?? 'N') == 'Y';
            canUpdate = (mp.canUpdate ?? 'N') == 'Y';
            canDelete = (mp.canDelete ?? 'N') == 'Y';
          }
        });
      }
    }
  }

  Future<void> _fetchDocumentTemplate() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      
      final documentType = await isar.documentTypeList
          .filter()
          .printerModelEqualTo(_printerModel)
          .findFirst();

      if (documentType != null) {
        final rawData = await isar.documentTemplateList
            .filter()
            .document_type_IDEqualTo(documentType.id)
            .isActiveEqualTo(isActiveStr)
            .findAll();
        
        setState(() {
          _documentTemplates = rawData;
          _documentTemplates.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
        });
      } else {
        setState(() {
          _documentTemplates = [];
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error loading data: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _replaceKeyWithValue(String text) {
    String result = text;
    fieldList.forEach((key, value) {
      result = result.replaceAll('[$key]', '[$value]');
    });
    return result;
  }

  String _replaceValueWithKey(String text) {
    String result = text;
    fieldList.forEach((key, value) {
      result = result.replaceAll('[$value]', '[$key]');
    });
    return result;
  }

  Future<void> _saveDocumentTemplate(
      DocumentTemplate? dt,
      int seq,
      String alignment,
      String leftPrintText,
      String rightPrintText,
      int fontSize,
      bool isActive) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      
      String printText = '';
      String processedLeft = _replaceValueWithKey(leftPrintText);
      String processedRight = _replaceValueWithKey(rightPrintText);

      if (alignment == 'Full') {
        printText = '$processedLeft,$processedRight';
      } else {
        printText = processedLeft;
      }

      await isar.writeTxn(() async {
        DocumentType? docType = await isar.documentTypeList
            .filter()
            .printerModelEqualTo(_printerModel)
            .findFirst();

        if (docType == null) {
          docType = DocumentType()
            ..id = const Uuid().v4()
            ..printerModel = _printerModel
            ..lastUpdated = DateTime.now().toIso8601String()
            ..isDirty = true;
          await isar.documentTypeList.put(docType);
        }

        DocumentTemplate? target;
        if (dt != null) {
          target = await isar.documentTemplateList.filter().idEqualTo(dt.id).findFirst();
        }
        
        target ??= DocumentTemplate()
          ..document_type_ID = docType.id;
        
        target.seq = seq;
        target.alignment = alignment;
        target.printText = printText;
        target.fontSize = fontSize;
        target.isActive = isActive ? 'Y' : 'N';
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.documentTemplateList.put(target);
      });

      await SyncService.syncMaster(widget.config);
      await _fetchDocumentTemplate();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _addDocumentTemplate() {
    int nextSeq = 1;
    if (_documentTemplates.isNotEmpty) {
      nextSeq = (_documentTemplates.map((e) => e.seq ?? 0).reduce((a, b) => a > b ? a : b)) + 1;
    }
    
    final dt = DocumentTemplate()..seq = nextSeq;
    _showEditDialog(dt);
  }

  void _addVariable(TextEditingController controller) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isThai ? 'เลือกตัวแปร' : 'Select Variable'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: fieldList.length,
              itemBuilder: (context, index) {
                final key = fieldList.keys.elementAt(index);
                final value = fieldList.values.elementAt(index);
                return ListTile(
                  title: Text(value),
                  subtitle: Text(key),
                  onTap: () {
                    final currentText = controller.text;
                    final selection = controller.selection;
                    
                    String newText = '';
                    if (selection.isValid) {
                      newText = currentText.replaceRange(selection.start, selection.end, '[$value]');
                    } else {
                      newText = currentText + '[$value]';
                    }
                    
                    controller.text = newText;
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(isThai ? 'ปิด' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  void _showEditDialog(DocumentTemplate? dt) {
    String initialPrintText = _replaceKeyWithValue(dt?.printText ?? '');
    String initialLeft = initialPrintText;
    String initialRight = '';

    if (dt?.alignment == 'Full') {
      final pta = initialPrintText.split(',');
      initialLeft = pta.isNotEmpty ? pta[0] : '';
      initialRight = pta.length > 1 ? pta.sublist(1).join(',') : '';
    }

    final seqCtrl = TextEditingController(text: dt?.seq?.toString() ?? '1');
    final leftPrintTextCtrl = TextEditingController(text: initialLeft);
    final rightPrintTextCtrl = TextEditingController(text: initialRight);
    final fontSizeCtrl = TextEditingController(text: dt?.fontSize?.toString() ?? '24');
    
    String selectedAlignment = dt?.alignment ?? 'Left';
    bool isActive = (dt?.isActive ?? 'Y') == 'Y';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(dt?.id == null 
                ? (isThai ? 'เพิ่มรูปแบบ' : 'Add Template') 
                : (isThai ? 'แก้ไขรูปแบบ' : 'Edit Template')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: seqCtrl, 
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isThai ? 'ลำดับที่' : 'Seq', 
                        border: const OutlineInputBorder()
                      )
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: alignmentList.keys.contains(selectedAlignment) ? selectedAlignment : 'Left',
                      decoration: InputDecoration(
                        labelText: isThai ? 'การจัดวาง' : 'Alignment',
                        border: const OutlineInputBorder()
                      ),
                      items: alignmentList.entries.map((e) {
                        return DropdownMenuItem<String>(
                          value: e.key,
                          child: Text(e.value),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() { selectedAlignment = val; });
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: leftPrintTextCtrl, 
                            decoration: InputDecoration(
                              labelText: selectedAlignment == 'Full' 
                                  ? (isThai ? 'ข้อความที่พิมพ์ - ซ้าย' : 'Print Text - Left')
                                  : (isThai ? 'ข้อความที่พิมพ์' : 'Print Text'), 
                              border: const OutlineInputBorder()
                            )
                          ),
                        ),
                        IconButton(
                          icon: const Icon(CupertinoIcons.money_dollar_circle),
                          onPressed: () => _addVariable(leftPrintTextCtrl),
                        )
                      ],
                    ),
                    if (selectedAlignment == 'Full') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: rightPrintTextCtrl, 
                              decoration: InputDecoration(
                                labelText: isThai ? 'ข้อความที่พิมพ์ - ขวา' : 'Print Text - Right', 
                                border: const OutlineInputBorder()
                              )
                            ),
                          ),
                          IconButton(
                            icon: const Icon(CupertinoIcons.money_dollar_circle),
                            onPressed: () => _addVariable(rightPrintTextCtrl),
                          )
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: fontSizeCtrl, 
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isThai ? 'ขนาดฟอนต์' : 'Font Size', 
                        border: const OutlineInputBorder()
                      )
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: Text(isThai ? 'ใช้งาน' : 'Is Active'),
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
                    _saveDocumentTemplate(
                      dt,
                      int.tryParse(seqCtrl.text.trim()) ?? 1,
                      selectedAlignment,
                      leftPrintTextCtrl.text,
                      rightPrintTextCtrl.text,
                      int.tryParse(fontSizeCtrl.text.trim()) ?? 24,
                      isActive,
                    );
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

  void _showStatusChangeConfirmDialog(DocumentTemplate dt, String newStatus) {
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
            onPressed: () async {
              Navigator.pop(context);
              
              setState(() {
                _isLoading = true;
                _error = '';
              });

              try {
                final isar = Isar.getInstance()!;
                await isar.writeTxn(() async {
                  final target = await isar.documentTemplateList.filter().idEqualTo(dt.id).findFirst();
                  if (target != null) {
                    target.isActive = newStatus;
                    target.isDirty = true;
                    target.lastUpdated = DateTime.now().toIso8601String();
                    await isar.documentTemplateList.put(target);
                  }
                });

                await SyncService.syncMaster(widget.config);
                await _fetchDocumentTemplate();
              } catch (e) {
                setState(() { _error = 'Error saving data: $e'; });
              } finally {
                if (mounted) setState(() { _isLoading = false; });
              }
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
                    onPressed: (canCreate) ? _addDocumentTemplate : null,
                    tooltip: isThai ? 'เพิ่มรูปแบบ' : 'Add Template',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchDocumentTemplate();
                  },
                  tooltip: isThai ? 'ใช้งาน' : 'Active',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchDocumentTemplate();
                  },
                  tooltip: isThai ? 'ไม่ใช้งาน' : 'Inactive',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  isThai ? 'รุปแบบการพิมพ์สลิป ' : 'Slip Document Template ',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 16),
                DropdownButton<String>(
                  value: _printerModel,
                  items: printerModelList.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _printerModel = newValue;
                      });
                      _fetchDocumentTemplate();
                    }
                  },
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
            child: _isLoading && _documentTemplates.isEmpty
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
                          onRefresh: _fetchDocumentTemplate,
                          child: _documentTemplates.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูล' : 'No Data')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _documentTemplates.length,
                                  itemBuilder: (context, index) {
                                    final dt = _documentTemplates[index];
                                    final titleText = _replaceKeyWithValue(dt.printText ?? '');
                                    final isActive = dt.isActive == 'Y';
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(titleText.isNotEmpty ? titleText : 'No Text'),
                                        subtitle: Text('${isThai ? 'ลำดับที่' : 'Seq'}: ${dt.seq ?? 0}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(dt),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(dt, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(dt, 'Y'),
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
