// ในไฟล์ main.dart หรือสร้างไฟล์ใหม่ชื่อ env_config.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  final String appTitle;
  final String apiUrl;
  final String foodUrl;
  final String apiToken;
  final bool isFileExists; // สถานะการมีอยู่ของไฟล์ store.json
  final String? shop_ID;
  final String? ShopName;
  final String? TaxID;
  final String? shop_branch_ID;
  final String? service_module_ID;
  final String? shop_branch_service_ID;
  final String? IntervalType;
  final String? BranchName;
  final String? Address;
  final String? Telephone;
  final bool? isActive;
  final String? language;
  final String? printerMacAddress;
  final bool? isKitchen;
  final String? CashierID;
  final String? CashierRole;
  final String? UserID;
  final String? UserRole;
  final String? ReceiptPrinterModel;
  final String? ReceiptConnectType;
  final String? ReceiptPrinterAddress;
  final String? KitchenPrinterModel;
  final String? KitchenConnectType;
  final String? KitchenPrinterAddress;
  final String? ExpireDate;
  final String? LastUpdated;
  final String? PosID;
  final String? FoodMenuView;
  final bool? isExpired;

  EnvConfig({
    required this.appTitle,
    required this.apiUrl,
    required this.foodUrl,
    required this.apiToken,
    required this.isFileExists,
    this.shop_ID,
    this.ShopName,
    this.TaxID,
    this.shop_branch_ID,
    this.service_module_ID,
    this.shop_branch_service_ID,
    this.IntervalType,
    this.BranchName,
    this.Address,
    this.Telephone,
    this.isActive,
    this.language,
    this.printerMacAddress,
    this.isKitchen,
    this.CashierID,
    this.CashierRole,
    this.UserID,
    this.UserRole,
    this.ReceiptPrinterModel,
    this.ReceiptConnectType,
    this.ReceiptPrinterAddress,
    this.KitchenPrinterModel,
    this.KitchenConnectType,
    this.KitchenPrinterAddress,
    this.ExpireDate,
    this.LastUpdated,
    this.PosID,
    this.FoodMenuView,
    this.isExpired,
  });

  // 💡 สร้างเมธอด .copyWith() สำหรับการสร้าง config ตัวใหม่ที่มีการเปลี่ยนแปลงบางส่วน
  EnvConfig copyWith({
    String? shop_ID,
    String? ShopName,
    String? TaxID,
    String? shop_branch_ID,
    String? service_module_ID,
    String? shop_branch_service_ID,
    String? IntervalType,
    String? BranchName,
    String? Address,
    String? Telephone,
    bool? isActive,
    String? language,
    String? printerMacAddress,
    bool? isKitchen,
    String? CashierID,
    String? CashierRole,
    String? UserID,
    String? UserRole,
    String? ReceiptPrinterModel,
    String? ReceiptConnectType,
    String? ReceiptPrinterAddress,
    String? KitchenPrinterModel,
    String? KitchenConnectType,
    String? KitchenPrinterAddress,
    String? ExpireDate,
    String? LastUpdated,
    String? PosID,
    String? FoodMenuView,
    bool? isExpired,
  }) {
    return EnvConfig(
      appTitle: appTitle,
      apiUrl: apiUrl,
      foodUrl: foodUrl,
      apiToken: apiToken,
      isFileExists: isFileExists,
      shop_ID: shop_ID ?? this.shop_ID,
      ShopName: ShopName ?? this.ShopName,
      TaxID: TaxID ?? this.TaxID,
      shop_branch_ID: shop_branch_ID ?? this.shop_branch_ID,
      service_module_ID: service_module_ID ?? this.service_module_ID,
      shop_branch_service_ID:
          shop_branch_service_ID ?? this.shop_branch_service_ID,
      IntervalType: IntervalType ?? this.IntervalType,
      BranchName: BranchName ?? this.BranchName,
      Address: Address ?? this.Address,
      Telephone: Telephone ?? this.Telephone,
      isActive: isActive ?? this.isActive,
      language: language ?? this.language,
      printerMacAddress: printerMacAddress ?? this.printerMacAddress,
      isKitchen: isKitchen ?? this.isKitchen,
      CashierID: CashierID ?? this.CashierID,
      CashierRole: CashierRole ?? this.CashierRole,
      UserID: UserID ?? this.UserID,
      UserRole: UserRole ?? this.UserRole,
      ReceiptPrinterModel: ReceiptPrinterModel ?? this.ReceiptPrinterModel,
      ReceiptConnectType: ReceiptConnectType ?? this.ReceiptConnectType,
      ReceiptPrinterAddress:
          ReceiptPrinterAddress ?? this.ReceiptPrinterAddress,
      KitchenPrinterModel: KitchenPrinterModel ?? this.KitchenPrinterModel,
      KitchenConnectType: KitchenConnectType ?? this.KitchenConnectType,
      KitchenPrinterAddress:
          KitchenPrinterAddress ?? this.KitchenPrinterAddress,
      ExpireDate: ExpireDate ?? this.ExpireDate,
      LastUpdated: LastUpdated ?? this.LastUpdated,
      PosID: PosID ?? this.PosID,
      FoodMenuView: FoodMenuView ?? this.FoodMenuView,
      isExpired: isExpired ?? this.isExpired,
    );
  }

  // สร้าง factory method สำหรับโหลดและรวมข้อมูลทั้งหมด
  static Future<EnvConfig> load(bool fileExists) async {
    // โหลด Env (ถ้ายังไม่ได้โหลด)
    await dotenv.load(fileName: ".env");

    return EnvConfig(
      appTitle: dotenv.env['APP_TITLE'] ?? 'MeOrder PPos',
      apiUrl: dotenv.env['API_URL'] ?? '',
      foodUrl: dotenv.env['FOOD_URL'] ?? '',
      apiToken: dotenv.env['API_TOKEN'] ?? '',
      isFileExists: fileExists,
    );
  }
}
