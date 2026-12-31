import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n.dart';
import '../live_data.dart';
import '../theme.dart';
import '../feel.dart';
import '../widgets.dart';
import '../zakat/zakat.dart';

/// Zakat calculator: cash, gold, silver, business goods and money owed
/// to the user, minus debts due now; nisab on gold (85 g) or silver
/// (595 g), owner's choice, with live spot prices on request; zakat at 2.5% when nisab is met. Works in any of the
/// currencies in [zakatCurrencies] — the user types amounts and metal
/// prices in that currency, so no exchange rates are involved. Inputs
/// are saved on every change ([ZakatStore]).
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

/// Turns typed text into a number: accepts Arabic-Indic and Persian
/// digits, and '.', ',' or '٫' as the decimal mark. Empty/invalid = 0.
double parseZakatNumber(String raw) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final e = eastern.indexOf(ch);
    final f = persian.indexOf(ch);
    if (e >= 0) {
      b.write(e);
    } else if (f >= 0) {
      b.write(f);
    } else if (ch == ',' || ch == '٫' || ch == '.') {
      b.write('.');
    } else if (RegExp(r'[0-9]').hasMatch(ch)) {
      b.write(ch);
    }
  }
  final v = double.tryParse(b.toString());
  return v == null || !v.isFinite || v < 0 ? 0 : v;
}

class _ZakatScreenState extends State<ZakatScreen> {
  ZakatInputs? _in;
  Timer? _saveTimer;
  bool _liveLoading = false;
  String? _liveStatus; // i18n key or formatted done text
  bool _liveFailed = false;

  final _cash = TextEditingController();
  final _gold = TextEditingController();
  final _silver = TextEditingController();
  final _business = TextEditingController();
  final _receivables = TextEditingController();
  final _debts = TextEditingController();
  final _goldPrice = TextEditingController();
  final _silverPrice = TextEditingController();

  @override
  void initState() {
    super.initState();
    ZakatStore.load().then((i) {
      if (!mounted) return;
      setState(() {
        _in = i;
        _fillAmounts();
        _fillPrices();
      });
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    final i = _in;
    if (i != null) ZakatStore.save(i);
    for (final c in [
      _cash,
      _gold,
      _silver,
      _business,
      _receivables,
      _debts,
      _goldPrice,
      _silverPrice,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _txt(double v) {
    if (v == 0) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toString();
  }

  void _fillAmounts() {
    final i = _in!;
    _cash.text = _txt(i.cash);
    _gold.text = _txt(i.goldGrams);
    _silver.text = _txt(i.silverGrams);
    _business.text = _txt(i.business);
    _receivables.text = _txt(i.receivables);
    _debts.text = _txt(i.debts);
  }

  void _fillPrices() {
    final i = _in!;
    _goldPrice.text = _txt(i.goldPrice);
    _silverPrice.text = _txt(i.silverPrice);
  }

  void _changed() {
    final i = _in;
    if (i == null) return;
    setState(() {
      i.cash = parseZakatNumber(_cash.text);
      i.goldGrams = parseZakatNumber(_gold.text);
      i.silverGrams = parseZakatNumber(_silver.text);
      i.business = parseZakatNumber(_business.text);
      i.receivables = parseZakatNumber(_receivables.text);
      i.debts = parseZakatNumber(_debts.text);
    });
    _saveSoon();
  }

  void _pricesChanged() {
    final i = _in;
    if (i == null) return;
    setState(
      () => i.setPrices(
        gold: parseZakatNumber(_goldPrice.text),
        silver: parseZakatNumber(_silverPrice.text),
      ),
    );
    _saveSoon();
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      final i = _in;
      if (i != null) ZakatStore.save(i);
    });
  }

  /// Live spot prices (2026-12-31): gold-api.com XAU/XAG converted
  /// with open.er-api.com rates into the chosen currency. Manual
  /// typing always overrides afterwards.
  Future<void> _fetchLivePrices() async {
    final i = _in;
    if (i == null || _liveLoading) return;
    setState(() {
      _liveLoading = true;
      _liveStatus = null;
      _liveFailed = false;
    });
    final prices = await LiveData.fetchMetalPrices();
    if (!mounted) return;
    if (prices == null) {
      setState(() {
        _liveLoading = false;
        _liveFailed = true;
        _liveStatus = tr('zakat_live_failed');
      });
      return;
    }
    final rate = i.cur.usdRate;
    setState(() {
      _liveLoading = false;
      i.setPrices(
        gold: _roundPrice(prices.goldPerGram(i.currency, rate)),
        silver: _roundPrice(prices.silverPerGram(i.currency, rate)),
      );
      _fillPrices();
      final d = prices.fetchedAt;
      _liveStatus = trf('zakat_live_done', {
        'date':
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      });
    });
    _saveSoon();
  }

  static double _roundPrice(double v) {
    if (v >= 1000) return v.roundToDouble();
    if (v >= 10) return (v * 10).roundToDouble() / 10;
    return (v * 1000).roundToDouble() / 1000;
  }

  void _resetPrices() {
    final i = _in;
    if (i == null) return;
    setState(() {
      i.prices.remove(i.currency);
      _fillPrices();
    });
    _saveSoon();
  }

  Future<void> _clearAll() async {
    final i = _in;
    if (i == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('zakat_clear_title')),
        content: Text(tr('zakat_clear_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('zakat_clear')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      i.cash = 0;
      i.goldGrams = 0;
      i.silverGrams = 0;
      i.business = 0;
      i.receivables = 0;
      i.debts = 0;
      _fillAmounts();
    });
    _saveSoon();
  }

  Future<void> _pickCurrency() async {
    final i = _in;
    if (i == null) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _CurrencyPicker(selected: i.currency),
    );
    if (picked == null || !mounted || picked == i.currency) return;
    setState(() {
      i.currency = picked;
      _fillPrices();
    });
    _saveSoon();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final i = _in;
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                QubaSpace.page,
                QubaSpace.md,
                QubaSpace.page,
                QubaSpace.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitleRow(title: tr('zakat'), subtitle: tr('zakat_subtitle')),
                  const SizedBox(height: QubaSpace.xl),
                  if (i == null)
                    const QubaSkeleton(count: 3)
                  else
                    ..._content(p, i),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(QubaPalette p, ZakatInputs i) {
    final c = i.cur;
    final r = ZakatResult.compute(i);
    return [
      _resultCard(p, i, r),
      const SizedBox(height: QubaSpace.xl),
      SectionLabel(tr('zakat_currency')),
      const SizedBox(height: QubaSpace.sm),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: _pickCurrency,
        child: Row(
          children: [
            _symbolBadge(p, c),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.code,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  Text(
                    tr(c.nameKey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ],
              ),
            ),
            Text(
              tr('zakat_change'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.accent,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: QubaSpace.xl),
      SectionLabel(tr('zakat_assets')),
      const SizedBox(height: QubaSpace.sm),
      GlassCard(
        child: Column(
          children: [
            _field(p, _cash, tr('zakat_cash'), c.symbol, _changed),
            _field(
              p,
              _gold,
              tr('zakat_gold_grams'),
              tr('zakat_grams'),
              _changed,
            ),
            _field(
              p,
              _silver,
              tr('zakat_silver_grams'),
              tr('zakat_grams'),
              _changed,
            ),
            _field(p, _business, tr('zakat_business'), c.symbol, _changed),
            _field(
              p,
              _receivables,
              tr('zakat_receivables'),
              c.symbol,
              _changed,
            ),
            _field(
              p,
              _debts,
              tr('zakat_debts'),
              c.symbol,
              _changed,
              help: tr('zakat_debts_help'),
              last: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: QubaSpace.xl),
      SectionLabel(tr('zakat_prices')),
      const SizedBox(height: QubaSpace.sm),
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              p,
              _goldPrice,
              tr('zakat_gold_price'),
              c.symbol,
              _pricesChanged,
            ),
            _field(
              p,
              _silverPrice,
              tr('zakat_silver_price'),
              c.symbol,
              _pricesChanged,
              last: true,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _liveLoading ? null : _fetchLivePrices,
              icon: _liveLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.trending_up_rounded, size: 18),
              label: Text(
                tr(_liveLoading ? 'zakat_live_loading' : 'zakat_live_prices'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_liveStatus != null) ...[
              const SizedBox(height: 8),
              Text(
                _liveStatus!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: _liveFailed ? p.gold : p.muted,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: i.pricesAreDefault ? p.gold : p.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(
                      i.pricesAreDefault
                          ? 'zakat_prices_estimate'
                          : 'zakat_prices_update',
                    ),
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                ),
              ],
            ),
            if (!i.pricesAreDefault)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _resetPrices,
                  child: Text(
                    tr('zakat_prices_reset'),
                    style: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: QubaSpace.xl),
      SectionLabel(tr('zakat_nisab_basis')),
      const SizedBox(height: QubaSpace.sm),
      GlassSegmentedControl<String>(
        segments: [
          GlassSegment(
            value: 'gold',
            label: trf('zakat_nisab_gold', {
              'g': formatAmount(ZakatRules.nisabGoldGrams, 0),
            }),
          ),
          GlassSegment(
            value: 'silver',
            label: trf('zakat_nisab_silver', {
              'g': formatAmount(ZakatRules.nisabSilverGrams, 0),
            }),
          ),
        ],
        selected: i.nisabBasis,
        onChanged: (v) {
          setState(() => i.nisabBasis = v);
          _saveSoon();
        },
      ),
      const SizedBox(height: 8),
      Text(
        tr('zakat_nisab_help'),
        style: TextStyle(fontSize: 12.5, color: p.muted),
      ),
      const SizedBox(height: QubaSpace.xl),
      Text(
        tr('zakat_disclaimer'),
        style: TextStyle(fontSize: 12.5, height: 1.4, color: p.muted),
      ),
      const SizedBox(height: QubaSpace.md),
      Center(
        child: TextButton.icon(
          onPressed: _clearAll,
          icon: Icon(Icons.restart_alt_rounded, color: p.muted),
          label: Text(
            tr('zakat_clear'),
            style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ];
  }

  Widget _symbolBadge(QubaPalette p, ZakatCurrency c) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.activeFill,
        border: Border.all(color: p.gold.withValues(alpha: 0.6)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            c.symbol,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.accent,
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    QubaPalette p,
    TextEditingController ctrl,
    String label,
    String unit,
    VoidCallback onChanged, {
    String? help,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          if (help != null)
            Text(help, style: TextStyle(fontSize: 12, color: p.muted)),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: last ? TextInputAction.done : TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫]')),
              LengthLimitingTextInputFormatter(16),
            ],
            textDirection: TextDirection.ltr,
            onChanged: (_) => onChanged(),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.6)),
              suffixText: unit,
              suffixStyle: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.muted,
              ),
              filled: true,
              fillColor: p.dark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white.withValues(alpha: 0.6),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(QubaRadius.sm),
                borderSide: BorderSide(color: p.cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(QubaRadius.sm),
                borderSide: BorderSide(color: p.gold, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(QubaPalette p, ZakatInputs i, ZakatResult r) {
    final c = i.cur;
    final met = r.meetsNisab;
    final pillColor = met ? p.emerald : p.muted;
    return GlassCard(
      tint: met ? p.emerald.withValues(alpha: p.dark ? 0.10 : 0.06) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('zakat_due'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.muted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: pillColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(QubaRadius.pill),
                  border: Border.all(color: pillColor.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      met
                          ? Icons.check_circle_rounded
                          : Icons.remove_circle_outline_rounded,
                      size: 15,
                      color: met ? p.accent : p.muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      tr(met ? 'zakat_nisab_met' : 'zakat_nisab_not_met'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: met ? p.accent : p.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              formatMoney(r.due, c),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: met ? p.accent : p.ink,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            met ? tr('zakat_due_help') : tr('zakat_not_due_help'),
            style: TextStyle(fontSize: 12.5, color: p.muted),
          ),
          Divider(height: 24, color: p.gold.withValues(alpha: 0.25)),
          _resultRow(
            p,
            tr('zakat_total_assets'),
            formatMoney(r.totalAssets, c),
          ),
          _resultRow(p, tr('zakat_minus_debts'), formatMoney(-r.debts, c)),
          _resultRow(
            p,
            tr('zakat_net_wealth'),
            formatMoney(r.netWealth, c),
            bold: true,
          ),
          _resultRow(
            p,
            trf('zakat_nisab_value', {
              'basis': tr(
                i.nisabBasis == 'gold' ? 'zakat_gold' : 'zakat_silver',
              ),
            }),
            formatMoney(r.nisab, c),
          ),
        ],
      ),
    );
  }

  Widget _resultRow(
    QubaPalette p,
    String label,
    String value, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: p.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Searchable currency list (code, symbol and translated name; the
/// English name is matched too, so "dollar" works in every language).
class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker({required this.selected});
  final String selected;

  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final q = _q.trim().toLowerCase();
    final list = zakatCurrencies.where((c) {
      if (q.isEmpty) return true;
      return c.code.toLowerCase().contains(q) ||
          tr(c.nameKey).toLowerCase().contains(q) ||
          QubaStrings.get('en', c.nameKey).toLowerCase().contains(q) ||
          c.symbol.toLowerCase() == q;
    }).toList();
    final h = MediaQuery.of(context).size.height;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: h * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('zakat_choose_currency'),
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 12),
              QubaSearchField(
                controller: _search,
                hint: tr('zakat_search_currency'),
                onChanged: (v) => setState(() => _q = v),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: EmptyState(
                            compact: true,
                            icon: Icons.search_off_rounded,
                            title: tr('zakat_no_currency'),
                            hint: tr('try_different_words'),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: p.gold.withValues(alpha: 0.18),
                        ),
                        itemBuilder: (context, idx) {
                          final c = list[idx];
                          final sel = c.code == widget.selected;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            leading: SizedBox(
                              width: 52,
                              child: Text(
                                c.code,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: sel ? p.accent : p.ink,
                                ),
                              ),
                            ),
                            title: Text(
                              tr(c.nameKey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  c.symbol,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: p.muted,
                                  ),
                                ),
                                if (sel) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: p.accent,
                                    size: 20,
                                  ),
                                ],
                              ],
                            ),
                            onTap: () => Navigator.pop(context, c.code),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
