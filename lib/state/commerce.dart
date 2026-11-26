import 'dart:async';
import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/models/plan.dart';

int couponDiscount(int priceInCents, Coupon? coupon) {
  if (coupon == null) return 0;
  final discount = coupon.type == 2
      ? (priceInCents * coupon.value / 100).round()
      : coupon.value;
  return discount.clamp(0, priceInCents);
}

int paymentFee(num totalInCents, Payment? method) {
  if (method == null) return 0;
  final percent = double.tryParse(method.handlingFeePercent ?? '0');
  if (percent == null || !percent.isFinite || percent < 0) {
    throw const OperationException(FailureKind.invalidInput);
  }
  return ((method.handlingFeeFixed ?? 0) + totalInCents * percent / 100)
      .round();
}

class CheckoutState {
  final Plan plan;
  final String period;
  final Coupon? coupon;
  final bool creating, applyingCoupon;
  const CheckoutState(
    this.plan,
    this.period, {
    this.coupon,
    this.creating = false,
    this.applyingCoupon = false,
  });
  List<PlanPriceItem> get prices {
    final limits = coupon?.limitPeriod;
    return plan.availablePrices
        .where(
          (item) =>
              limits == null ||
              limits.isEmpty ||
              limits.contains(item.periodKey),
        )
        .toList(growable: false);
  }

  int get subtotal => plan.getPrice(period) ?? 0;
  int get discount => couponDiscount(subtotal, coupon);
  int get total => subtotal - discount;
  CheckoutState copyWith({
    String? period,
    Coupon? coupon,
    bool? creating,
    bool? applyingCoupon,
  }) => CheckoutState(
    plan,
    period ?? this.period,
    coupon: coupon ?? this.coupon,
    creating: creating ?? this.creating,
    applyingCoupon: applyingCoupon ?? this.applyingCoupon,
  );
}

class CheckoutController extends StateController<CheckoutState> {
  final PlanService api;
  CheckoutController(this.api, Plan plan)
    : super(CheckoutState(plan, plan.firstAvailablePrice?.periodKey ?? ''));
  void selectPeriod(String period) {
    if (state.creating || state.applyingCoupon) {
      throw const OperationException(FailureKind.busy);
    }
    if (!state.prices.any((item) => item.periodKey == period)) {
      throw const OperationException(FailureKind.invalidPeriod);
    }
    state = state.copyWith(period: period);
  }

  Future<void> applyCoupon(
    String code, {
    bool allowPeriodSwitch = true,
  }) async {
    if (state.applyingCoupon || state.creating) {
      throw const OperationException(FailureKind.busy);
    }
    state = state.copyWith(applyingCoupon: true);
    try {
      final coupon = (await api.getDiscount(code.trim(), state.plan.id)).data;
      if (isDisposed) return;
      final candidate = state.copyWith(coupon: coupon);
      if (candidate.prices.isEmpty) {
        throw const OperationException(FailureKind.invalidPeriod);
      }
      final supportsCurrentPeriod = candidate.prices.any(
        (item) => item.periodKey == state.period,
      );
      if (!supportsCurrentPeriod && !allowPeriodSwitch) {
        throw const OperationException(FailureKind.invalidPeriod);
      }
      final period = supportsCurrentPeriod
          ? state.period
          : candidate.prices.first.periodKey;
      state = candidate.copyWith(period: period);
    } finally {
      state = state.copyWith(applyingCoupon: false);
    }
  }

  Future<String> submit() async {
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if (state.creating || state.applyingCoupon) {
      throw const OperationException(FailureKind.busy);
    }
    if (state.prices.isEmpty ||
        !state.prices.any((p) => p.periodKey == state.period)) {
      throw const OperationException(FailureKind.invalidPeriod);
    }
    state = state.copyWith(creating: true);
    try {
      return (await api.createOrder(
        state.plan.id,
        state.period,
        state.coupon?.code ?? '',
      )).data;
    } finally {
      state = state.copyWith(creating: false);
    }
  }
}

class OrderListController extends ResourceController<List<Order>> {
  final OrderService api;
  OrderListController(this.api)
    : super(() async => List.unmodifiable((await api.getOrderList()).data));
  List<Order> search(String query) => (state.data ?? const <Order>[])
      .where((order) => order.tradeNo.contains(query))
      .toList(growable: false);
  Future<void> cancel(String tradeNo) => perform(() async {
    await api.cancelOrder(tradeNo);
    await refreshAfterAction();
  });
}

class PaymentState {
  final Order? order;
  final List<Payment> methods;
  final Payment? selected;
  final bool loading, submitting;
  final Object? error;
  PaymentState({
    this.order,
    List<Payment> methods = const [],
    this.selected,
    this.loading = false,
    this.submitting = false,
    this.error,
  }) : methods = List.unmodifiable(methods);
  int get feeInCents => paymentFee(order?.totalAmount ?? 0, selected);
  bool get canPay =>
      order?.isPending == true && selected != null && !loading && !submitting;
  PaymentState copyWith({
    Order? order,
    List<Payment>? methods,
    Payment? selected,
    bool clearSelection = false,
    bool? loading,
    bool? submitting,
    Object? error,
  }) => PaymentState(
    order: order ?? this.order,
    methods: methods ?? this.methods,
    selected: clearSelection ? null : selected ?? this.selected,
    loading: loading ?? this.loading,
    submitting: submitting ?? this.submitting,
    error: error,
  );
}

class PaymentController extends StateController<PaymentState> {
  final OrderService api;
  final String tradeNo;
  final Duration interval;
  Timer? _timer;
  Future<void>? _refresh, _initialization;
  bool _polling = false;
  int _pollGeneration = 0;
  PaymentController(
    this.api,
    this.tradeNo, {
    this.interval = const Duration(seconds: 3),
  }) : super(PaymentState());
  Future<void> initialize() => _initialization ??= _initialize().whenComplete(
    () => _initialization = null,
  );
  Future<void> _initialize() async {
    if (isDisposed) {
      return;
    }
    _polling = false;
    final generation = ++_pollGeneration;
    _timer?.cancel();
    state = state.copyWith(loading: true);
    try {
      await Future.wait([
        refreshOrder(),
        (() async {
          final methods = (await api.getPaymentMethod()).data;
          if (isDisposed) return;
          final selected = methods.isEmpty
              ? null
              : methods.firstWhere(
                  (method) => method.id == state.selected?.id,
                  orElse: () => methods.first,
                );
          paymentFee(state.order?.totalAmount ?? 0, selected);
          state = state.copyWith(
            methods: methods,
            selected: selected,
            clearSelection: selected == null,
          );
        })(),
      ]);
      if (state.methods.isEmpty && state.order?.isPending == true) {
        throw const OperationException(FailureKind.noPaymentMethods);
      }
    } catch (error) {
      state = state.copyWith(error: error);
    } finally {
      state = state.copyWith(loading: false, error: state.error);
    }
    if (!isDisposed) {
      _polling = true;
      _schedule(generation);
    }
  }

  void _schedule(int generation) {
    if (isDisposed ||
        generation != _pollGeneration ||
        !_polling ||
        state.order != null && !state.order!.isPending) {
      return;
    }
    _timer = Timer(interval, () async {
      try {
        await refreshOrder();
      } catch (_) {
        /* State carries the error. */
      }
      _schedule(generation);
    });
  }

  Future<void> refreshOrder() =>
      _refresh ??= _loadOrder().whenComplete(() => _refresh = null);
  Future<void> _loadOrder() async {
    try {
      final order = (await api.getOrderDetail(tradeNo)).data;
      state = state.copyWith(
        order: order,
        error: !state.loading && order.isPending && state.methods.isEmpty
            ? const OperationException(FailureKind.noPaymentMethods)
            : null,
      );
      if (!order.isPending) _timer?.cancel();
    } catch (error) {
      state = state.copyWith(error: error);
      rethrow;
    }
  }

  void selectMethod(Payment method) {
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if (state.submitting) throw const OperationException(FailureKind.busy);
    if (!state.methods.any((item) => item.id == method.id)) {
      throw const OperationException(FailureKind.invalidInput);
    }
    final selected = state.methods.firstWhere((item) => item.id == method.id);
    paymentFee(state.order?.totalAmount ?? 0, selected);
    state = state.copyWith(selected: selected);
  }

  Future<Uri?> checkout() async {
    if (isDisposed) {
      throw const OperationException(FailureKind.cancelled);
    }
    if (!state.canPay) {
      throw OperationException(
        state.selected == null
            ? FailureKind.noPaymentMethods
            : FailureKind.busy,
      );
    }
    state = state.copyWith(submitting: true);
    try {
      final result = await api.checkOrder(tradeNo, state.selected!.id);
      return result.data is String ? Uri.tryParse(result.data as String) : null;
    } finally {
      state = state.copyWith(submitting: false);
    }
  }

  @override
  void dispose() {
    _polling = false;
    _pollGeneration++;
    _timer?.cancel();
    super.dispose();
  }
}

final catalogControllerProvider =
    ChangeNotifierProvider.autoDispose<ResourceController<List<Plan>>>((ref) {
      ref.watch(sessionEpochProvider);
      final api = ref.read(planServiceProvider);
      return ResourceController(
        () async => List.unmodifiable((await api.getPlans()).data),
      );
    });
final checkoutControllerProvider = ChangeNotifierProvider.autoDispose
    .family<CheckoutController, Plan>((ref, plan) {
      ref.watch(sessionEpochProvider);
      return CheckoutController(ref.read(planServiceProvider), plan);
    });
final orderListControllerProvider =
    ChangeNotifierProvider.autoDispose<OrderListController>((ref) {
      ref.watch(sessionEpochProvider);
      return OrderListController(ref.read(orderServiceProvider));
    });
final paymentControllerProvider = ChangeNotifierProvider.autoDispose
    .family<PaymentController, String>((ref, tradeNo) {
      ref.watch(sessionEpochProvider);
      return PaymentController(ref.read(orderServiceProvider), tradeNo);
    });
final orderDetailControllerProvider = ChangeNotifierProvider.autoDispose
    .family<ResourceController<Order>, String>((ref, tradeNo) {
      ref.watch(sessionEpochProvider);
      final api = ref.read(orderServiceProvider);
      return ResourceController(
        () async => (await api.getOrderDetail(tradeNo)).data,
      );
    });
