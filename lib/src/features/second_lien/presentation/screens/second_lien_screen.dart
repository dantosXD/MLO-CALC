import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/utils/formatters.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/share/presentation/widgets/share_calculator_link_action.dart';

import '../../domain/services/second_lien_calculator.dart';

class SecondLienScreen extends StatefulWidget {
  const SecondLienScreen({super.key, this.initialLinkData});

  final Map<String, dynamic>? initialLinkData;

  @override
  State<SecondLienScreen> createState() => _SecondLienScreenState();
}

class _SecondLienScreenState extends State<SecondLienScreen>
    with SingleTickerProviderStateMixin {
  static const Map<String, String> _piggybackDefaults = {
    'sl_first_ltv': '80',
    'sl_second_ltv': '10',
    'sl_term': '30',
  };
  static const List<String> _piggybackKeys = [
    'sl_price',
    'sl_first_ltv',
    'sl_second_ltv',
    'sl_first_rate',
    'sl_second_rate',
    'sl_term',
    'sl_second_term',
    'sl_mi',
  ];
  static const Map<String, String> _helocDefaults = {'hl_cltv': '85'};
  static const List<String> _helocKeys = [
    'hl_value',
    'hl_first',
    'hl_cltv',
    'hl_draw',
    'hl_rate',
    'hl_repay',
  ];

  late final TabController _tabController;
  late final Map<String, TextEditingController> _piggybackControllers = {
    for (final k in _piggybackKeys)
      k: TextEditingController(text: _piggybackDefaults[k] ?? ''),
  };
  late final Map<String, TextEditingController> _helocControllers = {
    for (final k in _helocKeys)
      k: TextEditingController(text: _helocDefaults[k] ?? ''),
  };

  @override
  void initState() {
    super.initState();
    final link = widget.initialLinkData;
    final rawTab = link?['tab'];
    final initialTab = rawTab is num
        ? rawTab.round().clamp(0, 1)
        : rawTab is String
        ? (int.tryParse(rawTab) ?? 0).clamp(0, 1)
        : 0;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialTab,
    );

    if (link != null && link.isNotEmpty) {
      for (final entry in _piggybackControllers.entries) {
        final raw = link[entry.key];
        if (raw is String) {
          entry.value.text = raw;
        } else if (raw is num && raw.isFinite) {
          entry.value.text = raw.toString();
        }
      }
      for (final entry in _helocControllers.entries) {
        final raw = link[entry.key];
        if (raw is String) {
          entry.value.text = raw;
        } else if (raw is num && raw.isFinite) {
          entry.value.text = raw.toString();
        }
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in _piggybackControllers.values) {
      c.dispose();
    }
    for (final c in _helocControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _toLinkData() => <String, dynamic>{
    'tab': _tabController.index,
    for (final entry in _piggybackControllers.entries)
      if (entry.value.text.trim().isNotEmpty)
        entry.key: entry.value.text.trim(),
    for (final entry in _helocControllers.entries)
      if (entry.value.text.trim().isNotEmpty)
        entry.key: entry.value.text.trim(),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Second Lien'),
      actions: [
        ShareCalculatorLinkIconButton(
          onPressed: () => copyAndShareCalculatorLink(
            context,
            payload: SharedCalculatorPayload(
              kind: SharedCalculatorKind.secondLien,
              data: _toLinkData(),
            ),
            summaryItems: [_tabController.index == 0 ? 'Piggyback' : 'HELOC'],
          ),
        ),
      ],
      bottom: TabBar(
        controller: _tabController,
        tabs: const [
          Tab(text: 'Piggyback'),
          Tab(text: 'HELOC'),
        ],
      ),
    ),
    body: TabBarView(
      controller: _tabController,
      children: [
        _PiggybackTab(controllers: _piggybackControllers),
        _HelocTab(controllers: _helocControllers),
      ],
    ),
  );
}

mixin _Fields<T extends StatefulWidget> on State<T> {
  Map<String, TextEditingController> get controllers;

  double? v(String k) => double.tryParse(controllers[k]!.text);

  Widget field(String k, String label) => SizedBox(
    width: 160,
    child: TextField(
      key: Key(k),
      controller: controllers[k],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
    ),
  );
}

class _PiggybackTab extends StatefulWidget {
  const _PiggybackTab({required this.controllers});

  final Map<String, TextEditingController> controllers;

  @override
  State<_PiggybackTab> createState() => _PiggybackTabState();
}

class _PiggybackTabState extends State<_PiggybackTab>
    with _Fields, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Map<String, TextEditingController> get controllers => widget.controllers;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final price = v('sl_price');
    final f = v('sl_first_ltv');
    final s = v('sl_second_ltv');
    final fr = v('sl_first_rate');
    final sr = v('sl_second_rate');
    final t = v('sl_term');
    final st = v('sl_second_term');
    final mi = v('sl_mi') ?? 0;
    final ok =
        [price, f, s, fr, sr, t, st].every((x) => x != null && x > 0) &&
        mi >= 0;
    final r = ok
        ? const SecondLienCalculator().piggyback(
            price: price!,
            firstLtv: f!,
            secondLtv: s!,
            firstRate: fr!,
            secondRate: sr!,
            termYears: t!,
            secondTermYears: st!,
            singleLoanMiAnnualPercent: mi,
          )
        : null;
    final diff = r?.monthlyDifference;
    final note = diff == null || !diff.isFinite
        ? ''
        : diff >= 0
        ? ' (piggyback cheaper)'
        : ' (single loan cheaper)';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            field('sl_price', 'Price'),
            field('sl_first_ltv', 'First LTV %'),
            field('sl_second_ltv', 'Second LTV %'),
            field('sl_first_rate', 'First Rate %'),
            field('sl_second_rate', 'Second Rate %'),
            field('sl_term', 'Term (yrs)'),
            field('sl_second_term', 'Second Term (yrs)'),
            field('sl_mi', 'Single-loan MI %/yr'),
          ],
        ),
        const SizedBox(height: 16),
        Text('First loan: ${formatMoneyOrDash(r?.firstLoan)}'),
        Text('Second loan: ${formatMoneyOrDash(r?.secondLoan)}'),
        Text('First payment: ${formatMoneyOrDash(r?.firstPayment)}'),
        Text('Second payment: ${formatMoneyOrDash(r?.secondPayment)}'),
        Text('Combined payment: ${formatMoneyOrDash(r?.combinedPayment)}'),
        Text(
          'Single loan + MI payment: ${formatMoneyOrDash(r?.singleLoanPaymentWithMi)}',
        ),
        Text('Monthly difference: ${formatMoneyOrDash(diff)}$note'),
      ],
    );
  }
}

class _HelocTab extends StatefulWidget {
  const _HelocTab({required this.controllers});

  final Map<String, TextEditingController> controllers;

  @override
  State<_HelocTab> createState() => _HelocTabState();
}

class _HelocTabState extends State<_HelocTab>
    with _Fields, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Map<String, TextEditingController> get controllers => widget.controllers;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final value = v('hl_value');
    final first = v('hl_first');
    final cltv = v('hl_cltv');
    final draw = v('hl_draw');
    final rate = v('hl_rate');
    final repay = v('hl_repay');
    final ok =
        value != null &&
        first != null &&
        cltv != null &&
        draw != null &&
        rate != null &&
        repay != null &&
        value > 0 &&
        first >= 0 &&
        cltv > 0 &&
        draw >= 0 &&
        rate > 0 &&
        repay > 0;
    final r = ok
        ? const SecondLienCalculator().heloc(
            homeValue: value,
            firstBalance: first,
            maxCltv: cltv,
            drawAmount: draw,
            rate: rate,
            repayYears: repay,
          )
        : null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            field('hl_value', 'Home Value'),
            field('hl_first', 'First Balance'),
            field('hl_cltv', 'Max CLTV %'),
            field('hl_draw', 'Draw Amount'),
            field('hl_rate', 'Rate %'),
            field('hl_repay', 'Repay (yrs)'),
          ],
        ),
        const SizedBox(height: 16),
        Text('Max line: ${formatMoneyOrDash(r?.maxLine)}'),
        Text('CLTV: ${formatPercentOrDash(r?.cltv)}'),
        Text(
          'Interest-only payment: ${formatMoneyOrDash(r?.interestOnlyPayment)}',
        ),
        Text(
          'Fully amortizing payment: ${formatMoneyOrDash(r?.fullyAmortizingPayment)}',
        ),
        if (r != null && draw! > r.maxLine)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Draw exceeds available line',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
