import '../../content/domain/site_models.dart';
import 'privacy_policy.dart';
import 'package:flutter/services.dart';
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
  const WelcomeScreen({super.key, this.partner, this.onFinish});
  static const completionKey = 'welcome_completed_v1';
  final WelcomePartner? partner;
  final Future<void> Function()? onFinish;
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

  int get lastPage => widget.partner == null ? 3 : 4;
  bool leaving = false;

  void moveTo(int index) {
    pages.jumpToPage(index);
    setState(() => current = index);
  }

  Future<void> finish() async {
    if (leaving) return;
    leaving = true;
    if (widget.onFinish case final callback?) {
      await callback();
    } else {
      context.go('/login');
    }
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
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(item.$1, color: Colors.black, size: 30),
                const SizedBox(width: 21),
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
          onPressed: () => showPrivacyPolicy(context),
          child: const Text(
            'Read privacy policy',
            style: TextStyle(
              fontFamily: 'Outfit',
              decoration: TextDecoration.underline,
              decorationColor: Colors.black,
              fontWeight: FontWeight.w400,
              fontSize: 17,
            ),
          ),
        ),
      ],
    ),
  };

  Widget _panel(int i, double width, double height) {
    final author = i == 1;
    return _reveal(
      i,
      42,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            alignment: Alignment.centerLeft,
            constraints: BoxConstraints(
              minHeight:
                  height *
                  (author
                      ? 0.165
                      : i == 0
                      ? 0.185
                      : .205),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: width * .075,
              vertical: i == 2 ? 10 : 16,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i < 2 ? 0.94 : .99),
              borderRadius: BorderRadius.circular(width * .068),
              boxShadow: HShadow.soft,
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                color: Colors.black,
                fontFamily: 'Outfit',
                fontSize: width * (i < 2 ? 0.051 : .046),
                height: 1.24,
                fontWeight: FontWeight.w400,
              ),
              child: info(i),
            ),
          ),
          if (author) ...[
            SizedBox(height: height * .025),
            const Text(
              'Connect with me',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black,
                fontFamily: 'Outfit',
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 20,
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
                      fontWeight: FontWeight.w900,
                      color: Color(0xff0967ab),
                      fontSize: 26,
                    ),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(
            height:
                height *
                (author
                    ? 0.044
                    : i == 0
                    ? 0.036
                    : .024),
          ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context, int i) {
    final partner = widget.partner;
    if (i == 4 && partner != null) {
      final theme = Theme.of(context);
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: HMotion.duration(context),
                builder: (_, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - value)),
                    child: child,
                  ),
                ),
                child: _PartnerMarks(partner: partner),
              ),
              const SizedBox(height: HSpace.xl),
              Text(
                'NotePanda × ${partner.name}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: HSpace.md),
              Text(
                partner.heading,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge,
              ),
              if (partner.description.isNotEmpty) ...[
                const SizedBox(height: HSpace.md),
                Text(
                  partner.description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              ],
            ],
          ),
        ),
      );
    }
    final safe = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, b) {
        final width = b.maxWidth.clamp(290.0, 480.0);
        final height = b.maxHeight.clamp(620.0, 1000.0);
        final top = (height * .12).clamp(safe.top + 48, double.infinity);
        final bottom = (height * (i < 2 ? 0.055 : .032)).clamp(
          safe.bottom + 10,
          double.infinity,
        );
        final gap = (b.maxHeight - top - bottom).clamp(0.0, double.infinity);
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/auth/story$i.webp',
              fit: b.maxWidth / b.maxHeight > .65 ? BoxFit.cover : BoxFit.fill,
              alignment: const Alignment(0, -.25),
              excludeFromSemantics: true,
            ),
            if (i == 1)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00fff5ed), Color(0xfffcf0e6)],
                    stops: [.45, .76],
                  ),
                ),
              ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    width * .048,
                    top,
                    width * .048,
                    bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: gap),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _reveal(
                          i,
                          -26,
                          Padding(
                            padding: EdgeInsets.only(
                              left: width * (i < 2 ? 0.062 : .035),
                            ),
                            child: Text(
                              titles[i],
                              style: TextStyle(
                                color: Colors.black,
                                fontFamily: 'Outfit',
                                fontWeight: FontWeight.w600,
                                height: 1.04,
                                letterSpacing: -.9,
                                fontSize: width * (i < 2 ? 0.098 : .113),
                              ),
                            ),
                          ),
                        ),
                        if (i == 1)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Center(
                              child: CircleAvatar(
                                backgroundColor: const Color(0xffd29b4e),
                                radius: width * .216,
                                child: CircleAvatar(
                                  radius: width * .216 - 1.6,
                                  backgroundImage: const AssetImage(
                                    'assets/auth/creator.webp',
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SizedBox(height: height * .25),
                        _panel(i, width, height),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HSpace.md,
            vertical: HSpace.xs,
          ),
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowSpacing: HSpace.xs,
            children: [
              if (current > 0)
                IconButton(
                  tooltip: 'Previous page',
                  onPressed: () => moveTo(current - 1),
                  icon: const Icon(Icons.arrow_back),
                ),
              if (current < lastPage)
                TextButton(
                  onPressed: () =>
                      widget.partner == null ? finish() : moveTo(lastPage),
                  child: const Text('Skip'),
                ),
              if (current < lastPage)
                Tooltip(
                  message: 'Next page',
                  child: FilledButton.icon(
                    onPressed: () => moveTo(current + 1),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Next'),
                  ),
                )
              else
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primaryFixed,
                    foregroundColor: Theme.of(
                      context,
                    ).colorScheme.onPrimaryFixed,
                  ),
                  onPressed: finish,
                  child: Text(widget.partner?.button ?? 'Continue'),
                ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: pages,
            itemCount: lastPage + 1,
            onPageChanged: (v) => setState(() => current = v),
            itemBuilder: _page,
          ),
          IgnorePointer(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: FractionallySizedBox(
                  widthFactor: .85,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: (MediaQuery.sizeOf(context).height * .06).clamp(
                        MediaQuery.paddingOf(context).top + 9,
                        double.infinity,
                      ),
                    ),
                    child: Semantics(
                      label: 'Page ${current + 1} of ${lastPage + 1}',
                      child: Row(
                        children: [
                          for (int i = 0; i <= lastPage; i++)
                            Expanded(
                              child: AnimatedContainer(
                                duration: HMotion.duration(context),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                height: current == i ? 5 : 4,
                                decoration: BoxDecoration(
                                  color: current == i
                                      ? (current == 4
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.onSurface
                                            : HColors.ink)
                                      : HColors.outlineStrong,
                                  borderRadius: BorderRadius.circular(12),
                                ),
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
      ),
    ),
  );
}

class _PartnerMarks extends StatelessWidget {
  const _PartnerMarks({required this.partner});
  final WelcomePartner partner;

  @override
  Widget build(BuildContext context) {
    const mark = ClipOval(child: HyzenBrandIcon(size: 76));
    final logo = partner.logo;
    if (logo == null) {
      return const Column(
        children: [
          mark,
          SizedBox(height: HSpace.md),
          Text(
            'Development preview · partner logo pending',
            textAlign: TextAlign.center,
          ),
        ],
      );
    }
    // Keep branding available offline without showing a broken logo or a lone ×.
    return Image.network(
      logo.toString(),
      width: 76,
      height: 76,
      fit: BoxFit.contain,
      semanticLabel: partner.name,
      frameBuilder: (context, child, frame, synchronous) {
        if (frame == null) return mark;
        return Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: HSpace.sm,
          children: [
            mark,
            Text('×', style: Theme.of(context).textTheme.headlineMedium),
            ClipOval(child: child),
          ],
        );
      },
      errorBuilder: (_, __, ___) => mark,
    );
  }
}
