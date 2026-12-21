import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:isar/isar.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/screen/FoodMenuScreen.dart';
import 'package:meorder_ppos/screen/PaymentScreen.dart';
import 'package:meorder_ppos/model/DisplayOrderItem.dart';
import 'package:meorder_ppos/services/PrintService.dart';
import 'package:meorder_ppos/services/SyncService.dart';

class ReceiptScreen extends StatefulWidget {
  final EnvConfig config;
  const ReceiptScreen({super.key, required this.config});

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  late Isar isar;
  bool isLoading = true;
  String currentStatus = 'Wait4Payment';
  List<Receipt> receipts = [];
  Map<String, String> receiptPrefixMap = {};
  Map<String, List<DisplayOrderItem>> orderItemsMap = {};
  Set<String> expandedReceiptIds = {};

  int currentPage = 0;
  final int itemsPerPage = 10;
  bool hasNextPage = false;

  bool get isThai => widget.config.language == 'th';

  @override
  void initState() {
    super.initState();
    isar = Isar.getInstance()!;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => isLoading = true);
    try {
      await SyncService.syncReceipt(widget.config);
      DateTime now = DateTime.now();
      String todayStr = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String();

      var query = currentStatus == 'Wait4Payment'
          ? isar.receiptList
              .where()
              .filter()
              .createdAtGreaterThan(DateTime.parse(todayStr))
              .and()
              .statusEqualTo('Wait4Payment')
              .or()
              .createdAtGreaterThan(DateTime.parse(todayStr))
              .and()
              .statusEqualTo('InformPayment')
          : isar.receiptList
              .where()
              .filter()
              .statusEqualTo(currentStatus == 'Served' ? 'Paid' : currentStatus)
              .and()
              .createdAtGreaterThan(DateTime.parse(todayStr));

      if (currentStatus == 'Paid' || currentStatus == 'Served') {
        var allReceipts = await query.sortByCreatedAtDesc().findAll();
        List<Receipt> filtered = [];
        for (var r in allReceipts) {
          if (r.id == null) continue;
          final order = await isar.foodOrderList
              .where()
              .filter()
              .parentIDEqualTo(r.id!)
              .and()
              .parentTypeEqualTo('receipt')
              .findFirst();
          if (order != null) {
            if (currentStatus == 'Paid' && (order.status == 'OrderFood' || order.status == 'KitchenPrinted')) {
              filtered.add(r);
            } else if (currentStatus == 'Served' && order.status == 'Served') {
              filtered.add(r);
            }
          }
        }
        
        if (currentStatus == 'Served') {
          final totalCount = filtered.length;
          hasNextPage = (currentPage + 1) * itemsPerPage < totalCount;
          int start = currentPage * itemsPerPage;
          int end = start + itemsPerPage;
          receipts = filtered.sublist(start, end > totalCount ? totalCount : end);
        } else {
          receipts = filtered;
          hasNextPage = false;
        }
      } else if (currentStatus == 'Cancel') {
        final totalCount = await query.count();
        hasNextPage = (currentPage + 1) * itemsPerPage < totalCount;

        receipts = await query
            .sortByCreatedAtDesc()
            .offset(currentPage * itemsPerPage)
            .limit(itemsPerPage)
            .findAll();
      } else {
        receipts = await query.sortByCreatedAtDesc().findAll();
        hasNextPage = false;
      }

      for (var receipt in receipts) {
        if (receipt.id == null) continue;

        final order = await isar.foodOrderList
            .where()
            .filter()
            .parentIDEqualTo(receipt.id!)
            .and()
            .parentTypeEqualTo('receipt')
            .findFirst();

        if (order != null) {
          String prefix = order.serveType == 'ServeTable' ? 'T' : 'H';
          receiptPrefixMap[receipt.id!] = '$prefix${order.number ?? ''}';

          final items = await isar.foodOrderItemList
              .where()
              .filter()
              .food_order_IDEqualTo(order.id)
              .findAll();

          List<DisplayOrderItem> tempDisplayItems = [];
          for (var item in items) {
            String itemName = '';
            String kitchenItemName = '';
            if (item.food_item_ID != null) {
              final foodItem = await isar.foodItemList
                  .where()
                  .filter()
                  .idEqualTo(item.food_item_ID!)
                  .findFirst();
              if (foodItem != null) {
                itemName = isThai
                    ? (foodItem.thaiName ?? '')
                    : (foodItem.englishName ?? '');
                kitchenItemName = foodItem.kitchenName ?? itemName;
              }
            }
            String sizeName = '';
            String kitchenSizeName = '';
            if (item.food_size_ID != null && item.food_size_ID!.isNotEmpty) {
              final foodSize = await isar.foodSizeList
                  .where()
                  .filter()
                  .idEqualTo(item.food_size_ID!)
                  .findFirst();
              if (foodSize != null) {
                sizeName = isThai
                    ? (foodSize.thaiName ?? '')
                    : (foodSize.englishName ?? '');
                kitchenSizeName = foodSize.kitchenName ?? sizeName;
              }
            }
            String choiceName = '';
            String kitchenChoiceName = '';
            if (item.choiceIDList != null && item.choiceIDList!.isNotEmpty) {
              List<String> choiceIDs = item.choiceIDList!.split(',');
              List<String> choiceNames = [];
              List<String> kitchenChoiceNames = [];
              for (var cID in choiceIDs) {
                if (cID.trim().isNotEmpty) {
                  final choice = await isar.foodChoiceList
                      .where()
                      .filter()
                      .idEqualTo(cID.trim())
                      .findFirst();
                  if (choice != null) {
                    choiceNames.add(
                      isThai
                          ? (choice.thaiName ?? '')
                          : (choice.englishName ?? ''),
                    );
                    kitchenChoiceNames.add(
                      choice.kitchenName ??
                          (isThai
                              ? (choice.thaiName ?? '')
                              : (choice.englishName ?? '')),
                    );
                  }
                }
              }
              choiceName = choiceNames.join(', ');
              kitchenChoiceName = kitchenChoiceNames.join(', ');
            }

            tempDisplayItems.add(
              DisplayOrderItem(
                item: item,
                itemName: itemName,
                sizeName: sizeName,
                choiceName: choiceName,
                kitchenItemName: kitchenItemName,
                kitchenSizeName: kitchenSizeName,
                kitchenChoiceName: kitchenChoiceName,
                printColor: (receipt.status == 'Paid' && order?.status == 'OrderFood') ? 'red' : 'blue',
              ),
            );
          }
          orderItemsMap[receipt.id!] = tempDisplayItems;
        } else {
          receiptPrefixMap[receipt.id!] = '';
          orderItemsMap[receipt.id!] = [];
        }
      }
    } catch (e) {
      debugPrint("Error loading receipts: $e");
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _updateReceipt(String id, String status, [double? receiveAmount]) async {
    try {
      final receipt = await isar.receiptList.where().filter().idEqualTo(id).findFirst();
      if (receipt != null) {
        await isar.writeTxn(() async {
          receipt.status = status;
          if (receiveAmount != null) {
            receipt.paidAmount = receiveAmount;
          }
          receipt.lastUpdated = DateTime.now().toIso8601String();
          receipt.isDirty = true;
          await isar.receiptList.put(receipt);
        });
        await SyncService.syncReceipt(widget.config);

        if (status == 'Paid') {
          final foodOrders = await isar.foodOrderList
              .where()
              .filter()
              .parentIDEqualTo(id)
              .and()
              .parentTypeEqualTo('receipt')
              .findAll();
          final displayItems = orderItemsMap[id] ?? [];
          final receiptItems = await isar.receiptItemList.where().filter().receipt_IDEqualTo(id).findAll();
          
          await PrintService.processPrintFlow(
            context: context,
            isar: isar,
            config: widget.config,
            receipt: receipt,
            foodOrders: foodOrders,
            displayItems: displayItems,
            receiptItems: receiptItems,
            isThai: isThai,
            isMT: receipt.paymentType == 'MoneyTransfer',
            onComplete: () {
              _loadData();
            },
          );
          return;
        }
        _loadData();
      }
    } catch (e) {
      debugPrint("Error updating receipt: $e");
    }
  }

  Widget _buildStatusButton(String status, String label) {
    bool isSelected = currentStatus == status;
    return Expanded(
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected ? Colors.blue : Colors.grey[200],
          foregroundColor: isSelected ? Colors.white : Colors.black87,
        ),
        onPressed: () {
          setState(() {
            currentStatus = status;
            currentPage = 0;
            expandedReceiptIds.clear();
          });
          _loadData();
        },
        child: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(
            CupertinoIcons.home,
            color: Colors.black,
          ),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => PPosScreen(config: widget.config),
              ),
              (route) => false,
            );
          },
        ),
        title: Text(isThai ? 'ใบเสร็จรับเงิน' : 'Receipts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              _loadData();
            },
          ),
          /*
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      FoodMenuScreen(config: widget.config, receiptID: null),
                ),
              );
            },
          ),
          */
        ],
      ),
/*
      appBar: AppBar(
        title: Text(isThai ? 'ใบเสร็จรับเงิน' : 'Receipts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              _loadData();
            },
          ),
          IconButton(
            // icon: const Icon(Icons.home),
            icon: const Icon(
              CupertinoIcons.home,
              color: Colors.black,
            ),
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (context) => PPosScreen(config: widget.config),
                ),
                (route) => false,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      FoodMenuScreen(config: widget.config, receiptID: null),
                ),
              );
            },
          ),
        ],
      ),
*/      
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                _buildStatusButton('Wait4Payment', isThai ? 'รอ' : 'Wait'),
                const SizedBox(width: 8),
                _buildStatusButton('Paid', isThai ? 'จ่าย' : 'Paid'),
                const SizedBox(width: 8),
                _buildStatusButton('Served', isThai ? 'เสิร์ฟ' : 'Served'),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: currentStatus == 'Cancel'
                          ? Colors.blue
                          : Colors.grey[200],
                      foregroundColor: currentStatus == 'Cancel'
                          ? Colors.white
                          : Colors.black87,
                    ),
                    onPressed: () {
                      setState(() {
                        currentStatus = 'Cancel';
                        currentPage = 0;
                        expandedReceiptIds.clear();
                      });
                      _loadData();
                    },
                    child: const Icon(Icons.delete),
                  ),
                ),                
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : receipts.isEmpty
                ? Center(child: Text(isThai ? 'ไม่มีข้อมูล' : 'No Data'))
                : ListView.builder(
                    itemCount: receipts.length,
                    itemBuilder: (context, index) {
                      final receipt = receipts[index];
                      String prefixName = receiptPrefixMap[receipt.id] ?? '';
                      bool isExpanded = expandedReceiptIds.contains(receipt.id);

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(
                                '$prefixName ฿${receipt.totalAmount?.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (currentStatus == 'Wait4Payment' &&
                                      receipt.status == 'Wait4Payment') ...[
                                    IconButton(
                                      icon: const Icon(
                                        CupertinoIcons.cart,
                                        color: Colors.blue,
                                      ),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => PPosScreen(
                                              config: widget.config,
                                              receiptID: receipt.id!,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.attach_money,
                                        color: Colors.green,
                                      ),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => PaymentScreen(
                                              config: widget.config,
                                              receiptID: receipt.id!,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                  if (currentStatus == 'Wait4Payment' && receipt.status == 'InformPayment')
                                    IconButton(
                                      icon: const Icon(
                                        Icons.image,
                                        color: Colors.blue,
                                      ),
                                      onPressed: () async {
                                        final receiveAmountController = TextEditingController(text: receipt.totalAmount?.toStringAsFixed(2) ?? '0.00');

                                        final pt = await isar.paymentTransactionList
                                            .where()
                                            .filter()
                                            .receipt_IDEqualTo(receipt.id)
                                            .sortByIdDesc()
                                            .findFirst();

                                        List<String> verifyReasons = [];
                                        if (pt?.verifyReason != null && pt!.verifyReason!.isNotEmpty) {
                                          try {
                                            final decoded = jsonDecode(pt.verifyReason!);
                                            if (decoded is List) {
                                              verifyReasons = decoded.map((e) => e.toString()).toList();
                                            }
                                          } catch (_) {}
                                        }

                                        final imagePath = pt?.slipFileName ?? receipt.slipFileName;

                                        showDialog(
                                          context: context,
                                          builder: (context) {
                                            return Dialog(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (pt != null && pt.reponseCode == 'PASS')
                                                    Container(
                                                      margin: const EdgeInsets.only(top: 16, left: 16, right: 16),
                                                      padding: const EdgeInsets.all(12),
                                                      decoration: BoxDecoration(
                                                        color: Colors.green[50],
                                                        border: Border.all(color: Colors.green[200]!),
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Text(isThai ? 'ผลการตรวจสอบสลิป' : 'Slip Verify Result', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green[700])),
                                                          Text(isThai ? 'ผ่าน' : 'Pass', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green[700])),
                                                        ],
                                                      ),
                                                    ),
                                                  if (pt != null && pt.reponseCode != null && pt.reponseCode != 'INFORM' && pt.reponseCode != 'PASS' && pt.reponseCode != 'PAID')
                                                    Container(
                                                      margin: const EdgeInsets.only(top: 16, left: 16, right: 16),
                                                      padding: const EdgeInsets.all(12),
                                                      decoration: BoxDecoration(
                                                        color: Colors.red[50],
                                                        border: Border.all(color: Colors.red[200]!),
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Row(
                                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Text(isThai ? 'ผลการตรวจสอบสลิป' : 'Slip Verify Result', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red[700])),
                                                              Text(pt.reponseCode == 'FAIL' ? (isThai ? 'ตรวจสอบสลิปไม่ผ่าน' : 'Slip Verify Failed') : (isThai ? 'ยอดเงินไม่ตรงกับสลิป' : 'Partial Payment'), style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red[700])),
                                                            ],
                                                          ),
                                                          if (verifyReasons.isNotEmpty) ...[
                                                            const Divider(color: Colors.red),
                                                            Text(isThai ? 'เหตุผล' : 'Reason', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red[700])),
                                                            ...verifyReasons.map((r) => Text('• $r', style: TextStyle(color: Colors.red[600], fontSize: 12))).toList(),
                                                          ]
                                                        ],
                                                      )
                                                    ),
                                                  if (imagePath != null && imagePath.isNotEmpty)
                                                    Image.network(
                                                      '${widget.config.apiUrl}$imagePath',
                                                      width: double.infinity,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (context, error, stackTrace) => const Padding(
                                                        padding: EdgeInsets.all(16.0),
                                                        child: Icon(Icons.broken_image, size: 50, color: Colors.grey),
                                                      ),
                                                    ),
                                                  Padding(
                                                    padding: const EdgeInsets.all(16.0),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: TextField(
                                                            controller: receiveAmountController,
                                                            keyboardType: const TextInputType.numberWithOptions(
                                                              decimal: true,
                                                            ),
                                                            decoration: InputDecoration(
                                                              labelText: isThai
                                                                  ? 'จำนวนเงินที่ได้รับ'
                                                                  : 'Receive Amount',
                                                              border: const OutlineInputBorder(),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: ElevatedButton(
                                                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                                          onPressed: () {
                                                            Navigator.pop(context);
                                                            _updateReceipt(receipt.id!, 'DeniedPayment');
                                                          },
                                                          child: Text(isThai ? 'ปฏิเสธ' : 'Denied', style: const TextStyle(color: Colors.white)),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: ElevatedButton(
                                                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                                                          onPressed: () {
                                                            double receiveAmt = double.tryParse(receiveAmountController.text) ?? 0.0;
                                                            Navigator.pop(context);
                                                            _updateReceipt(receipt.id!, 'Paid', receiveAmt);
                                                          },
                                                          child: Text(isThai ? 'ยืนยัน' : 'Confirm', style: const TextStyle(color: Colors.white)),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  if (currentStatus == 'Paid')
                                    IconButton(
                                      icon: const Icon(Icons.check, color: Colors.green),
                                      onPressed: () async {
                                        final foodOrders = await isar.foodOrderList
                                            .where()
                                            .filter()
                                            .parentIDEqualTo(receipt.id!)
                                            .and()
                                            .parentTypeEqualTo('receipt')
                                            .findAll();
                                        
                                        await isar.writeTxn(() async {
                                          for (var o in foodOrders) {
                                            o.status = 'Served';
                                            o.lastUpdated = DateTime.now().toIso8601String();
                                            o.isDirty = true;
                                            await isar.foodOrderList.put(o);
                                          }
/* ไม่ต้อง update receipt.status = 'Served' เพราะหน้าที่ของใบเสร็จ สิ้นสุดที่การจ่ายเงิน
                                          receipt.status = 'Served';
                                          receipt.lastUpdated = DateTime.now().toIso8601String();
                                          receipt.isDirty = true;
                                          await isar.receiptList.put(receipt);
*/
                                        });

                                        await SyncService.syncReceipt(widget.config);
                                        _loadData();
                                      },
                                    ),
                                  if (currentStatus == 'Paid')
                                    Builder(
                                      builder: (context) {
                                        final items = orderItemsMap[receipt.id!] ?? [];
                                        final printColor = items.isNotEmpty ? items.first.printColor : 'blue';
                                        return IconButton(
                                          icon: Icon(
                                            Icons.print,
                                            color: printColor == 'red' ? Colors.red : Colors.blue,
                                          ),
                                          onPressed: () async {
                                            final foodOrders = await isar.foodOrderList
                                                .where()
                                                .filter()
                                                .parentIDEqualTo(receipt.id!)
                                                .and()
                                                .parentTypeEqualTo('receipt')
                                                .findAll();
                                            final receiptItems = await isar.receiptItemList.where().filter().receipt_IDEqualTo(receipt.id!).findAll();
                                            await PrintService.processPrintFlow(
                                              context: context,
                                              isar: isar,
                                              config: widget.config,
                                              receipt: receipt,
                                              foodOrders: foodOrders,
                                              displayItems: items,
                                              receiptItems: receiptItems,
                                              isThai: isThai,
                                              isMT: receipt.paymentType == 'MoneyTransfer',
                                              onComplete: () async {
                                                if (printColor == 'red') {
                                              await isar.writeTxn(() async {
                                                for (var o in foodOrders) {
                                                  o.status = 'KitchenPrinted';
                                                  o.lastUpdated = DateTime.now().toIso8601String();
                                                  o.isDirty = true;
                                                  await isar.foodOrderList.put(o);
                                                }
                                              });

                                              for (var o in foodOrders) {
                                                debugPrint('Order ID: ${o.id}, status: ${o.status}, isDirty: ${o.isDirty}');
                                              }

                                              await SyncService.syncReceipt(widget.config);
                                              _loadData();
                                                }
                                              },
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  IconButton(
                                    icon: Icon(
                                      isExpanded
                                          ? Icons.expand_less
                                          : Icons.search,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        if (isExpanded) {
                                          expandedReceiptIds.remove(receipt.id);
                                        } else {
                                          expandedReceiptIds.add(receipt.id!);
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            if (isExpanded)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                  vertical: 8.0,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: (orderItemsMap[receipt.id] ?? []).map((
                                    di,
                                  ) {
                                    String desc =
                                        '${di.item.quantity ?? 0}x ${di.itemName}';
                                    if (di.sizeName.isNotEmpty)
                                      desc += ' ${di.sizeName}';
                                    if (di.choiceName.isNotEmpty)
                                      desc += ' ${di.choiceName}';
                                    double amount =
                                        (di.item.quantity ?? 0) *
                                        (di.item.itemPrice ?? 0.0);
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 4.0,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              desc,
                                              style: const TextStyle(
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            amount.toStringAsFixed(2),
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (!isLoading &&
              (currentStatus == 'Paid' || currentStatus == 'Cancel') &&
              (currentPage > 0 || hasNextPage))
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: currentPage > 0
                        ? () {
                            setState(() {
                              currentPage--;
                            });
                            _loadData();
                          }
                        : null,
                    child: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 16),
                  Text('${isThai ? 'หน้า' : 'Page'} ${currentPage + 1}'),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: hasNextPage
                        ? () {
                            setState(() {
                              currentPage++;
                            });
                            _loadData();
                          }
                        : null,
                    child: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
