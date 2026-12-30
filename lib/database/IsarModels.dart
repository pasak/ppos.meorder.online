import 'package:isar/isar.dart';

part 'IsarModels.g.dart';

@Collection(accessor: 'userList')
class User {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? name;
  String? userName;
  String? passwordHash;
  String? role_ID;
  String? language;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'roleList')
class Role {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? thaiName;
  String? englishName;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'roleTransactionPermissionList')
class RoleTransactionPermission {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? role_ID;
  String? transaction_permission_ID;
  String? permissionLevel;
  String? partialPercent;
  String? partialAmount;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'roleMasterPermissionList')
class RoleMasterPermission {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? role_ID;
  String? master_permission_ID;
  String? thaiName;
  String? englishName;
  String? canCreate;
  String? canRead;
  String? canUpdate;
  String? canDelete;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'shopCustomerList')
class ShopCustomer {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? firstName;
  String? lastName;
  String? loginType;
  String? loginID;
  String? email;
  String? passwordHash;
  String? language;
  String? picture;
  String? telephone;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'shopTableList')
class ShopTable {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  int? code;
  String? tableNumber;
  int? numberOfSeat;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'settingValueList')
class SettingValue {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? setting_ID;
  String? name;
  String? value;
  String? type;
  String? list;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'documentCodeList')
class DocumentCode {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? documentType;
  int? seq;
  String? name;
  String? value;
  String? seperator;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'documentTypeList')
class DocumentType {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? printerModel;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'documentTemplateList')
class DocumentTemplate {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? document_type_ID;
  int? seq;
  String? printText;
  String? alignment;
  int? fontSize;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodCategoryList')
class FoodCategory {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? parentType;
  String? parentID;
  int? seq;
  String? thaiName;
  String? englishName;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodSizeList')
class FoodSize {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? parentType;
  String? parentID;
  int? seq;
  String? thaiName;
  String? englishName;
  String? kitchenName;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodItemList')
class FoodItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? food_category_ID;
  int? seq;
  String? thaiName;
  String? englishName;
  String? kitchenName;
  double? price;
  String? currency_ID;
  String? picture;
  String? localPicture;
  String? isRecommend;
  String? isServeTable;
  String? isTakeAway;
  String? isDelivery;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
  @ignore
  List<FoodItemSize>? sizes;
}

@Collection(accessor: 'foodItemSizeList')
class FoodItemSize {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? food_item_ID;
  String? food_size_ID;
  double? price;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
  @ignore
  String? name;
  @ignore
  String? priceText;
}

@Collection(accessor: 'foodOptionList')
class FoodOption {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? food_item_ID;
  int? seq;
  String? thaiName;
  String? englishName;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodChoiceList')
class FoodChoice {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? parentType;
  String? parentID;
  int? seq;
  String? thaiName;
  String? englishName;
  String? kitchenName;
  double? price;
  String? currency_ID;
  String? picture;
  String? isServeTable;
  String? isTakeAway;
  String? isDelivery;
  String? isActive;    
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
  @ignore
  List<FoodChoiceSize>? sizes;
}

@Collection(accessor: 'foodChoiceSizeList')
class FoodChoiceSize {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? food_choice_ID;
  String? food_size_ID;
  double? price;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
  @ignore
  String? name;
  @ignore
  String? priceText;
}

@Collection(accessor: 'shiftWorkList')
class ShiftWork {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  int? pos_ID;
  int? shop_user_ID;
  String? openedAt;
  String? closedAt;
  double? openedAmount;
  double? receivedAmount;
  double? paidAmount;
  double? closedAmount;
  double? droppedAmount;
  String? openedCash;
  String? closedCash;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'shiftWorkCountList')
class ShiftWorkCount {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? shift_work_ID;
  int? countNumber;
  String? closedCash;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'shiftWorkDropList')
class ShiftWorkDrop {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? shift_work_ID;
  int? shop_user_ID;
  double? droppedAmount;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'receiptList')
class Receipt {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? shift_work_ID;
  String? shop_customer_ID;
  String? code;
  DateTime? createdAt;
  double? sumAmount;
  double? serviceChargeAmount;
  int? discountPercent;
  double? discountAmount;
  double? vatAmount;
  double? totalAmount;
  double? paidAmount;
  String? status;
  String? paymentType;
  String? slipFileName;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'shopOpenTableList')
class ShopOpenTable {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? shop_table_ID;
  String? shop_customer_ID;
  String? receipt_ID;
  String? openAt;
  double? orderAmount;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodOrderList')
class FoodOrder {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? parentType;
  String? parentID;
  int? number;
  int? kitchen_ID;
  String? createdAt;
  String? serveType;
  double? orderAmount;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'foodOrderItemList')
class FoodOrderItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? food_order_ID;
  String? food_item_ID;
  String? food_size_ID;
  double? itemPrice;
  int? quantity;
  int? discountPercent;
  double? discountAmount;
  String? choiceIDList;
  String? description;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'paymentList')
class Payment {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? payment_channel_ID;
  double? feePercent;
  String? mode;
  String? isActive;
  String? lastUpdated;
  String? name;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'paymentValueList')
class PaymentValue {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  int? payment_ID;
  String? payment_parameter_ID;
  String? value;
  String? lastUpdated;
  String? name;
  String? type;
  String? localPicture;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'lastSyncList')
class LastSync {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? master;
  String? receipt;
  String? purchaseOrder; 
  String? stockCount;
}

@Collection(accessor: 'paymentTransactionList')
class PaymentTransaction {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  int? id;
  String? receipt_ID;
  String? reponseCode;
  String? slipFileName;
  String? verifyReason;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'merchandiseCategoryList')
class MerchandiseCategory {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? parentType;
  String? parentID;
  String? categoryName;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'merchandiseItemList')
class MerchandiseItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? barcode;
  String? sku;
  String? merchandise_category_ID;
  String? productName;
  double? price;
  String? unitName;
  String? picture;
  String? localPicture;
  String? tax;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  
  @ignore
  double? availableQuantity;
}

@Collection(accessor: 'merchandisePackList')
class MerchandisePack {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? barcode;
  String? sku;
  String? merchandise_item_ID;
  int? level;
  int? quantity;
  String? packName;
  double? price;
  String? picture;
  String? localPicture;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  
  @ignore
  double? availableQuantity;
}

@Collection(accessor: 'receiptItemList')
class ReceiptItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? receipt_ID;
  String? merchandise_item_ID;
  String? merchandise_pack_ID;
  double? itemPrice;
  double? unitCost;
  int? quantity;
  int? discountPercent;
  double? discountAmount;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'receiptItemStockList')
class ReceiptItemStock {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? receipt_item_ID;
  String? merchandise_stock_ID;
  double? quantity;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'merchandiseStockList')
class MerchandiseStock {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? storeType;
  int? storeID;
  String? stockType;
  String? stockID;
  double? currentQuantity;
  double? availableQuantity;
  double? unitCost;
  String? createdAt;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'transferStockList')
class TransferStock {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? byType;
  String? byID;
  String? transferType;
  String? from_merchandise_stock_ID;
  double? fromQuantity;
  String? to_merchandise_stock_ID;
  double? toQuantity;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'purchaseOrderList')
class PurchaseOrder {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? code;
  String? storeType;
  String? storeID;
  String? supplier_ID;
  String? supplierDocumentNumber;
  String? vatType;
  double? sumAmount;
  double? vatAmount;
  double? totalAmount;
  double? paidAmount;
  String? status;
  String? paymentType;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'purchaseOrderLogList')
class PurchaseOrderLog {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? purchase_order_ID;
  String? status;
  String? remark;
  int? shop_user_ID;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'purchaseOrderItemList')
class PurchaseOrderItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? purchase_order_ID;
  int? seq;
  String? stockType;
  String? stockID;
  double? orderQuantity;
  double? unitPrice;
  double? itemAmount;
  double? receivedQuantity;
  double? unitCost;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'supplierList')
class Supplier {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? shop_ID;
  String? thaiName;
  String? englishName;
  String? thaiAddress;
  String? englishAddress;
  String? sub_district_ID;
  String? contactInformation;
  String? pictureFileName;
  String? telephone;
  String? email;
  String? taxID;
  String? language;
  String? isActive;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'merchandisePurchaseList')
class MerchandisePurchase {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? merchandise_item_ID;
  String? storeType;
  int? storeID;
  String? supplier_ID;
  String? minimiumStockType;
  String? minimiumStockID;
  double? minimiumQuantity;
  String? orderStockType;
  String? orderStockID;
  double? orderQuantity;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
}

@Collection(accessor: 'stockCountList')
class StockCount {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? code;
  String? storeType;
  String? storeID;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'stockCountLogList')
class StockCountLog {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? stock_count_ID;
  String? status;
  String? remark;
  int? shop_user_ID;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'stockCountItemList')
class StockCountItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? stock_count_ID;
  int? seq;
  String? stockType;
  String? stockID;
  double? countQuantity;
  double? diffQuantity;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
  @ignore
  bool selected = true;
  double? currentQuantity;
  double? unitCost;
}


@Collection(accessor: 'stockAdjustList')
class StockAdjust {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? code;
  String? stock_count_ID;
  String? adjustType;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'stockAdjustLogList')
class StockAdjustLog {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? stock_adjust_ID;
  String? status;
  String? remark;
  int? shop_user_ID;
  String? lastUpdated;
  bool isDirty = false;
}

@Collection(accessor: 'stockAdjustItemList')
class StockAdjustItem {
  Id isarId = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  String? id;
  String? stock_adjust_ID;
  String? stock_count_item_ID;
  double? unitCost;
  double? adjustQuantity;
  double? currentQuantity;
  String? status;
  String? lastUpdated;
  bool isDirty = false;
}
