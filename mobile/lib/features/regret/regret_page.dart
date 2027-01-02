import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/router/guard.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/mypage_button.dart';
import '../../core/widgets/notice_card.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/enums.dart';
import '../round/round_controller.dart';
import 'me_vs_me_card.dart';
import 'regret_chart.dart';
import 'regret_hero_card.dart';
import 'regret_repository.dart';
import 'regret_simulation.dart';
import 'violation_list.dart';

const double _gap = 12;

/// 원칙을 지켰다면 자산이 얼마였을지 돌아본다.
///
/// 복기는 라운드 단위다. 거래소를 골라 보지 않고 라운드에 속한 모든 거래소를 원화로 합쳐 본다 —
/// 거래소 간 송금은 라운드 안에서의 자금 이동이라 합계에 영향을 주지 않기 때문이다.
/// 거래소는 위반 거래 목록에서만 구분한다.
class RegretPage extends ConsumerWidget {
  const RegretPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roundId = ref.watch(
      roundControllerProvider.select((state) => state.activeRound?.roundId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('투자 복기'),
        actions: const [ThemeToggle(), MypageButton()],
      ),
      body: roundId == null
          ? _notice(
              NoticeCard(
                title: '진행 중인 라운드가 없습니다',
                description: '라운드를 시작하면 여기에서 복기할 수 있습니다.',
                actionLabel: '새 라운드 시작',
                onAction: () => context.go(Routes.roundNew),
              ),
            )
          : _body(context, ref, roundId),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, int roundId) {
    final provider = regretProvider(roundId);
    final regret = ref.watch(provider);

    return regret.when(
      // 실패한 뒤 다시 시도하면 불러오는 중이라고 알린다.
      skipLoadingOnRefresh: !regret.hasError,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _notice(
        NoticeCard(
          title: '투자 복기를 불러오지 못했습니다',
          description: error.asApiException.userMessage,
          actionLabel: '다시 시도',
          onAction: () => ref.invalidate(provider),
        ),
      ),
      data: (bundle) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: bundle.report.isEmpty
            ? _notice(
                NoticeCard(
                  title: '아직 복기할 기록이 없습니다',
                  description: '투자 복기는 매일 밤 자정에 집계됩니다.',
                  actionLabel: '거래하러 가기',
                  onAction: () => context.go(Routes.market),
                ),
              )
            // 라운드가 바뀌면 끄고 켠 것과 고른 지갑을 처음으로 돌린다.
            : _Regret(key: ValueKey(roundId), bundle: bundle),
      ),
    );
  }

  Widget _notice(NoticeCard card) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
    children: [card],
  );
}

class _Regret extends StatefulWidget {
  const _Regret({super.key, required this.bundle});

  final RegretBundle bundle;

  @override
  State<_Regret> createState() => _RegretState();
}

class _RegretState extends State<_Regret> {
  final Set<RuleType> _disabledRules = {};
  bool _isBtcHoldEnabled = true;

  void _toggleRule(RuleType rule) => setState(() {
    if (!_disabledRules.remove(rule)) _disabledRules.add(rule);
  });

  @override
  Widget build(BuildContext context) {
    final report = widget.bundle.report;
    final chart = widget.bundle.chart;
    final enabledRules = {
      for (final impact in report.ruleImpacts)
        impact.ruleType ?? RuleType.unknown,
    }.difference(_disabledRules);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, _gap),
          sliver: SliverList.list(
            children: [
              RegretHeroCard(report: report),
              const SizedBox(height: _gap),
              RegretChartCard(
                chart: chart,
                ruleFollowed: enabledRules.isEmpty
                    ? null
                    : simulationLine(
                        chart.assetHistory,
                        enabledRules,
                        report.violationDetails,
                        chart.charges,
                      ),
                // 비트코인 시세를 몰라 모두 0원이면 그리지 않는다.
                isBtcHoldVisible:
                    _isBtcHoldEnabled &&
                    chart.assetHistory.any((point) => point.btcHoldAsset > 0),
              ),
              const SizedBox(height: _gap),
              MeVsMeCard(
                impacts: report.ruleImpacts,
                disabledRules: _disabledRules,
                onToggleRule: _toggleRule,
                btcHoldRate: btcHoldProfitRate(chart.assetHistory),
                isBtcHoldEnabled: _isBtcHoldEnabled,
                onToggleBtcHold: () =>
                    setState(() => _isBtcHoldEnabled = !_isBtcHoldEnabled),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          sliver: ViolationListSliver(violations: report.violationDetails),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, _gap, 20, 16),
            child: Wrap(
              spacing: 4,
              children: [
                for (final sentence in const [
                  '모의투자 데이터입니다.',
                  '규칙 준수 시 자산은 시뮬레이션 결과입니다.',
                  '바이낸스의 금액은 1달러를 1,400원으로 계산합니다.',
                ])
                  Text(
                    sentence,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      height: 1.6,
                      color: context.tryptoColors.subtleForeground,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
