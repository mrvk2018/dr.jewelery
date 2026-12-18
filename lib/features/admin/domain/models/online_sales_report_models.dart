class OnlineSalesReportSellerRow {
  const OnlineSalesReportSellerRow({
    required this.sellerCode,
    required this.sellerName,
    required this.itemsCount,
    required this.totalKrw,
    required this.goldWeightGrams,
    required this.goldAmountKrw,
    required this.goldCount,
    required this.silverWeightGrams,
    required this.silverAmountKrw,
    required this.silverCount,
  });

  final String sellerCode;
  final String sellerName;
  final int itemsCount;
  final int totalKrw;
  final double goldWeightGrams;
  final int goldAmountKrw;
  final int goldCount;
  final double silverWeightGrams;
  final int silverAmountKrw;
  final int silverCount;

  factory OnlineSalesReportSellerRow.fromJson(Map<String, dynamic> json) {
    return OnlineSalesReportSellerRow(
      sellerCode: json['seller_code']?.toString() ?? '',
      sellerName: json['seller_name']?.toString() ?? '',
      itemsCount: _int(json['items_count']),
      totalKrw: _int(json['total_krw']),
      goldWeightGrams: _double(json['gold_weight_grams']),
      goldAmountKrw: _int(json['gold_amount_krw']),
      goldCount: _int(json['gold_count']),
      silverWeightGrams: _double(json['silver_weight_grams']),
      silverAmountKrw: _int(json['silver_amount_krw']),
      silverCount: _int(json['silver_count']),
    );
  }
}

class OnlineSalesReportSummary {
  const OnlineSalesReportSummary({
    required this.totalKrw,
    required this.totalCount,
    required this.goldWeightGrams,
    required this.goldAmountKrw,
    required this.goldCount,
    required this.silverWeightGrams,
    required this.silverAmountKrw,
    required this.silverCount,
    required this.bySellers,
  });

  final int totalKrw;
  final int totalCount;
  final double goldWeightGrams;
  final int goldAmountKrw;
  final int goldCount;
  final double silverWeightGrams;
  final int silverAmountKrw;
  final int silverCount;
  final List<OnlineSalesReportSellerRow> bySellers;

  static const empty = OnlineSalesReportSummary(
    totalKrw: 0,
    totalCount: 0,
    goldWeightGrams: 0,
    goldAmountKrw: 0,
    goldCount: 0,
    silverWeightGrams: 0,
    silverAmountKrw: 0,
    silverCount: 0,
    bySellers: [],
  );

  factory OnlineSalesReportSummary.fromJson(Map<String, dynamic> json) {
    final sellersRaw = json['by_sellers'];
    final sellers = <OnlineSalesReportSellerRow>[];
    if (sellersRaw is List) {
      for (final item in sellersRaw) {
        if (item is Map) {
          sellers.add(
            OnlineSalesReportSellerRow.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }
    return OnlineSalesReportSummary(
      totalKrw: _int(json['total_krw']),
      totalCount: _int(json['total_count']),
      goldWeightGrams: _double(json['gold_weight_grams']),
      goldAmountKrw: _int(json['gold_amount_krw']),
      goldCount: _int(json['gold_count']),
      silverWeightGrams: _double(json['silver_weight_grams']),
      silverAmountKrw: _int(json['silver_amount_krw']),
      silverCount: _int(json['silver_count']),
      bySellers: sellers,
    );
  }
}

class OnlineSalesReportLine {
  const OnlineSalesReportLine({
    required this.saleId,
    this.productId,
    this.orderId,
    required this.sku,
    this.productName,
    this.metalCategory,
    this.weightGrams,
    required this.priceKrw,
    this.soldAt,
    this.sellerCode,
    this.sellerName,
    this.imageUrl,
    this.isReturned = false,
  });

  final String saleId;
  final String? productId;
  final String? orderId;
  final String sku;
  final String? productName;
  final String? metalCategory;
  final double? weightGrams;
  final int priceKrw;
  final DateTime? soldAt;
  final String? sellerCode;
  final String? sellerName;
  final String? imageUrl;
  final bool isReturned;

  factory OnlineSalesReportLine.fromRpc(Map<String, dynamic> row) {
    DateTime? sold;
    final soldRaw = row['sold_at'];
    if (soldRaw != null) {
      sold = DateTime.tryParse(soldRaw.toString())?.toUtc();
    }
    final weight = row['weight_grams'];
    return OnlineSalesReportLine(
      saleId: row['sale_id']?.toString() ?? '',
      productId: row['product_id']?.toString(),
      orderId: row['order_id']?.toString(),
      sku: row['sku']?.toString() ?? '',
      productName: row['product_name']?.toString(),
      metalCategory: row['metal_category']?.toString(),
      weightGrams: weight is num ? weight.toDouble() : double.tryParse('$weight'),
      priceKrw: _int(row['price_krw']),
      soldAt: sold,
      sellerCode: row['seller_code']?.toString(),
      sellerName: row['seller_name']?.toString(),
      imageUrl: row['image_url']?.toString(),
      isReturned: row['is_returned'] == true,
    );
  }
}

int _int(Object? v) {
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

double _double(Object? v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}