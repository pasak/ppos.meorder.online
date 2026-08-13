import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';

class SupplierScreen extends StatefulWidget {
  final EnvConfig config;
  const SupplierScreen({super.key, required this.config});

  @override
  State<SupplierScreen> createState() => _SupplierScreenState();
}

class _SupplierScreenState extends State<SupplierScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<Supplier> _suppliers = [];
  String _error = '';

  bool canCreate = false;
  bool canUpdate = false;
  bool canDelete = false;

  bool activeSelected = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchSuppliers();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(roleID, widget.config);
      final mp = await GeneralServices.getRoleMasterPermission(roleID, 'FO_SUPPLIER');
      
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

  Future<void> _fetchSuppliers() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      final isActiveStr = activeSelected ? 'Y' : 'N';
      final rawSuppliers = await isar.supplierList.filter().isActiveEqualTo(isActiveStr).findAll();
      
      setState(() {
        _suppliers = rawSuppliers;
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

  Future<void> _saveSupplier(Supplier? supplier, Map<String, dynamic> data) async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async {
        Supplier? target;
        if (supplier != null) {
          target = await isar.supplierList.filter().idEqualTo(supplier.id).findFirst();
        }
        
        target ??= Supplier()
          ..id = const Uuid().v4()
          ..shop_ID = widget.config.shop_ID;
        
        target.thaiName = data['thaiName'];
        target.englishName = data['englishName'];
        target.thaiAddress = data['thaiAddress'];
        target.englishAddress = data['englishAddress'];
        target.contactInformation = data['contactInformation'];
        target.telephone = data['telephone'];
        target.email = data['email'];
        target.taxID = data['taxID'];
        target.language = data['language'];
        target.isActive = data['isActive'];
        target.isDirty = true;
        target.lastUpdated = DateTime.now().toIso8601String();
        
        await isar.supplierList.put(target);
      });

      await SyncService.syncMaster(widget.config);

      await _fetchSuppliers();
    } catch (e) {
      setState(() { _error = 'Error saving data: $e'; });
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _showEditDialog({Supplier? supplier}) {
    final thaiNameCtrl = TextEditingController(text: supplier?.thaiName ?? '');
    final englishNameCtrl = TextEditingController(text: supplier?.englishName ?? '');
    final thaiAddressCtrl = TextEditingController(text: supplier?.thaiAddress ?? '');
    final englishAddressCtrl = TextEditingController(text: supplier?.englishAddress ?? '');
    final contactInfoCtrl = TextEditingController(text: supplier?.contactInformation ?? '');
    final telephoneCtrl = TextEditingController(text: supplier?.telephone ?? '');
    final emailCtrl = TextEditingController(text: supplier?.email ?? '');
    final taxIDCtrl = TextEditingController(text: supplier?.taxID ?? '');
    
    String selectedLanguage = supplier?.language ?? 'th';
    bool isActive = (supplier?.isActive ?? 'Y') == 'Y';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(supplier == null ? (isThai ? 'เพิ่มผู้จำหน่าย' : 'Add Supplier') : (isThai ? 'แก้ไขผู้จำหน่าย' : 'Edit Supplier')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: thaiNameCtrl, decoration: InputDecoration(labelText: isThai? 'ชื่อภาษาไทย' : 'Thai Name', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: englishNameCtrl, decoration: InputDecoration(labelText: isThai? 'ชื่อภาษาอังกฤษ' : 'English Name', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: thaiAddressCtrl, decoration: InputDecoration(labelText: isThai? 'ที่อยู่ภาษาไทย' : 'Thai Address', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: englishAddressCtrl, decoration: InputDecoration(labelText: isThai? 'ที่อยู่ภาษาอังกฤษ' : 'English Address', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: contactInfoCtrl, decoration: InputDecoration(labelText: isThai? 'ข้อมูลติดต่อ' : 'Contact Information', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: telephoneCtrl, decoration: InputDecoration(labelText: isThai? 'เบอร์โทรศัพท์' : 'Telephone', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: emailCtrl, decoration: InputDecoration(labelText: isThai? 'อีเมล' : 'Email', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: taxIDCtrl, decoration: InputDecoration(labelText: isThai? 'เลขประจำตัวผู้เสียภาษี' : 'Tax ID', border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: selectedLanguage,
                      decoration: InputDecoration(labelText: isThai? 'ภาษา' : 'Language', border: const OutlineInputBorder()),
                      items: [
                        DropdownMenuItem(value: 'th', child: Text( isThai? 'ไทย' : 'Thai')),
                        DropdownMenuItem(value: 'en', child: Text( isThai? 'อังกฤษ' : 'English')),
                      ],
                      onChanged: (val) {
                        setStateDialog(() { selectedLanguage = val ?? 'th'; });
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: Text(isThai ? 'ใช้งาน' : 'Active'),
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
                    _saveSupplier(supplier, {
                      'thaiName': thaiNameCtrl.text.trim(),
                      'englishName': englishNameCtrl.text.trim(),
                      'thaiAddress': thaiAddressCtrl.text.trim(),
                      'englishAddress': englishAddressCtrl.text.trim(),
                      'contactInformation': contactInfoCtrl.text.trim(),
                      'telephone': telephoneCtrl.text.trim(),
                      'email': emailCtrl.text.trim(),
                      'taxID': taxIDCtrl.text.trim(),
                      'language': selectedLanguage,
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

  void _showStatusChangeConfirmDialog(Supplier supplier, String newStatus) {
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
              _saveSupplier(supplier, {
                'thaiName': supplier.thaiName,
                'englishName': supplier.englishName,
                'thaiAddress': supplier.thaiAddress,
                'englishAddress': supplier.englishAddress,
                'contactInformation': supplier.contactInformation,
                'telephone': supplier.telephone,
                'email': supplier.email,
                'taxID': supplier.taxID,
                'language': supplier.language,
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
                Expanded(
                  child: Text(
                    isThai ? 'ผู้จำหน่าย' : 'Supplier',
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
                if (canCreate)
                  IconButton(
                    icon: Icon(CupertinoIcons.add, color: canCreate ? Colors.black : Colors.grey),
                    onPressed: (canCreate) ? () => _showEditDialog() : null,
                    tooltip: isThai ? 'เพิ่มผู้จำหน่าย' : 'Add Supplier',
                  ),
                IconButton(
                  icon: const Icon(CupertinoIcons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = true; });
                    _fetchSuppliers();
                  },
                  tooltip: isThai ? 'ใช้งาน' : 'Active',
                ),
                IconButton(
                  icon: const Icon(Icons.restore, color: Colors.black),
                  onPressed: () {
                    setState(() { activeSelected = false; });
                    _fetchSuppliers();
                  },
                  tooltip: isThai ? 'ไม่ใช้งาน' : 'InActive',
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  activeSelected 
                      ? (isThai ? 'ใช้งาน' : 'Active') 
                      : (isThai ? 'ไม่ใช้งาน' : 'Inactive'),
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
            child: _isLoading && _suppliers.isEmpty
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
                          onRefresh: _fetchSuppliers,
                          child: _suppliers.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(child: Text(isThai ? 'ไม่มีข้อมูลผู้จำหน่าย' : 'No Suppliers')),
                                    )
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _suppliers.length,
                                  itemBuilder: (context, index) {
                                    final supplier = _suppliers[index];
                                    final title = isThai ? (supplier.thaiName ?? '') : (supplier.englishName ?? '');
                                    final isActive = supplier.isActive == 'Y';
                                    
                                    return Card(
                                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: ListTile(
                                        title: Text(title.isNotEmpty ? title : 'No Name'),
                                        subtitle: Text(supplier.telephone ?? ''),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isActive) ...[
                                              if (canUpdate)
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  onPressed: () => _showEditDialog(supplier: supplier),
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Colors.red),
                                                  onPressed: () => _showStatusChangeConfirmDialog(supplier, 'N'),
                                                ),
                                            ] else if (canDelete) ...[
                                              IconButton(
                                                icon: const Icon(Icons.restore, color: Colors.green),
                                                onPressed: () => _showStatusChangeConfirmDialog(supplier, 'Y'),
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
