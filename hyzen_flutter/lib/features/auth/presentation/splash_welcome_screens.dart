import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: 1,
          colors: [Color(0xfffff9e6), Color(0xffffe5d7)],
        ),
      ),
      child: Center(
        child: TweenAnimationBuilder<double>(
          duration: HMotion.duration(context, HMotion.slow),
          tween: Tween(begin: .85, end: 1),
          curve: Curves.easeOutCubic,
          builder: (_, v, c) => Transform.scale(scale: v, child: c),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HyzenBrandIcon(size: 110),
              SizedBox(height: 12),
              Text(
                'NotePanda',
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                  letterSpacing: -1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final pages = PageController();
  int current = 0;
  static const titles = [
    'What is\nNotePanda?',
    'Made by\nMuhammad Haris',
    'What you\nget',
    'Your data &\nprivacy',
  ];
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void next() {
    if (current == 3) {
      context.push('/login');
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(current + 1);
      return;
    }
    pages.nextPage(duration: HMotion.slow, curve: HMotion.curve);
  }

  // Use page position rather than a separate timer so reversing a swipe
  // immediately reverses the heading and action transitions too.
  Widget _reveal(int index, double distance, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedBuilder(
      animation: pages,
      child: child,
      builder: (context, child) {
        final offset = pages.hasClients && pages.position.hasContentDimensions
            ? ((pages.page ?? 0) - index).abs().clamp(0.0, 1.0)
            : 0.0;
        return Transform.translate(
          offset: Offset(0, distance * offset),
          child: Opacity(opacity: 1 - offset * .75, child: child),
        );
      },
    );
  }

  Widget social(String label, String link, Widget icon) => IconButton.filled(
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      minimumSize: const Size.square(52),
      elevation: 2,
    ),
    onPressed: () async {
      bool ok = false;
      try {
        ok = await launchUrl(
          Uri.parse(link),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
      if (!ok && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open $label.')));
      }
    },
    icon: icon,
  );
  Widget info(int i) => switch (i) {
    0 => const Text(
      'I built NotePanda to keep notes, books and scanned pages together, so you can find them when you need them.',
    ),
    1 => const Text(
      'I’m Haris, the creator of NotePanda. I wanted a simpler way to turn loose pages into an organized study library.',
    ),
    2 => Column(
      children: [
        for (final item in [
          (Iconsax.scan_copy, 'Scan paper notes'),
          (Iconsax.layer_copy, 'Organize your books'),
          (Iconsax.search_normal_1_copy, 'Find files fast'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(item.$1, color: Colors.black),
                const SizedBox(width: 16),
                Expanded(child: Text(item.$2)),
              ],
            ),
          ),
      ],
    ),
    _ => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Learn where your files come from, how your data is handled and what you can control.',
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: Colors.black,
          ),
          onPressed: () => context.push('/legal/privacy'),
          child: const Text(
            'Read privacy policy',
            style: TextStyle(
              decoration: TextDecoration.underline,
              fontSize: 17,
            ),
          ),
        ),
      ],
    ),
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffffebda),
    body: DefaultTextStyle(
      style: const TextStyle(
        color: Colors.black,
        fontFamily: 'Outfit',
        fontSize: 18,
        height: 1.25,
      ),
      child: Stack(
        children: [
          PageView.builder(
            controller: pages,
            itemCount: 4,
            onPageChanged: (v) => setState(() => current = v),
            itemBuilder: (context, i) => LayoutBuilder(
              builder: (context, b) {
                final h = b.maxHeight;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: b.maxWidth,
                        height: h * .78,
                        child: Image.asset(
                          'assets/auth/story$i.webp',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xfffff7ee),
                            Color(0xd9fff7ee),
                            Color(0x00fff7ee),
                            Color(0x00ffebda),
                            Color(0xffffebda),
                          ],
                          stops: [0, .13, .32, .57, .78],
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: LayoutBuilder(
                            builder: (context, box) => SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                50,
                                20,
                                20,
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: (box.maxHeight - 70).clamp(
                                    0,
                                    double.infinity,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: _reveal(
                                        i,
                                        -24,
                                        Text(
                                          titles[i],
                                          style: TextStyle(
                                            fontSize: b.maxWidth < 370
                                                ? 32
                                                : 39,
                                            height: 1.03,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (i == 1)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        child: Center(
                                          child: CircleAvatar(
                                            radius: 67,
                                            backgroundColor: Color(0xffd49e52),
                                            child: CircleAvatar(
                                              radius: 65,
                                              backgroundImage: AssetImage(
                                                'assets/auth/creator.webp',
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      SizedBox(height: h * .25),
                                    _reveal(
                                      i,
                                      44,
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: .94,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                              boxShadow: HShadow.lifted,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 23,
                                                    vertical: 18,
                                                  ),
                                              child: info(i),
                                            ),
                                          ),
                                          if (i == 1) ...[
                                            const SizedBox(height: 16),
                                            const Text(
                                              'Connect with me',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            Wrap(
                                              alignment: WrapAlignment.center,
                                              spacing: 14,
                                              children: [
                                                social(
                                                  'WhatsApp',
                                                  'https://wa.me/message/GVN4QQKOQA6HM1',
                                                  const Icon(
                                                    Iconsax.whatsapp,
                                                    color: Color(0xff159957),
                                                    size: 29,
                                                  ),
                                                ),
                                                social(
                                                  'Instagram',
                                                  'https://www.instagram.com/realhyzen?evlk=b255N3MzbnVhZW8w&utm_source=qr',
                                                  const Icon(
                                                    Iconsax.instagram_copy,
                                                    color: Color(0xffc33778),
                                                    size: 29,
                                                  ),
                                                ),
                                                social(
                                                  'LinkedIn',
                                                  'https://www.linkedin.com/in/muhammad-haris-140046270?utm_source=share_via&utm_content=profile&utm_medium=member_ios',
                                                  const Text(
                                                    'in',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: Color(0xff0967ab),
                                                      fontSize: 26,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 20),
                                          FilledButton(
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size(0, 55),
                                              shape: const StadiumBorder(),
                                              backgroundColor: Colors.black,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: next,
                                            child: Text(
                                              i == 0 || i == 3
                                                  ? 'Continue'
                                                  : 'Next',
                                              style: const TextStyle(
                                                fontSize: 19,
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
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: HMotion.duration(context),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 5,
                        decoration: BoxDecoration(
                          color: current == i ? Colors.black : Colors.black26,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
