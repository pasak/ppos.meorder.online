import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/screen/SignInScreen.dart';
import 'package:meorder_ppos/services/SyncService.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class OpenShiftWorkScreen extends StatefulWidget {
  final EnvConfig config;
  const OpenShiftWorkScreen({super.key, required this.config});

  @override
  State<OpenShiftWorkScreen> createState() => _OpenShiftWorkScreenState();
}

class _OpenShiftWorkScreenState extends State<OpenShiftWorkScreen> {
  final Isar isar = Isar.getInstance()!;
  final TextEditingController _staffCodeController = TextEditingController();

  final List<double> _cashValueList = [
    1000,
    500,
    100,
    50,
    20,
    10,
    5,
    2,
    1,
    0.5,
    0.25,
  ];
  late final List<TextEditingController> _cashAmountControllers;

  double _openAmount = 0.0;
  bool _isButtonEnabled = false;
  bool _isLoading = false;
  String _error = '';
  String _debug = '';

  bool get isThai => widget.config.language == 'th';

  User? _user = null;

  late EnvConfig _currentConfig;

  @override
  void initState() {
    super.initState();
    _cashAmountControllers = List.generate(
      _cashValueList.length,
      (_) => TextEditingController(text: '0'),
    );
    _staffCodeController.addListener(_onStaffCodeChanged);
    _currentConfig = widget.config;
  }

  @override
  void dispose() {
    _staffCodeController.removeListener(_onStaffCodeChanged);
    _staffCodeController.dispose();
    for (final controller in _cashAmountControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onStaffCodeChanged() {
    final text = _staffCodeController.text;
    if (text.length == 6 && int.tryParse(text) != null) {
      _submitCode();
    } else {
      if (_isButtonEnabled || _error.isNotEmpty) {
        setState(() {
          _isButtonEnabled = false;
          _error = '';
        });
      }
    }
  }

  Future<void> _submitCode() async {
    final staffCodeText = _staffCodeController.text.trim();
    final staffId = int.tryParse(staffCodeText);

    if (staffId == null || staffCodeText.length != 6) {
      setState(() {
        _isButtonEnabled = false;
        _error = isThai ? 'รหัสพนักงานไม่ถูกต้อง' : 'Staff Code is incorrect';
      });
      return;
    }

    final user = await isar.userList
        .where()
        .filter()
        .idEqualTo(staffId)
        .findFirst();

    setState(() {
      _debug = '_submitCode User: name ${user?.name} role ${user?.role_ID}';
    });

    if (!mounted) return;
    if (user == null) {
      setState(() {
        _isButtonEnabled = false;
        _error = isThai ? 'รหัสพนักงานไม่ถูกต้อง' : 'Staff Code is incorrect';
      });
    } else {
      setState(() {
        _user = user;
        _isButtonEnabled = true;
        _error = '';
      });
    }
  }

  int _getCashAmount(int index) {
    final parsed = int.tryParse(_cashAmountControllers[index].text.trim()) ?? 0;
    return parsed < 0 ? 0 : parsed;
  }

  void _setCashAmount(int index, int value) {
    final clamped = value < 0 ? 0 : value;
    final text = clamped.toString();
    _cashAmountControllers[index].value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _calculateOpenAmount();
  }

  void _calculateOpenAmount() {
    double total = 0.0;
    for (int i = 0; i < _cashValueList.length; i++) {
      final cashAmount = _getCashAmount(i);
      total += _cashValueList[i] * cashAmount;
    }
    setState(() {
      _openAmount = total;
    });
  }

  Future<void> _openShiftWork() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      const uuid = Uuid();
      final now = DateTime.now();
      final nowStr = now.toIso8601String();
      final shiftWorkID = uuid.v4();
      final staffCode = int.tryParse(_staffCodeController.text.trim());

      await isar.writeTxn(() async {
        final shiftWork = ShiftWork()
          ..id = shiftWorkID
          ..pos_ID = int.tryParse(widget.config.PosID ?? '0')
          ..shop_user_ID = staffCode
          ..openedAt = nowStr
          ..closedAt = ''
          ..openedAmount = _openAmount
          ..lastUpdated = nowStr
          ..isDirty = true;

        await isar.shiftWorkList.put(shiftWork);

        for (int i = 0; i < _cashValueList.length; i++) {
          final cashValue = _cashValueList[i];
          final cashAmount = _getCashAmount(i).toDouble();

          final shiftWorkCash = ShiftWorkCash()
            ..id = uuid.v4()
            ..shift_work_ID = shiftWorkID
            ..value = cashValue
            ..openedAmount = cashAmount
            ..lastUpdated = nowStr
            ..isDirty = true;

          await isar.shiftWorkCashList.put(shiftWorkCash);
        }
      });

      await SyncService.syncShiftWork(_currentConfig);

      await _signIn();

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) =>
              PPosScreen(config: _currentConfig, shiftWorkID: shiftWorkID),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }
  
  Future<void> _signIn() async {
    try {
      final storage = FlutterSecureStorage();
      final branchStr = await storage.read(key: 'branch');
      Map<String, dynamic> branchData = {};
      if (branchStr != null) {
        branchData = jsonDecode(branchStr);
        branchData['UserID'] = _user?.id.toString();
        branchData['UserRole'] = _user?.role_ID;
        branchData['language'] = _user?.language;

        setState(() {
          _debug = '_signIn branchData UserRole: ${branchData['UserRole']}';
        });
        
        await storage.write(key: 'branch', value: jsonEncode(branchData));
      }

      final updatedConfig = _currentConfig.copyWith(
        shop_ID: branchData['shop_ID']?.toString(),
        ShopName: branchData['ShopName'],
        TaxID: branchData['TaxID'],
        shop_branch_ID: branchData['shop_branch_ID']?.toString(),
        service_module_ID: branchData['service_module_ID'],
        shop_branch_service_ID: branchData['shop_branch_service_ID'],
        IntervalType: branchData['IntervalType'],
        BranchName: branchData['BranchName'],
        Address: branchData['Address'],
        Telephone: branchData['Telephone'],
        isActive: (branchData['IsActive'] == 'Y' || branchData['isActive'] == true) ? true : false,
        language: _user?.language,
        printerMacAddress: branchData['printerMacAddress'],
        isKitchen: branchData['isKitchen'],
        ReceiptPrinterModel:    branchData['ReceiptPrinterModel'],
        ReceiptConnectType:     branchData['ReceiptConnectType'],
        ReceiptPrinterAddress:  branchData['ReceiptPrinterAddress'],
        KitchenPrinterModel:    branchData['KitchenPrinterModel'],
        KitchenConnectType:     branchData['KitchenConnectType'],
        KitchenPrinterAddress:  branchData['KitchenPrinterAddress'],
        ExpireDate: branchData['ExpireDate'],
        LastUpdated: branchData['LastUpdated'],
        PosID: branchData['PosID']?.toString(),
        isExpired: branchData['isExpired'],
        UserID: _user?.id.toString(),
        UserRole: _user?.role_ID,
      );

      setState(() {
        _currentConfig = updatedConfig;
      });
    } catch (e) {
      setState(() { _error = e.toString(); });
    }
  }

  String _formatCashValue(double value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

  Widget _buildBottomFooter() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.black12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  isThai ? 'รวม' : 'Total',
                  style: const TextStyle(fontSize: 16, color: Colors.black54),
                ),
                const SizedBox(width: 8),
                Text(
                  _openAmount.toStringAsFixed(2),
                  style: const TextStyle(
                    fontSize: 20,
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isThai ? 'บาท' : 'baht',
                  style: const TextStyle(fontSize: 16, color: Colors.black54),
                ),
              ],
            ),
            ElevatedButton(
              onPressed: _isButtonEnabled && !_isLoading ? _openShiftWork : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      isThai ? 'เปิดกะ' : 'Open',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isThai ? 'เปิดกะการทำงาน' : 'Open Shift Work'),
        actions: [
          IconButton(
            icon: const Icon(Icons.login),
            tooltip: isThai ? 'เข้าสู่ระบบ' : 'Sign In',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => SignInScreen(config: _currentConfig),
                ),
              );
            },
          ),
        ],        
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isThai
                        ? 'กรุณาป้อนรหัสพนักงาน'
                        : 'Please entry staff code',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _staffCodeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: const TextStyle(fontSize: 50, letterSpacing: 5),
                    decoration: InputDecoration(
                      labelText: isThai ? 'รหัสพนักงาน' : 'Staff Code',
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _submitCode(),
                  ),
                  const SizedBox(height: 10),
                  if (_error.isNotEmpty)
                    Text(
                      _error,
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  if (_debug.isNotEmpty)
                    Text(
                      _debug,
                      style: const TextStyle(fontSize: 12, color: Colors.black),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    isThai
                        ? 'กรุณาป้อนจำนวนธนบัตร/เหรียญที่นับได้'
                        : 'Please enter the counted bills/coins',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (int i = 0; i < _cashValueList.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(
                              _formatCashValue(_cashValueList[i]),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _cashAmountControllers[i],
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (val) {
                                final parsed = int.tryParse(val);
                                if (parsed != null && parsed < 0) {
                                  _setCashAmount(i, 0);
                                } else {
                                  _calculateOpenAmount();
                                }
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: Colors.red,
                            ),
                            onPressed: () {
                              final current = _getCashAmount(i);
                              if (current > 0) {
                                _setCashAmount(i, current - 1);
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: Colors.green,
                            ),
                            onPressed: () {
                              final current = _getCashAmount(i);
                              _setCashAmount(i, current + 1);
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          _buildBottomFooter(),
        ],
      ),
    );
  }
}
