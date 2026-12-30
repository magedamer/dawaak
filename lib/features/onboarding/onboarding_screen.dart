import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    (Icons.search_rounded, 'ابحث بسرعة', 'بالاسم العربي أو الإنجليزي أو المادة الفعالة أو الشركة.'),
    (Icons.cloud_off_rounded, 'يعمل دون إنترنت', 'دليل الأدوية محفوظ على هاتفك.'),
    (Icons.health_and_safety_rounded, 'استشر المختص', 'دواك دليل معلومات، ولا يغني عن الطبيب أو الصيدلي.'),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, title, body) in _pages)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: Column(children: [
                          _Illustration(icon),
                          const SizedBox(height: 36),
                          Text(title, style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Text(body, textAlign: TextAlign.center),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _pages.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4),
                  width: i == _page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: i == _page ? AppColors.teal : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(8)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _page == _pages.length - 1
                    ? widget.onDone
                    : () => _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                child: Text(_page == _pages.length - 1 ? 'ابدأ' : 'التالي'),
              ),
            ),
          ]),
        ),
      );
}

/// Original artwork: tilted tiles behind one icon; no real product imagery.
class _Illustration extends StatelessWidget {
  const _Illustration(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    Widget tile(double angle, Color color) => Transform.rotate(
          angle: angle,
          child: Container(
              width: 180, height: 180, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(52))),
        );
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(alignment: Alignment.center, children: [
        tile(0.35, AppColors.mint.withValues(alpha: 0.35)),
        tile(-0.18, AppColors.teal.withValues(alpha: 0.30)),
        tile(0, AppColors.blue),
        Icon(icon, size: 84, color: Colors.white),
      ]),
    );
  }
}
