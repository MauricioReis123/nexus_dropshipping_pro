import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../config/dropshipping_contracts.dart';
import 'backend_service.dart';

/// Modelo unificado de produto Dropshipping (espelho 1:1 do schema PHP/SQL).
class DropshippingProduct {
  final String id;
  final String supplierCode;
  final String avatarNome;
  final String title;
  final String imageUrl;
  final double costPrice;
  final double salePrice;
  final double taxDdpAmount;
  final bool taxDdpIncludedInSalePrice;
  final String currency;
  final double rating;
  final int ordersCount;
  final bool freeShipping;
  final double shippingFee;
  final double winningScore;
  final String skuId;
  final String description;
  final List<Map<String, dynamic>> skus;

  const DropshippingProduct({
    required this.id,
    required this.supplierCode,
    required this.avatarNome,
    required this.title,
    required this.imageUrl,
    required this.costPrice,
    required this.salePrice,
    this.taxDdpAmount = 0.0,
    this.taxDdpIncludedInSalePrice = true,
    this.currency = 'BRL',
    this.rating = 0.0,
    this.ordersCount = 0,
    this.freeShipping = false,
    this.shippingFee = 0.0,
    this.winningScore = 0.0,
    this.skuId = '',
    this.description = '',
    this.skus = const [],
  });

  String get compositeId =>
      DropshippingCoreService.createCompositeId(supplierCode, id, skuId);
}

class DropshippingCartItem {
  final DropshippingProduct product;
  final String selectedSkuId;
  final String selectedVariantLabel;
  int quantity;
  double shippingFee;

  DropshippingCartItem({
    required this.product,
    required this.selectedSkuId,
    this.selectedVariantLabel = 'Padrão',
    this.quantity = 1,
    this.shippingFee = 0.0,
  });

  double get unitPrice => product.salePrice;
  double get lineTotal => (unitPrice * quantity) + shippingFee;

  Map<String, dynamic> toJson() => {
        'supplier_code': product.supplierCode,
        'external_product_id': product.id,
        'external_sku_id': selectedSkuId,
        'title': product.title,
        'variant': selectedVariantLabel,
        'quantity': quantity,
        'unit_cost': product.costPrice,
        'unit_price': unitPrice,
        'shipping_fee': shippingFee,
        'image_url': product.imageUrl,
      };
}

/// Serviço Central Dropshipping — Espelho 1:1 de `NexusDropshippingPhp/services/dropshipping_core_service.php`.
class DropshippingCoreService extends ChangeNotifier {
  final OmniBackendService backend;

  final List<DropshippingCartItem> _cart = [];
  final Set<String> _favorites = {};
  final List<Map<String, dynamic>> _orders = [];

  String? _lastRtdbSyncError;

  DropshippingCoreService(this.backend);

  List<DropshippingCartItem> get cart => List.unmodifiable(_cart);
  Set<String> get favorites => Set.unmodifiable(_favorites);
  List<Map<String, dynamic>> get orders => List.unmodifiable(_orders);
  String? get lastRtdbSyncError => _lastRtdbSyncError;

  int get cartItemCount =>
      _cart.fold<int>(0, (sum, item) => sum + item.quantity);

  double get cartSubtotal =>
      _cart.fold<double>(0.0, (sum, item) => sum + (item.unitPrice * item.quantity));

  double get cartShippingTotal =>
      _cart.fold<double>(0.0, (sum, item) => sum + item.shippingFee);

  double get cartTaxDdpTotal =>
      _cart.fold<double>(0.0, (sum, item) => sum + (item.product.taxDdpAmount * item.quantity));

  double get cartTaxDdpPendingTotal => _cart.fold<double>(
        0.0,
        (sum, item) =>
            sum +
            (item.product.taxDdpIncludedInSalePrice
                ? 0.0
                : (item.product.taxDdpAmount * item.quantity)),
      );

  bool get allCartTaxesIncluded =>
      _cart.every((item) => item.product.taxDdpIncludedInSalePrice);

  double get cartGrandTotal =>
      cartSubtotal + cartShippingTotal + cartTaxDdpPendingTotal;

  static String createCompositeId(
    String supplierCode,
    String productId, [
    String skuId = '',
  ]) {
    final s = supplierCode.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9_]'), '');
    final p = productId.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '');
    final k = skuId.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '');
    return k.isNotEmpty ? '${s}_${p}_$k' : '${s}_$p';
  }

  /// Mesma fórmula DDP/Remessa Conforme de `DropshippingCoreService::calculateLandedPrice()` no PHP.
  static Map<String, double> calculateLandedPrice({
    required double costBase,
    double exchangeRate = 1.0,
    String countryCode = 'BR',
    double fixedFee = 0.60,
    double? customMarginPct,
    bool includeDdp = true,
    String roundingMode = 'dot90',
  }) {
    if (costBase <= 0) {
      return {
        'cost_converted': 0,
        'margin_pct': 0,
        'tax_ddp': 0,
        'fixed_fee': 0,
        'sale_price': 0,
        'estimated_profit': 0,
      };
    }
    final cost = costBase * math.max(0.01, exchangeRate);
    final marginPct = customMarginPct ??
        (cost < 30.0 ? 45.0 : (cost < 120.0 ? 35.0 : 28.0));
    final subtotal = cost * (1.0 + (marginPct / 100.0)) + fixedFee;
    double taxRate = 0.0;
    if (includeDdp) {
      final cc = countryCode.trim().toUpperCase();
      if (cc == 'BR') {
        taxRate = cost <= 280.0 ? 0.2048 : 0.44;
      } else if (const ['PT', 'ES', 'FR', 'DE', 'IT'].contains(cc)) {
        taxRate = 0.21;
      } else if (cc == 'US') {
        taxRate = 0.0;
      } else {
        taxRate = 0.12;
      }
    }
    final taxAmount = includeDdp ? subtotal * taxRate : 0.0;
    final rawSale = subtotal + taxAmount;
    double sale = rawSale;
    if (roundingMode == 'dot90') {
      sale = rawSale.floorToDouble() + 0.90;
      if (sale < rawSale) sale += 1.0;
    } else if (roundingMode == 'dot99') {
      sale = rawSale.floorToDouble() + 0.99;
      if (sale < rawSale) sale += 1.0;
    }
    return {
      'cost_converted': double.parse(cost.toStringAsFixed(2)),
      'margin_pct': double.parse(marginPct.toStringAsFixed(2)),
      'tax_ddp': double.parse(taxAmount.toStringAsFixed(2)),
      'fixed_fee': double.parse(fixedFee.toStringAsFixed(2)),
      'sale_price': double.parse(sale.toStringAsFixed(2)),
      'estimated_profit':
          double.parse((sale - cost - taxAmount - fixedFee).toStringAsFixed(2)),
    };
  }

  static double computeWinningScore({
    required double rating,
    required int orders,
    required bool freeShipping,
    required double marginPct,
  }) {
    final rScore = (rating / 5.0).clamp(0.0, 1.0) * 35.0;
    final oScore =
        ((math.log(math.max(1, orders)) / math.ln10) / 4.0).clamp(0.0, 1.0) *
            35.0;
    final sScore = freeShipping ? 15.0 : 5.0;
    final mScore = (marginPct / 50.0).clamp(0.0, 1.0) * 15.0;
    return double.parse(
      (rScore + oScore + sScore + mScore).clamp(0.0, 100.0).toStringAsFixed(1),
    );
  }

  void toggleFavorite(String compositeId) {
    if (_favorites.contains(compositeId)) {
      _favorites.remove(compositeId);
    } else {
      _favorites.add(compositeId);
    }
    notifyListeners();
  }

  Future<void> addToCart({
    required DropshippingProduct product,
    required String skuId,
    String variantLabel = 'Padrão',
    int quantity = 1,
    double? shippingFee,
    String userId = 'guest',
  }) async {
    final idx = _cart.indexWhere(
      (i) =>
          i.product.id == product.id &&
          i.product.supplierCode == product.supplierCode &&
          i.selectedSkuId == skuId,
    );
    if (idx >= 0) {
      _cart[idx].quantity += quantity;
      if (shippingFee != null && !product.freeShipping) {
        _cart[idx].shippingFee = shippingFee;
      }
    } else {
      _cart.add(
        DropshippingCartItem(
          product: product,
          selectedSkuId: skuId,
          selectedVariantLabel: variantLabel,
          quantity: quantity,
          shippingFee: product.freeShipping ? 0.0 : (shippingFee ?? product.shippingFee),
        ),
      );
    }
    notifyListeners();
    await _syncCartToRtdb(userId);
  }

  Future<void> updateCartQuantity(
    int index,
    int delta, {
    String userId = 'guest',
  }) async {
    if (index < 0 || index >= _cart.length) return;
    _cart[index].quantity += delta;
    if (_cart[index].quantity <= 0) {
      _cart.removeAt(index);
    }
    notifyListeners();
    await _syncCartToRtdb(userId);
  }

  Future<void> _syncCartToRtdb(String userId) async {
    try {
      final ok = await backend.patchFirebaseRtdb(
        DropshippingRtdbPaths.cart(userId),
        {
          'itens': _cart.map((e) => e.toJson()).toList(),
          'subtotal': cartSubtotal,
          'shipping_total': cartShippingTotal,
          'tax_ddp_total': cartTaxDdpTotal,
          'tax_ddp_included': allCartTaxesIncluded,
          'total': cartGrandTotal,
          'status': 'ativo',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      _lastRtdbSyncError = ok ? null : 'Falha ao sincronizar carrinho no RTDB.';
    } catch (e) {
      _lastRtdbSyncError = e.toString();
    }
  }

  Future<Map<String, dynamic>> refreskTokenAliexpress({
    bool force = true,
    String authCode = '',
    String refreshToken = '',
  }) {
    return backend.refreskTokenAliexpress(
      force: force,
      authCode: authCode,
      refreshToken: refreshToken,
    );
  }

  Future<Map<String, dynamic>> searchCatalog({
    required String query,
    String countryCode = 'BR',
    String supplierCode = 'all',
    String currency = 'BRL',
    String locale = 'pt_BR',
    bool freeShipping = false,
    bool live = false,
    int limit = 24,
    int offset = 0,
  }) {
    return backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.catalogSearch,
      arguments: {
        'query': query,
        'country_code': countryCode,
        'supplier_code': supplierCode,
        'currency': currency,
        'locale': locale,
        if (freeShipping) 'free_shipping': true,
        if (live) 'live': true,
        'limit': limit,
        'offset': offset,
      },
    );
  }

  Future<Map<String, dynamic>> importProduct(Map<String, dynamic> payload) {
    return backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.productImport,
      arguments: payload,
    );
  }

  Future<Map<String, dynamic>> createOrder({
    required String userId,
    required String paymentGateway,
    required Map<String, dynamic> shippingAddress,
    String buyerTaxId = '',
    String currency = 'BRL',
  }) async {
    final res = await backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.orderCreate,
      arguments: {
        'user_id': userId,
        'payment_gateway': paymentGateway,
        'currency': currency,
        'tax_ddp_amount': cartTaxDdpTotal,
        'tax_ddp_included': allCartTaxesIncluded,
        'shipping_address': shippingAddress,
        'buyer_tax_id': buyerTaxId,
        'items': _cart.map((e) => e.toJson()).toList(),
      },
    );
    if (res['success'] == true && res['data']?['order'] is Map) {
      _orders.insert(0, Map<String, dynamic>.from(res['data']['order'] as Map));
      _cart.clear();
      notifyListeners();
      await _syncCartToRtdb(userId);
    }
    return res;
  }

  Future<Map<String, dynamic>> listOrders({String userId = ''}) async {
    final res = await backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.orderList,
      arguments: {
        if (userId.trim().isNotEmpty) 'user_id': userId.trim(),
      },
    );
    final raw = res['data']?['orders'];
    if (res['success'] == true && raw is List) {
      _orders
        ..clear()
        ..addAll(raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
      notifyListeners();
    }
    return res;
  }

  Future<Map<String, dynamic>> syncTracking({
    required String orderCode,
    required String trackingCode,
    required String carrierName,
  }) {
    return backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.trackingSync,
      arguments: {
        'order_code': orderCode,
        'tracking_code': trackingCode,
        'carrier_name': carrierName,
      },
    );
  }

  Future<Map<String, dynamic>> submitDispute({
    required String orderCode,
    required String reasonCode,
    required String description,
  }) {
    return backend.dropshippingExecutar(
      targetMethod: DropshippingBackendMethods.disputeSubmit,
      arguments: {
        'order_code': orderCode,
        'reason_code': reasonCode,
        'description': description,
      },
    );
  }
}
