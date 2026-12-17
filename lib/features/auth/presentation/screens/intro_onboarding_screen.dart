import 'package:flutter/material.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_logo.dart';
import 'login_form_screen.dart';

/// Branded 3-Step Intro & Onboarding Flow (Figma Final `1411:6569`, `1411:6585`, `1411:6619`):
/// 1. `نبض رفيق` (Rafiq Pulse)
/// 2. `لماذا رفيق؟` (Why Rafiq?)
/// 3. `جاهز للبدء مع عائلتك` (Ready With Your Family)
class IntroOnboardingScreen extends StatefulWidget {
  const IntroOnboardingScreen({super.key});

  @override
  State<IntroOnboardingScreen> createState() => _IntroOnboardingScreenState();
}

class _IntroOnboardingScreenState extends State<IntroOnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextOrFinish() {
    VibrationService.of(context).tap();
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginFormScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return RafiqMeshScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      key: const Key('intro_skip_btn'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(
                        l10n.isArabic ? 'تخطي' : 'Skip',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    l10n.digits('${_currentPage + 1} / 3'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                children: [
                  _IntroSlide(
                    badge: l10n.isArabic ? 'نبض رفيق' : 'Rafiq Pulse',
                    title: l10n.isArabic
                        ? 'رفيقك اليومي للطمأنينة والأمان'
                        : 'Your Daily Companion for Safety & Calm',
                    subtitle: l10n.isArabic
                        ? 'واجهة عربية مريحة بأزرار كبيرة وصوت واضح تناسب كبار السن وعائلاتهم.'
                        : 'A calm Arabic-first experience with large targets and clear voice.',
                    visual: const RafiqHeroLogo(width: 164),
                  ),
                  _IntroSlide(
                    badge: l10n.isArabic ? 'شعار رفيق' : 'Why Rafiq?',
                    title: l10n.isArabic
                        ? 'لمحة سريعة — لماذا رفيق؟'
                        : 'Quick Tour — Why Rafiq?',
                    subtitle: l10n.isArabic
                        ? 'تذكير بالأدوية والماء، مساعد صوتي أمين، وزر طوارئ بضغطة واحدة.'
                        : 'Medicine & hydration reminders, a safe voice guide, and one-tap SOS.',
                    visual: Icon(
                      Icons.favorite_rounded,
                      size: 84,
                      color: c.primary,
                    ),
                  ),
                  _IntroSlide(
                    badge: l10n.isArabic
                        ? 'مع عائلتك دائماً'
                        : 'Connected Family',
                    title: l10n.isArabic
                        ? 'جاهز للبدء مع عائلتك'
                        : 'Ready With Your Family',
                    subtitle: l10n.isArabic
                        ? 'بطاقتك الطبية محفوظة بلا إنترنت، ومستشفيات العائلة الموثوقة قريبة منك.'
                        : 'Offline emergency medical card and family-saved private hospitals.',
                    visual: Icon(
                      Icons.groups_rounded,
                      size: 84,
                      color: c.success,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (idx) {
                      final active = idx == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        width: active ? 26 : 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: active ? c.primary : c.cardBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  RafiqGradientButton(
                    key: const Key('intro_next_btn'),
                    label: _currentPage < 2
                        ? (l10n.isArabic ? 'التالي' : 'Next')
                        : (l10n.isArabic ? 'ابدأ الآن' : 'Get Started'),
                    icon: _currentPage < 2
                        ? Icons.arrow_forward_rounded
                        : Icons.check_rounded,
                    height: 58,
                    onPressed: _nextOrFinish,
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

class _IntroSlide extends StatelessWidget {
  const _IntroSlide({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.visual,
  });

  final String badge;
  final String title;
  final String subtitle;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 24).clamp(0.0, double.infinity),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 176,
                  height: 176,
                  padding: const EdgeInsets.all(14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c.cardBorder,
                      width: c.borderWidth,
                    ),
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: visual),
                ),
                const SizedBox(height: 18),
                RafiqFrostedCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: 24,
                  child: Column(
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
