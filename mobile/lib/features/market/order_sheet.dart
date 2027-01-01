import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/formatters.dart';
import '../../core/json/decimal_x.dart';
import '../../core/realtime/ticker_store.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/amount_field.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import 'market_controller.dart';
import 'order_form.dart';
import 'order_repository.dart';
import 'order_target.dart';

/// 입력칸에 넣는 숫자. 가격은 1원 미만 코인도 있으므로 소수 8자리까지 그대로 적는다.
final NumberFormat _input = NumberFormat('#,##0.########', 'en_US');
final NumberFormat _quantity = NumberFormat('#,##0.00000000', 'en_US');

/// 코인 상세 위로 올라오는 주문 창.
Future<void> showOrderSheet(
  BuildContext context, {
  required OrderTarget target,
  required CoinEntry entry,
  required Side side,
  required ValueChanged<PlaceOrderResponse> onPlaced,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (context) => OrderSheet(
      target: target,
      entry: entry,
      initialSide: side,
      onPlaced: onPlaced,
    ),
  );
}

class OrderSheet extends ConsumerStatefulWidget {
  const OrderSheet({
    super.key,
    required this.target,
    required this.entry,
    required this.initialSide,
    required this.onPlaced,
  });

  final OrderTarget target;
  final CoinEntry entry;
  final Side initialSide;

  /// 체결 반영은 REST 재조회다(사양서 §4.4.8) — 주문 내역을 다시 읽게 한다.
  final ValueChanged<PlaceOrderResponse> onPlaced;

  @override
  ConsumerState<OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<OrderSheet> {
  final TextEditingController _priceInput = TextEditingController();
  final TextEditingController _quantityInput = TextEditingController();
  final TextEditingController _totalInput = TextEditingController();

  late OrderForm _form = OrderForm.empty(side: widget.initialSide);

  /// 멱등키. **재시도 시 같은 값을 재사용**해야 중복 주문이 생기지 않는다(사양서 §4.4.7).
  /// 성공한 뒤에만 새로 만든다.
  String _clientOrderId = const Uuid().v4();

  Decimal _availableBuy = Decimal.zero;
  Decimal _availableSell = Decimal.zero;
  late Decimal _restPrice = widget.entry.price.dec;

  bool _loading = true;
  bool _submitting = false;
  String? _availabilityError;
  String? _submitError;

  /// 방금 넣은 주문의 결과. 매수와 매도를 바꾸거나 다시 주문하면 지운다.
  PlaceOrderResponse? _placed;

  /// 프리필된 가격은 시세가 갱신되면 덮어쓰지만, 사용자가 만진 값은 그대로 둔다(웹 :253).
  bool _priceTouched = false;

  @override
  void initState() {
    super.initState();
    // 지정가 칸을 현재가로 미리 채운다(웹 :257-263). setState 없이 필드와 컨트롤러만 맞춘다.
    _form = _form.withPrice(_restPrice, _ctx);
    _sync(_priceInput, _amountText(_form.price));
    _loadAvailability();
  }

  @override
  void dispose() {
    _priceInput.dispose();
    _quantityInput.dispose();
    _totalInput.dispose();
    super.dispose();
  }

  /// 시장가 계산의 기준가. 티커는 Riverpod 그래프를 타지 않으므로 **행동 시점에 읽는다** —
  /// 구독하면 초당 수백 번 시트가 리빌드된다.
  Decimal get _currentPrice {
    final live = ref
        .read(tickerStoreProvider(widget.target.exchange.id))
        .quote(widget.entry.symbol)
        ?.price;
    if (live != null && live > 0) return live.dec;
    return _restPrice;
  }

  OrderContext get _ctx => OrderContext(
    exchange: widget.target.exchange,
    tickSize: widget.entry.coin.tickSize,
    currentPrice: _currentPrice,
    availableBuy: _availableBuy,
    availableSell: _availableSell,
  );

  /// BUY/SELL 을 **병렬 2회** 호출한다(사양서 §4.4.4). 실패하면 두 값을 0 으로 두고 알린다.
  Future<void> _loadAvailability() async {
    setState(() {
      _loading = true;
      _availabilityError = null;
    });
    final repository = ref.read(orderRepositoryProvider);
    try {
      final results = await Future.wait([
        for (final side in [Side.buy, Side.sell])
          repository.getAvailability(
            walletId: widget.target.walletId,
            exchangeCoinId: widget.target.exchangeCoinId,
            side: side,
          ),
      ]);
      if (!mounted) return;
      setState(() {
        _availableBuy = results[0].available.dec;
        _availableSell = results[1].available.dec;
        if (results[0].currentPrice > 0) _restPrice = results[0].currentPrice.dec;
        _loading = false;
      });
      // 시트를 열 때 시세가 없었다면 조회 응답의 현재가로 한 번 채운다(웹 :266-269).
      if (!_priceTouched) _apply(_form.withPrice(_currentPrice, _ctx));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _availableBuy = Decimal.zero;
        _availableSell = Decimal.zero;
        _availabilityError = error.userMessage;
        _loading = false;
      });
    }
  }

  void _apply(OrderForm next, {OrderField? edited}) {
    setState(() {
      _form = next;
      _submitError = null;
    });
    // 사용자가 손대고 있는 칸의 텍스트는 건드리지 않는다. 커서가 튄다.
    if (edited != OrderField.price) _sync(_priceInput, _amountText(next.price));
    if (edited != OrderField.quantity) {
      _sync(_quantityInput, _quantityText(next.quantity));
    }
    if (edited != OrderField.total) _sync(_totalInput, _amountText(next.total));
  }

  void _stepPrice(int direction, OrderContext ctx) {
    _priceTouched = true;
    _apply(_form.stepPrice(direction, ctx));
  }

  void _sync(TextEditingController controller, String text) {
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  String _amountText(Decimal value) =>
      value <= Decimal.zero ? '' : _input.format(value.toDouble());

  String _quantityText(Decimal value) =>
      value <= Decimal.zero ? '' : value.toString();

  /// 프리필된 가격은 세지 않는다 — 세면 창을 열자마자 "수량을 입력해 주세요." 가 붉게 뜬다.
  bool get _touched =>
      _priceTouched ||
      _form.quantity > Decimal.zero ||
      _form.total > Decimal.zero;

  void _reset() {
    _priceTouched = false;
    _apply(
      OrderForm.empty(
        side: _form.side,
        orderType: _form.orderType,
      ).withPrice(_currentPrice, _ctx),
    );
  }

  Future<void> _submit() async {
    final form = _form;
    if (_submitting || form.validate(_ctx) != null) return;

    setState(() {
      _submitting = true;
      _submitError = null;
      _placed = null;
    });
    try {
      final order = await ref
          .read(orderRepositoryProvider)
          .placeOrder(
            form.toRequest(
              target: widget.target,
              clientOrderId: _clientOrderId,
            ),
          );
      if (!mounted) return;
      _clientOrderId = const Uuid().v4();
      _reset();
      setState(() => _placed = order);
      widget.onPlaced(order);
      await _loadAvailability();
    } on ApiException catch (error) {
      // 키를 바꾸지 않는다. 같은 주문을 다시 눌렀을 때 서버가 중복을 걸러야 한다.
      if (mounted) setState(() => _submitError = error.userMessage);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctx = _ctx;
    final isBuy = _form.side == Side.buy;
    final invalid = _form.validate(ctx);
    final error =
        _submitError ?? _availabilityError ?? (_touched ? invalid : null);
    final media = MediaQuery.of(context);
    const gap = SizedBox(height: 9);

    final ratios = _Ratios(
      onSelected: _loading
          ? null
          : (ratio) => _apply(_form.applyRatio(ratio, _ctx)),
    );
    final total = AmountField(
      label: '총액',
      unit: ctx.baseCurrency,
      controller: _totalInput,
      onChanged: (text) => _apply(
        _form.withTotal(parseAmountInput(text), _ctx),
        edited: OrderField.total,
      ),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        20,
        18,
        media.viewInsets.bottom + math.max(18, media.padding.bottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(ctx),
          const SizedBox(height: 12),
          ExchangeSegment<Side>(
            height: 52,
            fontSize: 17,
            items: const [
              SegmentItem(Side.buy, '매수', tone: SegmentTone.primary),
              SegmentItem(Side.sell, '매도', tone: SegmentTone.destructive),
            ],
            value: _form.side,
            // 매수와 매도를 바꾸면 세 입력이 비므로 가격도 현재가로 다시 채운다.
            onChanged: (side) {
              _priceTouched = false;
              _placed = null;
              _apply(_form.withSide(side).withPrice(_currentPrice, _ctx));
            },
          ),
          gap,
          ExchangeSegment<OrderType>(
            items: const [
              SegmentItem(OrderType.limit, '지정가'),
              SegmentItem(OrderType.market, '시장가'),
            ],
            value: _form.orderType,
            onChanged: (type) => _apply(_form.withOrderType(type, _ctx)),
          ),
          gap,
          _available(ctx),
          gap,
          _priceField(ctx),
          gap,
          if (_form.showsQuantity) ...[
            AmountField(
              label: '수량',
              unit: widget.entry.symbol,
              controller: _quantityInput,
              onChanged: (text) => _apply(
                _form.withQuantity(parseAmountInput(text), _ctx),
                edited: OrderField.quantity,
              ),
            ),
            gap,
            ratios,
            if (_form.showsTotal) ...[gap, total],
          ] else ...[
            total,
            gap,
            ratios,
          ],
          gap,
          _notice(ctx),
          if (error != null) ...[
            gap,
            Text(
              error,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: context.tryptoColors.negative,
              ),
            ),
          ],
          if (_placed case final order?) ...[
            gap,
            _PlacedNotice(
              order: order,
              symbol: widget.entry.symbol,
              baseCurrency: ctx.baseCurrency,
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                flex: 10,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    textStyle: Theme.of(context).textTheme.titleMedium,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('닫기'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 22,
                child: FilledButton(
                  style: TryptoButtons.large(
                    isBuy ? null : TryptoButtons.destructive(context),
                  ),
                  onPressed: invalid == null && !_loading && !_submitting
                      ? _submit
                      : null,
                  child: Text(isBuy ? '매수' : '매도'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 티커가 있으면 실시간 현재가로, 없으면 조회 응답의 현재가로 그린다.
  Widget _livePrice(Widget Function(double price) builder) {
    final row = ref
        .watch(tickerStoreProvider(widget.target.exchange.id))
        .row(widget.entry.symbol);
    if (row == null) return builder(_restPrice.toDouble());
    return ValueListenableBuilder<CoinRowState>(
      valueListenable: row,
      builder: (context, state, child) =>
          builder(state.price > 0 ? state.price : _restPrice.toDouble()),
    );
  }

  Widget _title(OrderContext ctx) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.tryptoColors;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              widget.entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontSize: 18,
                letterSpacing: -0.36,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _livePrice(
            (price) => Text(
              '${price <= 0 ? '-' : formatPrice(price, ctx.baseCurrency)} '
              '${ctx.baseCurrency}',
              style: TryptoText.numeric(
                size: 15,
                color: colors.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _available(OrderContext ctx) {
    final colors = context.tryptoColors;
    final isBuy = _form.side == Side.buy;
    // 내림한 뒤에 포매터에 넣는다. 순서를 바꾸면 포매터가 반올림해 실잔고보다 커 보인다.
    final amount = isBuy
        ? _amountOf(_availableBuy.floor(scale: ctx.amountScale), ctx)
        : _quantity.format(
            _availableSell.floor(scale: kQuantityScale).toDouble(),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          Text(
            '주문 가능',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.mutedForeground),
          ),
          const Spacer(),
          Text.rich(
            TextSpan(
              text: _loading ? '-' : amount,
              children: [
                TextSpan(
                  text: ' ${isBuy ? ctx.baseCurrency : widget.entry.symbol}',
                  style: TryptoText.numeric(
                    size: 12,
                    color: colors.subtleForeground,
                  ),
                ),
              ],
            ),
            style: TryptoText.numeric(size: 15, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  String _amountOf(Decimal value, OrderContext ctx) => ctx.amountScale == 0
      ? formatGrouped(value.toDouble())
      : value.toDouble().toStringAsFixed(ctx.amountScale).replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+\.)'),
          (match) => '${match[1]},',
        );

  Widget _priceField(OrderContext ctx) {
    // 시장가는 가격을 고칠 수 없고 현재가를 보여 주기만 한다(사양서 §4.4.2).
    if (!_form.priceEditable) {
      return _livePrice(
        (price) => FixedField(
          label: '가격',
          value: price <= 0 ? '-' : _input.format(price),
          unit: '현재가',
        ),
      );
    }

    Widget stepButton(int direction, IconData icon, String tooltip) => Padding(
      padding: const EdgeInsets.only(left: 4),
      child: _StepButton(
        icon: icon,
        tooltip: tooltip,
        onPressed: ctx.priceSteps.isEmpty
            ? null
            : () => _stepPrice(direction, _ctx),
      ),
    );

    return AmountField(
      label: '가격',
      controller: _priceInput,
      onChanged: (text) {
        _priceTouched = true;
        _apply(
          _form.withPrice(parseAmountInput(text), _ctx),
          edited: OrderField.price,
        );
      },
      trailing: Padding(
        padding: const EdgeInsets.only(right: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            stepButton(-1, LucideIcons.minus, '가격 내리기'),
            stepButton(1, LucideIcons.plus, '가격 올리기'),
          ],
        ),
      ),
    );
  }

  /// 수수료율과 최소 주문 금액은 거래소별 실제 값이다.
  Widget _notice(OrderContext ctx) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w500,
      color: context.tryptoColors.mutedForeground,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          Text(
            '수수료 ${formatGrouped(ctx.exchange.feeRate * 100)}%',
            style: style,
          ),
          const Spacer(),
          Text(
            '최소 주문 ${formatGrouped(ctx.exchange.minOrderAmount)} '
            '${ctx.baseCurrency}',
            style: style,
          ),
        ],
      ),
    );
  }
}

/// 잔고의 몇 퍼센트를 쓸지 고르는 버튼.
class _Ratios extends StatelessWidget {
  const _Ratios({required this.onSelected});

  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    final style = TryptoButtons.secondary(context).copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    );

    return Row(
      children: [
        for (final ratio in kOrderRatios) ...[
          if (ratio != kOrderRatios.first) const SizedBox(width: 6),
          Expanded(
            child: FilledButton(
              style: style,
              onPressed: onSelected == null ? null : () => onSelected!(ratio),
              child: Text('$ratio%'),
            ),
          ),
        ],
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 16),
      style: IconButton.styleFrom(
        backgroundColor: colors.segment,
        foregroundColor: colors.link,
        disabledBackgroundColor: colors.segment.withValues(alpha: 0.4),
        disabledForegroundColor: colors.link.withValues(alpha: 0.4),
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(11)),
        ),
      ),
      onPressed: onPressed,
    );
  }
}

/// 방금 넣은 주문의 결과.
class _PlacedNotice extends StatelessWidget {
  const _PlacedNotice({
    required this.order,
    required this.symbol,
    required this.baseCurrency,
  });

  final PlaceOrderResponse order;
  final String symbol;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.tryptoColors;
    final isFilled = order.status == OrderStatus.filled;
    final price = order.filledPrice ?? order.price ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: BorderRadius.circular(TryptoRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${order.side == Side.buy ? '매수' : '매도'} 주문이 '
            '${isFilled ? '체결' : '등록'}되었습니다.',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onPrimarySoft,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${_input.format(order.quantity)} $symbol, '
            '${isFilled ? '체결가' : '지정가'} ${_input.format(price)} '
            '$baseCurrency',
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w500,
              color: colors.onPrimarySoft,
            ),
          ),
        ],
      ),
    );
  }
}
