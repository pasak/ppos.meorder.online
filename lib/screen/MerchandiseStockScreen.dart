import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:meorder_ppos/lib/EnvConfig.dart';
import 'package:meorder_ppos/screen/PPosScreen.dart';
import 'package:meorder_ppos/services/GeneralServices.dart';
import 'package:meorder_ppos/database/IsarModels.dart';
import 'package:isar/isar.dart';
import 'package:uuid/uuid.dart';
import 'package:meorder_ppos/screen/PurchaseScreen.dart';
import 'package:meorder_ppos/services/SyncService.dart';

class MerchandiseStockScreen extends StatefulWidget {
  final EnvConfig config;
  const MerchandiseStockScreen({super.key, required this.config});

  @override
  State<MerchandiseStockScreen> createState() => _MerchandiseStockScreenState();
}

class _MerchandiseStockScreenState extends State<MerchandiseStockScreen> {
  bool get isThai => widget.config.language == 'th';
  List<RoleMasterPermission> _adminMenuList = [];
  bool _isLoading = false;
  List<Map<String, dynamic>> _merchandiseCategories = [];
  String _error = '';

  bool showAll = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _fetchMerchandiseCategories();
  }

  Future<void> _loadPermissions() async {
    final roleID = widget.config.UserRole;
    if (roleID != null) {
      final menu = await GeneralServices.getAdminMenuList(
        roleID,
        widget.config,
      );

      if (mounted) {
        setState(() {
          _adminMenuList = menu;
        });
      }
    }
  }

  Future<void> _fetchMerchandiseCategories() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final isar = Isar.getInstance()!;

      Future<bool> haveNextLevelStock(String? merchandise_item_ID, int startLevel) async {
        if (merchandise_item_ID == null) return false;
        bool have = false;
        final nextPacks = await isar.merchandisePackList
            .filter()
            .merchandise_item_IDEqualTo(merchandise_item_ID)
            .and()
            .levelGreaterThan(startLevel - 1)
            .sortByLevel()
            .findAll();

        for (var pack in nextPacks) {
          debugPrint('haveNextLevelStock nextPacks level: ${pack.level} packName: ${pack.packName}');

          if (have == false) {
            final msPack = await isar.merchandiseStockList
                .filter()
                .stockTypeEqualTo('merchandise_pack')
                .and()
                .stockIDEqualTo(pack.id)
                .findFirst();

            debugPrint('haveNextLevelStock msPack.availableQuantity: ${msPack?.availableQuantity}');

            double packStockQty = msPack?.availableQuantity ?? 0.0;

            if (packStockQty > 0.0) {
              have = true;
            }
          }
        }
        return have;
      }
      final rawCategories = await isar.merchandiseCategoryList
          .filter()
          .isActiveEqualTo('Y')
          .findAll();

      final String reorderPointLabel = isThai ? 'จุดสั่งซื้อ' : 'Reorder point';
      final String orderQuantityLabel = isThai
          ? 'จำนวนสั่งซื้อ'
          : 'Order quantity';

      final Map<String, Map<String, dynamic>> catMap = {};
      for (var c in rawCategories) {
        List<Map<String, dynamic>> stockItems = [];

        final rawItems = await isar.merchandiseItemList
            .filter()
            .merchandise_category_IDEqualTo(c.id)
            .isActiveEqualTo('Y')
            .findAll();

        for (var item in rawItems) {
          List<Map<String, dynamic>> stocks = [];
          bool itemReorder = false;
          String reorderPointStr = '';
          String orderQuantityStr = '';
          double unitCost = 0.0;

          final mp = await isar.merchandisePurchaseList
              .filter()
              .merchandise_item_IDEqualTo(item.id)
              .findFirst();

          final ms = await isar.merchandiseStockList
              .filter()
              .stockTypeEqualTo('merchandise_item')
              .and()
              .stockIDEqualTo(item.id)
              .findFirst();

          if (mp?.minimiumStockType == 'merchandise_item') {
            double qty = mp?.minimiumQuantity is num
                ? (mp?.minimiumQuantity as num).toDouble()
                : 0.0;
            String qtyStr = qty == qty.toInt()
                ? qty.toInt().toString()
                : qty.toString();

            reorderPointStr =
                '$reorderPointLabel $qtyStr ${item.unitName ?? ''}';
          }

          if (mp?.orderStockType == 'merchandise_item') {
            double qty = mp?.orderQuantity is num
                ? (mp?.orderQuantity as num).toDouble()
                : 0.0;
            String qtyStr = qty == qty.toInt()
                ? qty.toInt().toString()
                : qty.toString();

            orderQuantityStr =
                '$orderQuantityLabel $qtyStr ${item.unitName ?? ''}';

            unitCost = ms?.unitCost ?? 0.0;
          }

          double itemStockQty = ms?.availableQuantity ?? 0.0;
          if (ms != null || mp?.minimiumStockType == 'merchandise_item') {
            bool r =
                (mp?.minimiumStockType == 'merchandise_item' &&
                (mp?.minimiumQuantity ?? 0) >= itemStockQty);

            if (r) {
              bool hasNext = await haveNextLevelStock(item.id, 1);
              if (hasNext) r = false;
            }

            if (r && !itemReorder) itemReorder = true;
            stocks.add({
              'quantity': itemStockQty,
              'name': item.unitName ?? '',
              'reorder': r,
            });
          }

          final rawPacks = await isar.merchandisePackList
              .filter()
              .merchandise_item_IDEqualTo(item.id)
              .sortByLevel()
              .findAll();
          for (var pack in rawPacks) {
            final msPack = await isar.merchandiseStockList
                .filter()
                .stockTypeEqualTo('merchandise_pack')
                .and()
                .stockIDEqualTo(pack.id)
                .findFirst();
            double packStockQty = msPack?.availableQuantity ?? 0.0;

            if (msPack != null ||
                (mp?.minimiumStockType == 'merchandise_pack' &&
                    mp?.minimiumStockID == pack.id)) {
              bool r =
                  (mp?.minimiumStockType == 'merchandise_pack' &&
                  mp?.minimiumStockID == pack.id &&
                  (mp?.minimiumQuantity ?? 0) >= packStockQty);

              if (r) {
                bool hasNext = await haveNextLevelStock(item.id, (pack.level ?? 0) + 1);
                if (hasNext) r = false;

                debugPrint('haveNextLevelStock pack.level: ${(pack.level ?? 0) + 1} hasNext: $hasNext r = $r');
              }

              if (r && !itemReorder) itemReorder = true;
              stocks.add({
                'quantity': packStockQty,
                'name': pack.packName ?? '',
                'reorder': r,
              });
            }

            if (mp?.minimiumStockType == 'merchandise_pack' &&
                mp?.minimiumStockID == pack.id) {
              double qty = mp?.minimiumQuantity is num
                  ? (mp?.minimiumQuantity as num).toDouble()
                  : 0.0;
              String qtyStr = qty == qty.toInt()
                  ? qty.toInt().toString()
                  : qty.toString();

              reorderPointStr =
                  '$reorderPointLabel $qtyStr ${pack.packName ?? ''}';
            }

            if (mp?.orderStockType == 'merchandise_pack' &&
                mp?.orderStockID == pack.id) {
              double qty = mp?.orderQuantity is num
                  ? (mp?.orderQuantity as num).toDouble()
                  : 0.0;
              String qtyStr = qty == qty.toInt()
                  ? qty.toInt().toString()
                  : qty.toString();

              orderQuantityStr =
                  '$orderQuantityLabel $qtyStr ${pack.packName ?? ''}';

              unitCost = ms?.unitCost ?? 0.0;
            }
          }

          if (stocks.isNotEmpty && (showAll || itemReorder)) {
            stockItems.add({
              'productName': item.productName ?? '',
              'reorderPoint': reorderPointStr,
              'orderQuantity': orderQuantityStr,
              'stocks': stocks,
              'reorder': itemReorder,
              'merchandisePurchase': mp,
              'unitCost': unitCost,
            });
          }
        }

        catMap[c.id!] = {
          'ID': c.id,
          'ParentType': c.parentType,
          'ParentID': c.parentID,
          'CategoryName': c.categoryName,
          'Sub': <Map<String, dynamic>>[],
          'StockItems': stockItems,
        };
      }

      List<Map<String, dynamic>> rootNodes = [];
      for (var c in rawCategories) {
        if (c.parentType == 'shop' ||
            c.parentType == null ||
            c.parentType!.isEmpty) {
          rootNodes.add(catMap[c.id!]!);
        } else if (c.parentType == 'merchandise_category') {
          if (catMap.containsKey(c.parentID)) {
            (catMap[c.parentID]!['Sub'] as List).add(catMap[c.id!]!);
          } else {
            rootNodes.add(catMap[c.id!]!);
          }
        }
      }

      setState(() {
        _merchandiseCategories = rootNodes;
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

  Widget _buildCategoryNode(Map<String, dynamic> category, int level) {
    final subCategories = List<Map<String, dynamic>>.from(
      category['Sub'] ?? [],
    );
    final stockItems = List<Map<String, dynamic>>.from(
      category['StockItems'] ?? [],
    );
    final hasSub = subCategories.isNotEmpty;
    final paddingLeft = 16.0 + (level * 16.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stockItems.isNotEmpty || hasSub)
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.black12)),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: paddingLeft,
                top: 8.0,
                bottom: 8.0,
                right: 8.0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      category['CategoryName'] ?? '',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        for (var si in stockItems)
          Card(
            // margin: EdgeInsets.only(left: paddingLeft + 16.0, right: 16.0, top: 4.0, bottom: 4.0),
            margin: EdgeInsets.only(
              left: 16.0,
              right: 16.0,
              top: 4.0,
              bottom: 4.0,
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          si['productName'],
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 4.0),
                        if ((si['reorderPoint'] ?? '').toString().isNotEmpty)
                          Text(
                            si['reorderPoint'],
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                        if ((si['orderQuantity'] ?? '').toString().isNotEmpty)
                          Text(
                            si['orderQuantity'],
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: (si['stocks'] as List).map<Widget>((s) {
                      double qty = s['quantity'] is num
                          ? (s['quantity'] as num).toDouble()
                          : 0.0;
                      String qtyStr = qty == qty.toInt()
                          ? qty.toInt().toString()
                          : qty.toString();

                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4.0),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: s['reorder'] ? Colors.red : Colors.grey,
                          ),
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              qtyStr,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(s['name'].toString()),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        if (hasSub)
          ...subCategories.map(
            (subCat) => _buildCategoryNode(subCat, level + 1),
          ),
      ],
    );
  }

  Widget _buildTopHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Text(
                    isThai ? 'สต็อก' : 'Stock',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.home, color: Colors.black),
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PPosScreen(config: widget.config),
                      ),
                      (Route<dynamic> route) => false,
                    );
                  },
                ),
                GeneralServices.getAdminPopupMenuButton(
                  context,
                  widget.config,
                  _adminMenuList,
                  isThai,
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: showAll ? Colors.blue : Colors.grey[200],
                      foregroundColor: showAll ? Colors.white : Colors.black,
                    ),
                    onPressed: () {
                      setState(() {
                        showAll = true;
                        _fetchMerchandiseCategories();
                      });
                    },
                    child: Text(isThai ? 'ทั้งหมด' : 'All'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: !showAll
                          ? Colors.blue
                          : Colors.grey[200],
                      foregroundColor: !showAll ? Colors.white : Colors.black,
                    ),
                    onPressed: () {
                      setState(() {
                        showAll = false;
                        _fetchMerchandiseCategories();
                      });
                    },
                    child: Text(isThai ? 'ถึงจุดสั่งซื้อ' : 'Reorder point'),
                  ),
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
            child: _isLoading && _merchandiseCategories.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      if (_error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(
                            _error,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _fetchMerchandiseCategories,
                          child: _merchandiseCategories.isEmpty
                              ? ListView(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(32.0),
                                      child: Center(
                                        child: Text(
                                          isThai ? 'ไม่มีข้อมูล' : 'No Data',
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  itemCount: _merchandiseCategories.length,
                                  itemBuilder: (context, index) {
                                    final category =
                                        _merchandiseCategories[index];
                                    return _buildCategoryNode(category, 0);
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(16.0),
            color: Colors.white,
            width: double.infinity,
            child: SafeArea(
              top: false,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _processCreatePurchaseOrder,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                ),
                child: Text(
                  isThai ? 'สร้างใบสั่งซื้อ' : 'Create purchase order',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _processCreatePurchaseOrder() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final isar = Isar.getInstance()!;
      for (var category in _merchandiseCategories) {
        await _processCategoryForPurchaseOrder(category, isar);
      }
      
      await SyncService.syncPurchaseOrder(widget.config);

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PurchaseScreen(config: widget.config),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _processCategoryForPurchaseOrder(
    Map<String, dynamic> category,
    Isar isar,
  ) async {
    final stockItems = List<Map<String, dynamic>>.from(
      category['StockItems'] ?? [],
    );

    for (var si in stockItems) {
      if (si['reorder'] == true && si['merchandisePurchase'] != null) {
        await _createPurchaseOrderItem(
          isar,
          si['merchandisePurchase'],
          si['unitCost'] ?? 0.0,
        );
      }
    }

    final subCategories = List<Map<String, dynamic>>.from(
      category['Sub'] ?? [],
    );
    for (var subCat in subCategories) {
      await _processCategoryForPurchaseOrder(subCat, isar);
    }
  }

  Future<void> _createPurchaseOrderItem(
    Isar isar,
    MerchandisePurchase mp,
    double unitCost,
  ) async {
    var po = await isar.purchaseOrderList
        .filter()
        .storeTypeEqualTo('shop_branch')
        .and()
        .storeIDEqualTo(widget.config.shop_branch_ID ?? '')
        .and()
        .supplier_IDEqualTo(mp.supplier_ID ?? '')
        .and()
        .statusEqualTo('Created')
        .findFirst();

    int seq = 1;

    if (po == null) {
      po = await _createPurchaseOrder(isar, mp.supplier_ID ?? '');
    } else {
      final seqCount = await isar.purchaseOrderItemList
          .filter()
          .purchase_order_IDEqualTo(po.id ?? '')
          .count();
      seq = seqCount + 1;
    }

    String poiID = const Uuid().v4();

    final poi = PurchaseOrderItem()
      ..id = poiID
      ..purchase_order_ID = po.id
      ..seq = seq
      ..stockType = mp.orderStockType
      ..stockID = mp.orderStockID
      ..orderQuantity = mp.orderQuantity ?? 0.0
      ..unitPrice = unitCost
      ..itemAmount = (mp.orderQuantity ?? 0.0) * unitCost
      ..receivedQuantity = 0.0
      ..unitCost = unitCost
      ..status = 'Created'
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    po.sumAmount = (po.sumAmount ?? 0.0) + (poi.itemAmount ?? 0.0);
    po.totalAmount = (po.totalAmount ?? 0.0) + (poi.itemAmount ?? 0.0);

    await isar.writeTxn(() async {
      await isar.purchaseOrderList.put(po!);
      await isar.purchaseOrderItemList.put(poi);
    });

    debugPrint('_createPurchaseOrderItem seq ${poi.seq} stockType ${poi.stockType} stockID ${poi.stockID} orderQuantity ${poi.orderQuantity} unitPrice ${poi.unitPrice} itemAmount ${poi.itemAmount} sumAmount ${po.sumAmount}');
  }

  Future<PurchaseOrder> _createPurchaseOrder(
    Isar isar,
    String supplierID,
  ) async {
    String code = await GeneralServices.getDocumentCode('PURCHASE_ORDER');
    String poID = const Uuid().v4();

    final po = PurchaseOrder()
      ..id = poID
      ..code = code
      ..storeType = 'shop_branch'
      ..storeID = widget.config.shop_branch_ID
      ..supplier_ID = supplierID
      ..supplierDocumentNumber = ''
      ..vatType = ''
      ..sumAmount = 0.0
      ..vatAmount = 0.0
      ..totalAmount = 0.0
      ..paidAmount = 0.0
      ..status = 'Created'
      ..paymentType = ''
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    final poLog = PurchaseOrderLog()
      ..id = const Uuid().v4()
      ..purchase_order_ID = poID
      ..status = 'Created'
      ..remark = ''
      ..shop_user_ID = int.tryParse(widget.config.UserID ?? '0') ?? 0
      ..lastUpdated = DateTime.now().toIso8601String()
      ..isDirty = true;

    await isar.writeTxn(() async {
      await isar.purchaseOrderList.put(po);
      await isar.purchaseOrderLogList.put(poLog);
    });

    debugPrint('_createPurchaseOrder code $code supplier_ID $supplierID');

    return po;
  }
}
