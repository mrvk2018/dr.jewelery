import '../../../cart/domain/models/cart_item.dart';

List<Map<String, dynamic>> buildOrderDraftItemsSnapshot(
  List<CartItem> lineItems,
  String languageCode,
) {
  return lineItems.map((item) {
    final product = item.loadedProduct;
    final imageUrl = product.imageUrl ??
        (product.images.isNotEmpty ? product.images.first : null);
    final size = item.selectedSize ?? product.sizeText;
    return <String, dynamic>{
      'id': product.id,
      'sku': product.sku,
      'title': product.localizedName(languageCode),
      'image_url': imageUrl,
      'weight_grams': product.weightGrams,
      'size': size,
      'insert': product.insert,
      'metal': product.metal,
      'price_krw': product.salePrice,
    };
  }).toList();
}