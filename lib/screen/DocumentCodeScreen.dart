import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';

class DocumentCodeScreen extends StatefulWidget {
  final EnvConfig config;
  const DocumentCodeScreen({super.key, required this.config});

  @override
  State<DocumentCodeScreen> createState() => _DocumentCodeScreenState();
}

class _DocumentCodeScreenState extends State<DocumentCodeScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];

  String _documentType = 'FO_RECEIPT';
  
  Map<String, String> get documentTypeList => {
    'FO_RECEIPT': isThai ? 'ใบเสร็จรับเงิน' : 'Receipt',
    'PURCHASE_ORDER': isThai ? 'ใบสั่งซื้อ' : 'Purchase Order',
    'STOCK_COUNT': isThai ? 'ใบนับสต๊อก' : 'Stock Count',
    'STOCK_ADJUST': isThai ? 'ใบปรับปรุงสต๊อก' : 'Stock Adjust',
  };

  DocumentCode? _posIDCode;
  DocumentCode? _prefixCode;
  DocumentCode? _yearCode;
  DocumentCode? _monthCode;
  DocumentCode? _dayCode;
  DocumentCode? _numberCode;

  bool cPOSID = false;
  int qPOSID = 1;
  String sPOSID = '';

  bool cPREFIX = false;
  int qPREFIX = 1;
  String vPREFIX = '';
  String sPREFIX = '';

  bool cYEAR = false;
  int qYEAR = 2;
  String vYEAR = 'AD4';
  String sYEAR = '';

  bool cMONTH = false;
  int qMONTH = 3;
  String sMONTH = '';

  bool cDAY = false;
  int qDAY = 4;
  String sDAY = '';

  bool cNUMBER = false;
  int qNUMBER = 5;
  String vNUMBER = 'SEQUENCE';
  String sNUMBER = '';

  bool canUpdate = false;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchDocumentCode();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_DOCUMENT_CODE');      
      
      if (mounted) {
        setState(() {
          _adminMenuList = menu;
          canUpdate = (mp?.canUpdate ?? 'N') == 'Y';
        });
      }
    }
  }

  Future<void> _fetchDocumentCode() async {
    setState(() {
      _isLoading = true;
    });

    final isar = Isar.getInstance()!;
    final codes = await isar.documentCodeList
        .filter()
        .documentTypeEqualTo(_documentType)
        .sortBySeq()
        .findAll();

    _posIDCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'POSID', orElse: () => null);
    _prefixCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'PREFIX', orElse: () => null);
    _yearCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'YEAR', orElse: () => null);
    _monthCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'MONTH', orElse: () => null);
    _dayCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'DAY', orElse: () => null);
    _numberCode = codes.cast<DocumentCode?>().firstWhere((c) => c?.name == 'NUMBER', orElse: () => null);

    if (mounted) {
      setState(() {
        cPOSID = _posIDCode?.isActive == 'Y';
        qPOSID = _posIDCode?.seq ?? 1;
        sPOSID = _posIDCode?.seperator ?? '';

        cPREFIX = _prefixCode?.isActive == 'Y';
        qPREFIX = _prefixCode?.seq ?? 1;
        vPREFIX = _prefixCode?.value ?? '';
        sPREFIX = _prefixCode?.seperator ?? '';

        cYEAR = _yearCode?.isActive == 'Y';
        qYEAR = _yearCode?.seq ?? 2;
        vYEAR = _yearCode?.value ?? 'AD4';
        sYEAR = _yearCode?.seperator ?? '';

        cMONTH = _monthCode?.isActive == 'Y';
        qMONTH = _monthCode?.seq ?? 3;
        sMONTH = _monthCode?.seperator ?? '';

        cDAY = _dayCode?.isActive == 'Y';
        qDAY = _dayCode?.seq ?? 4;
        sDAY = _dayCode?.seperator ?? '';        

        cNUMBER = _numberCode?.isActive == 'Y';
        qNUMBER = _numberCode?.seq ?? 5;
        vNUMBER = _numberCode?.value ?? 'SEQUENCE';
        sNUMBER = _numberCode?.seperator ?? '';
        
        _isLoading = false;
      });
    }
  }

  Future<void> _saveDocumentCode() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        if (_posIDCode != null) {
          _posIDCode!.isActive = cPOSID ? 'Y' : 'N';
          _posIDCode!.seq = qPOSID;
          _posIDCode!.seperator = sPOSID;
          _posIDCode!.isDirty = true;
          _posIDCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_posIDCode!);

          // debugPrint('_saveDocumentCode PosId: ${_posIDCode!.value}!');
        }
        if (_prefixCode != null) {
          _prefixCode!.isActive = cPREFIX ? 'Y' : 'N';
          _prefixCode!.seq = qPREFIX;
          _prefixCode!.value = vPREFIX;
          _prefixCode!.seperator = sPREFIX;
          _prefixCode!.isDirty = true;
          _prefixCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_prefixCode!);

          // debugPrint('_saveDocumentCode Prefix: ${_prefixCode!.value}!');
        }
        if (_yearCode != null) {
          _yearCode!.isActive = cYEAR ? 'Y' : 'N';
          _yearCode!.seq = qYEAR;
          _yearCode!.value = vYEAR;
          _yearCode!.seperator = sYEAR;
          _yearCode!.isDirty = true;
          _yearCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_yearCode!);

          // debugPrint('_saveDocumentCode Year: ${_yearCode!.value}!');
        }
        if (_monthCode != null) {
          _monthCode!.isActive = cMONTH ? 'Y' : 'N';
          _monthCode!.seq = qMONTH;
          _monthCode!.seperator = sMONTH;
          _monthCode!.isDirty = true;
          _monthCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_monthCode!);

          // debugPrint('_saveDocumentCode Month: ${_monthCode!.value}!');
        }
        if (_dayCode != null) {
          _dayCode!.isActive = cDAY ? 'Y' : 'N';
          _dayCode!.seq = qDAY;
          _dayCode!.seperator = sDAY;
          _dayCode!.isDirty = true;
          _dayCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_dayCode!);

          // debugPrint('_saveDocumentCode Day: ${_dayCode!.value}!');
        }
        if (_numberCode != null) {
          _numberCode!.isActive = cNUMBER ? 'Y' : 'N';
          _numberCode!.seq = qNUMBER;
          _numberCode!.value = vNUMBER;
          _numberCode!.seperator = sNUMBER;
          _numberCode!.isDirty = true;
          _numberCode!.lastUpdated = DateTime.now().toIso8601String();
          await isar.documentCodeList.put(_numberCode!);

          // debugPrint('_saveDocumentCode NumberCode: ${_numberCode!.value}!');
        }
      });

      await SyncService.syncMaster(widget.config);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isThai ? 'บันทึกสำเร็จ' : 'Saved successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isThai ? 'เกิดข้อผิดพลาด: $e' : 'Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildTopHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Expanded(
              child: Text(
                isThai ? 'รหัสเอกสาร' : 'Document Code',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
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
            // const SizedBox(width: 8),
            
            DropdownButton<String>(
              value: _documentType,
              items: documentTypeList.entries.map((e) => DropdownMenuItem(
                value: e.key,
                child: Text(e.value),
              )).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _documentType = val;
                  });
                  _fetchDocumentCode();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildSeqDropdown(int value, Function(int) onChanged) {
    // debugPrint('_buildSeqDropdown value: $value');

    return DropdownButton<int>(
      value: value,
      items: [1, 2, 3, 4, 5].map((e) => DropdownMenuItem(value: e, child: Text(e.toString()))).toList(),
      onChanged: (val) {
        if (val != null) onChanged(val);
      },
    );
  }

  Widget _buildSeparatorInput(String value, Function(String) onChanged) {
    return SizedBox(
      width: 40,
      child: TextField(
        controller: TextEditingController(text: value)..selection = TextSelection.collapsed(offset: value.length),
        maxLength: 1,
        decoration: const InputDecoration(
          counterText: '',
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String seqLabel = isThai ? 'ลำดับ' : 'Seq';
    final String followWithLabel = isThai ? 'ตามด้วย' : 'follow with';

    final double secondRowLeftPadding = 48.0;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          _buildTopHeader(),
          Expanded(
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_documentType == 'FO_RECEIPT') ...[
                              Row(
                                children: [
                                  Checkbox(value: cPOSID, onChanged: (v) => setState(() => cPOSID = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qPOSID, (v) => setState(() => qPOSID = v)),
                                  const SizedBox(width: 16),
                                  Text(isThai ? 'รหัสเครื่อง POS' : 'POS code'),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  Text(followWithLabel),
                                  const SizedBox(width: 8),
                                  _buildSeparatorInput(sPOSID, (v) => setState(() => sPOSID = v)),
                                ],
                              ),
                              const Divider(),
                            ],
                            // if (_prefixCode != null) ...[
                              Row(
                                children: [
                                  Checkbox(value: cPREFIX, onChanged: (v) => setState(() => cPREFIX = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qPREFIX, (v) => setState(() => qPREFIX = v)),
                                  const SizedBox(width: 16),
                                  Text(isThai ? 'อักษรนำ' : 'Prefix code'),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 100,
                                    child: TextField(
                                      controller: TextEditingController(text: vPREFIX)..selection = TextSelection.collapsed(offset: vPREFIX.length),
                                      decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                                      onChanged: (v) => vPREFIX = v,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  Text(followWithLabel),
                                  const SizedBox(width: 8),
                                  _buildSeparatorInput(sPREFIX, (v) => sPREFIX = v),
                                ],
                              ),
                              const Divider(),
                            // ],                          
                            // if (_yearCode != null) ...[
                              Row(
                                children: [
                                  Checkbox(value: cYEAR, onChanged: (v) => setState(() => cYEAR = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qYEAR, (v) => setState(() => qYEAR = v)),
                                  const SizedBox(width: 16),
                                  DropdownButton<String>(
                                    value: vYEAR,
                                    items: [
                                      DropdownMenuItem(value: 'AD4', child: Text('${isThai ? 'ปี ค.ศ.' : 'AD year'} 4 ${isThai ? 'หลัก' : 'digits'}')),
                                      DropdownMenuItem(value: 'AD2', child: Text('${isThai ? 'ปี ค.ศ.' : 'AD year'} 2 ${isThai ? 'หลัก' : 'digits'}')),
                                      DropdownMenuItem(value: 'BE4', child: Text('${isThai ? 'ปี พ.ศ.' : 'BE year'} 4 ${isThai ? 'หลัก' : 'digits'}')),
                                      DropdownMenuItem(value: 'BE2', child: Text('${isThai ? 'ปี พ.ศ.' : 'BE year'} 2 ${isThai ? 'หลัก' : 'digits'}')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) setState(() => vYEAR = val);
                                    },
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  Text(followWithLabel),
                                  const SizedBox(width: 8),
                                  _buildSeparatorInput(sYEAR, (v) => sYEAR = v),
                                ],
                              ),
                              const Divider(),
                            // ],
                            // if (_monthCode != null) ...[
                              Row(
                                children: [
                                  Checkbox(value: cMONTH, onChanged: (v) => setState(() => cMONTH = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qMONTH, (v) => setState(() => qMONTH = v)),
                                  const SizedBox(width: 16),
                                  Text(isThai ? 'เดือน 2 หลัก' : 'Month 2 digits'),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  Text(followWithLabel),
                                  const SizedBox(width: 8),
                                  _buildSeparatorInput(sMONTH, (v) => sMONTH = v),
                                ],
                              ),
                              const Divider(),
                            // ],
                            // if (_dayCode != null) ...[
                              Row(
                                children: [
                                  Checkbox(value: cDAY, onChanged: (v) => setState(() => cDAY = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qDAY, (v) => setState(() => qDAY = v)),
                                  const SizedBox(width: 16),
                                  Text(isThai ? 'วัน 2 หลัก' : 'Day 2 digits'),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  Text(followWithLabel),
                                  const SizedBox(width: 8),
                                  _buildSeparatorInput(sDAY, (v) => sDAY = v),
                                ],
                              ),
                              const Divider(),
                            // ],
                            // if (_numberCode != null) ...[
                              Row(
                                children: [
                                  Checkbox(value: cNUMBER, onChanged: (v) => setState(() => cNUMBER = v ?? false)),
                                  Text(seqLabel),
                                  const SizedBox(width: 8),
                                  _buildSeqDropdown(qNUMBER, (v) => setState(() => qNUMBER = v)),
                                const SizedBox(width: 16),
                                DropdownButton<String>(
                                  value: vNUMBER,
                                  items: [
                                    DropdownMenuItem(value: 'SEQUENCE', child: Text(isThai ? 'เลขลำดับ' : 'Sequence number')),
                                    DropdownMenuItem(value: 'RANDOM', child: Text(isThai ? 'เลขสุ่ม' : 'Random number')),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) setState(() => vNUMBER = val);
                                  },
                                ),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(width: secondRowLeftPadding),
                                  _buildSeparatorInput(sNUMBER, (v) => sNUMBER = v),
                                  const SizedBox(width: 8),
                                  Text(isThai ? 'หลัก' : 'digits'),
                                ],
                              ),
                            // ],
                            const SizedBox(height: 32),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    _fetchDocumentCode(); // Reset to current db state
                                  },
                                  child: Text(isThai ? 'ยกเลิก' : 'Cancel'),
                                ),
                                const SizedBox(width: 16),

                                if (canUpdate)
                                ElevatedButton(
                                  onPressed: _saveDocumentCode,
                                  child: Text(isThai ? 'บันทึก' : 'Save'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
