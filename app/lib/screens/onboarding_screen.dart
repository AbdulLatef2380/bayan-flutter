import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../widgets/bayan_ui.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
    if (mounted) context.go('/calc');
  }

  void _goTo(int page) {
    HapticFeedback.selectionClick();
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final slides = <(IconData, String, String, List<String>)>[
      (
        Icons.calculate_outlined,
        isAr ? 'حاسبة علمية وبرمجية دقيقة' : 'Scientific & Programmer Engine',
        isAr
            ? 'مفسّر تعابير آمن بدون eval، دعم 64-بت للمبرمجين، 12 فئة لتحويل الوحدات، وشريط مراجعة تفاعلي.'
            : 'Safe expression parser, 64-bit programmer mode, 12 unit categories, and an interactive review tape.',
        isAr
            ? ['علمي', 'مبرمج', 'محول وحدات', 'شريط مراجعة']
            : ['Scientific', 'Programmer', 'Unit converter', 'Review tape'],
      ),
      (
        Icons.menu_book_outlined,
        isAr ? 'دفاتر محاسبية متكاملة' : 'Complete Accounting Books',
        isAr
            ? 'قيود يومية بقوالب جاهزة، أستاذ عام، ميزان مراجعة، قوائم مالية، وتقييم مخزون مع تصدير PDF وCSV.'
            : 'Journal entries with templates, general ledger, trial balance, financial statements, inventory, and PDF/CSV export.',
        isAr
            ? ['قيد مزدوج', 'ميزان مراجعة', 'قوائم مالية', 'مخزون']
            : ['Double entry', 'Trial balance', 'Statements', 'Inventory'],
      ),
      (
        Icons.sms_outlined,
        isAr ? 'محلل إشعارات البنوك وترحيل البيانات' : 'Bank Notices & Legacy Import',
        isAr
            ? 'تحليل إشعارات بنكك وكاشي وفوري تلقائياً، واستيراد ملف bayan_pro.json بضغطة واحدة.'
            : 'Automatic parsing for Bankak/Cashi/Fawry notices plus one-tap bayan_pro.json migration.',
        isAr
            ? ['بنكك', 'كاشي', 'فوري', 'استيراد JSON']
            : ['Bankak', 'Cashi', 'Fawry', 'JSON import'],
      ),
      (
        Icons.verified_user_outlined,
        isAr ? 'خصوصية تامة وسرعة فائقة' : 'Fully Private & Blazing Fast',
        isAr
            ? 'بياناتك محفوظة على جهازك فقط داخل SQLite، مع قفل برمز PIN، ولوحة أوامر سريعة Ctrl+K للوصول لأي شاشة فوراً.'
            : 'Your data stays on your device in SQLite, with PIN lock and a Ctrl+K command palette that jumps to any screen instantly.',
        isAr
            ? ['بدون سحابة', 'قفل PIN', 'لوحة أوامر', 'اختصارات']
            : ['No cloud', 'PIN lock', 'Command palette', 'Shortcuts'],
      ),
    ];
    final last = _page == slides.length - 1;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              cs.primary.withValues(alpha: 0.18),
              theme.scaffoldBackgroundColor,
            ],
            stops: const [0.0, 0.6],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        if (!last)
                          TextButton(
                            onPressed: _finish,
                            child: Text(isAr ? 'تخطي' : 'Skip'),
                          ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => ref.read(settingsProvider.notifier).toggleLang(),
                          icon: const Icon(Icons.translate_outlined, size: 18),
                          label: Text(isAr ? 'English' : 'العربية'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: slides.length,
                      onPageChanged: (i) {
                        HapticFeedback.selectionClick();
                        setState(() => _page = i);
                      },
                      itemBuilder: (ctx, i) {
                        final (icon, title, desc, chips) = slides[i];
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 380),
                            child: FadeSlideIn(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 170,
                                    height: 170,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Container(
                                          width: 170,
                                          height: 170,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: cs.primary.withValues(alpha: 0.07),
                                            border: Border.all(
                                              color: cs.primary.withValues(alpha: 0.16),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 126,
                                          height: 126,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: cs.primary.withValues(alpha: 0.13),
                                          ),
                                        ),
                                        Container(
                                          width: 90,
                                          height: 90,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: BayanGradients.hero(cs),
                                            boxShadow: [
                                              BoxShadow(
                                                color: cs.primary.withValues(alpha: 0.4),
                                                blurRadius: 26,
                                                offset: const Offset(0, 10),
                                              ),
                                            ],
                                          ),
                                          child: Icon(icon, size: 44, color: cs.onPrimary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    desc,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: theme.hintColor,
                                      height: 1.55,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final c in chips)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: cs.primary.withValues(alpha: 0.3),
                                            ),
                                          ),
                                          child: Text(
                                            c,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: cs.primary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      slides.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        width: _page == i ? 28 : 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          gradient: _page == i ? BayanGradients.hero(cs) : null,
                          color: _page == i ? null : theme.hintColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Row(
                      children: [
                        if (_page > 0) ...[
                          IconButton.outlined(
                            tooltip: isAr ? 'السابق' : 'Back',
                            icon: const Icon(Icons.arrow_back_outlined),
                            onPressed: () => _goTo(_page - 1),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: last ? _finish : () => _goTo(_page + 1),
                            icon: Icon(
                              last ? Icons.rocket_launch_outlined : Icons.arrow_forward_outlined,
                            ),
                            label: Text(
                              last
                                  ? (isAr ? 'ابدأ الآن' : 'Get Started')
                                  : (isAr ? 'التالي' : 'Next'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
