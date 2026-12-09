import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';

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

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;

    final slides = [
      (
        Icons.calculate_rounded,
        isAr ? 'حاسبة علمية وبرمجية دقيقة' : 'Scientific & Programmer Engine',
        isAr
            ? 'مفسّر تعابير آمن بدون eval، دعم 64-بت للمبرمجين، 12 فئة لتحويل الوحدات، وشريط مراجعة تفاعلي.'
            : 'Safe expression parser, 64-bit programmer mode, 12 unit categories, and an interactive review tape.',
      ),
      (
        Icons.menu_book_rounded,
        isAr ? 'دفاتر محاسبية متكاملة' : 'Complete Accounting Books',
        isAr
            ? 'قيود يومية بقوالب جاهزة، أستاذ عام، ميزان مراجعة، قوائم مالية، وتقييم مخزون مع تصدير PDF وCSV.'
            : 'Journal entries with templates, general ledger, trial balance, financial statements, inventory, and PDF/CSV export.',
      ),
      (
        Icons.sms_rounded,
        isAr ? 'محلل إشعارات البنوك وترحيل البيانات' : 'Bank Notices & Legacy Import',
        isAr
            ? 'تحليل إشعارات بنكك وكاشي وفوري تلقائياً، واستيراد ملف bayan_pro.json بضغطة واحدة.'
            : 'Automatic parsing for Bankak/Cashi/Fawry notices plus one-tap bayan_pro.json migration.',
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: TextButton(
                onPressed: () => ref.read(settingsProvider.notifier).toggleLang(),
                child: Text(isAr ? 'English' : 'العربية'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (ctx, i) {
                  final (icon, title, desc) = slides[i];
                  return Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.15),
                          child: Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          desc,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                slides.length,
                (i) => Container(
                  width: _page == i ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: _page == i
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (_page < slides.length - 1)
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                        child: Text(isAr ? 'التالي' : 'Next'),
                      ),
                    )
                  else
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await ref.read(settingsProvider.notifier).completeOnboarding();
                          if (context.mounted) context.go('/calc');
                        },
                        child: Text(isAr ? 'ابدأ الآن' : 'Get Started'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
