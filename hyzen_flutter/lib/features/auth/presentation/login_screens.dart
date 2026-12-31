import '../../../core/widgets/coach_pose.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/surfaces.dart';

/// Shared scaffold for auth forms: persistent top bar with Back, keyboard-safe scroll.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.welcome = false,
    this.onBack,
  });
  final String title;
  final bool welcome;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: welcome
          ? null
          : HTopBar(title: title, subtitle: subtitle, onBack: onBack),
      body: AuthCanvas(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            padding: EdgeInsets.fromLTRB(
              welcome ? 0 : HSpace.screen,
              HSpace.md,
              welcome ? 0 : HSpace.screen,
              HSpace.xxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: welcome
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: HSpace.screen,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: AuthBackButton(
                                    onPressed: () => context.canPop()
                                        ? context.pop()
                                        : context.go('/login'),
                                  ),
                                ),
                                Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Unbounded',
                                    fontSize: HType.display,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -1,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                child,
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                          const StudyCarousel(),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Already a member?'),
                              TextButton(
                                onPressed: () => context.go('/login/form'),
                                child: const Text('Log in'),
                              ),
                            ],
                          ),
                        ],
                      )
                    : child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.validator,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.autofill = AutofillHints.password,
    this.focusNode,
    this.helper,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final String autofill;
  final FocusNode? focusNode;
  final String? helper;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: _obscure,
      style: const TextStyle(
        fontSize: HType.body,
        height: 1.4,
        fontWeight: FontWeight.w500,
      ),
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: [widget.autofill],
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helper,
        helperMaxLines: 2,
        prefixIcon: const Icon(Iconsax.lock_copy, size: 19),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Show password' : 'Hide password',
          iconSize: 20,
          style: IconButton.styleFrom(
            backgroundColor: Colors.transparent,
            side: BorderSide.none,
            minimumSize: const Size.square(48),
            padding: const EdgeInsets.all(12),
          ),
          icon: Icon(_obscure ? Iconsax.eye_copy : Iconsax.eye_slash_copy),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.form = false});
  final bool form;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pwFocus = FocusNode();
  late bool _showForm = widget.form;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _pwFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // prevent duplicate submissions
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    if (!ref.read(firebaseReadyProvider)) {
      setState(
        () => _error =
            'Can\u2019t reach NotePanda right now. Please check your connection.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signIn(_email.text, _pw.text);
      TextInput.finishAutofillContext();
      // Router redirect handles navigation on auth change.
    } on FriendlyException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AnimatedSwitcher(
      duration: HMotion.duration(context, HMotion.medium),
      switchInCurve: HMotion.curve,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(.04, 0),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: _screen(context, t),
    );
  }

  Widget _screen(BuildContext context, ThemeData t) {
    if (!_showForm) {
      return AccountChoiceScreen(
        onLogin: () => setState(() => _showForm = true),
      );
    }
    return AuthCanvas(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.manual,
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: AuthBackButton(
                              onPressed: () => setState(() {
                                _showForm = false;
                                _error = null;
                                _pw.clear();
                              }),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Welcome back',
                            key: const ValueKey('login-panda-hero'),
                            textAlign: TextAlign.center,
                            style: t.textTheme.displaySmall?.copyWith(
                              fontFamily: 'Unbounded',
                              letterSpacing: -1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 32),
                          HEntrance(
                            order: 1,
                            child: KeyedSubtree(
                              key: const ValueKey('login-form-panel'),
                              child: Form(
                                key: _form,
                                child: AutofillGroup(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (_error != null) ...[
                                        _ErrorBanner(message: _error!),
                                        const SizedBox(height: 16),
                                      ],
                                      TextFormField(
                                        controller: _email,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.email,
                                          AutofillHints.username,
                                        ],
                                        autocorrect: false,
                                        validator: Validators.email,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                        onFieldSubmitted: (_) =>
                                            _pwFocus.requestFocus(),
                                        style: const TextStyle(
                                          fontSize: HType.body,
                                          height: 1.4,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        decoration: const InputDecoration(
                                          labelText: 'Email',
                                          hintText: 'you@example.com',
                                          prefixIcon: Icon(
                                            Iconsax.sms_copy,
                                            size: 19,
                                          ),
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 18,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      PasswordField(
                                        controller: _pw,
                                        focusNode: _pwFocus,
                                        validator: Validators.loginPassword,
                                        onSubmitted: (_) => _submit(),
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () => context.push(
                                            '/forgot-password',
                                            extra: _email.text.trim(),
                                          ),
                                          child: const Text('Forgot password?'),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      HButton(
                                        label: 'Log in',

                                        loading: _busy,
                                        onPressed: _submit,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                    const StudyCarousel(),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('New to NotePanda?'),
                        TextButton(
                          onPressed: () =>
                              context.pushReplacement('/register/start'),
                          child: const Text('Sign up'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: Center(
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: IconButton(
          tooltip: 'Back',
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          visualDensity: VisualDensity.compact,
          icon: const Icon(Iconsax.arrow_left_2_copy, size: 19),
          onPressed: onPressed,
        ),
      ),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(HSpace.sm),
        decoration: BoxDecoration(
          color: HColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(HRadius.md),
          border: Border.all(color: HColors.error.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Iconsax.danger_copy, color: HColors.error),
            const SizedBox(width: HSpace.xs),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: HColors.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});
  final String? initialEmail;
  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AuthErrorMapper.message('unknown'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AuthScaffold(
      title: 'Reset password',
      child: AnimatedSwitcher(
        duration: HMotion.medium,
        child: _sent
            ? Column(
                key: const ValueKey('sent'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: HSpace.xxl),
                  const Center(
                    child: IconBadge(
                      icon: Iconsax.sms_tracking_copy,
                      color: HColors.primary,
                      size: 80,
                    ),
                  ),
                  const SizedBox(height: HSpace.lg),
                  Text(
                    'Check your inbox',
                    style: t.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: HSpace.xs),
                  Text(
                    'If an account exists for ${_email.text.trim()}, you\u2019ll receive a link to reset your password. Check spam if you don\u2019t see it.',
                    style: t.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: HSpace.xl),
                  HButton(
                    label: 'Back to log in',
                    onPressed: () => context.pop(),
                  ),
                ],
              )
            : Form(
                key: _form,
                child: Column(
                  key: const ValueKey('form'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: HSpace.xl),
                    Text(
                      'Forgot your password?',
                      style: t.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: HSpace.xs),
                    Text(
                      'Enter the email you used for NotePanda and we\u2019ll send you a reset link.',
                      style: t.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: HSpace.xl),
                    if (_error != null) ...[
                      _ErrorBanner(message: _error!),
                      const SizedBox(height: HSpace.md),
                    ],
                    SurfacePanel(
                      radius: HRadius.lg,
                      padding: const EdgeInsets.all(HSpace.md),
                      child: TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.send,
                        onFieldSubmitted: (_) => _send(),
                        validator: Validators.email,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Iconsax.sms_copy),
                        ),
                      ),
                    ),
                    const SizedBox(height: HSpace.lg),
                    HButton(
                      label: 'Send reset link',
                      loading: _busy,
                      onPressed: _send,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class AccountChoiceScreen extends StatelessWidget {
  const AccountChoiceScreen({super.key, required this.onLogin});
  final VoidCallback onLogin;
  @override
  Widget build(BuildContext context) => AuthCanvas(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 32),
                  const HyzenBrandIcon(size: 114),
                  const SizedBox(height: 14),
                  const Text(
                    'Welcome to\nNotePanda',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Unbounded',
                      fontWeight: FontWeight.w700,
                      fontSize: HType.display,
                      letterSpacing: -1,
                      height: 1.04,
                    ),
                  ),
                  const SizedBox(height: 48),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: onLogin,
                          child: const Text(
                            'I already have an account',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => context.push('/register/start'),
                          child: const Text('Sign up'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const StudyCarousel(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthCanvas extends StatelessWidget {
  const AuthCanvas({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ink = t.colorScheme.onSurface;
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(HRadius.md),
      borderSide: BorderSide(color: ink.withValues(alpha: .3)),
    );
    return Theme(
      data: t.copyWith(
        inputDecorationTheme: t.inputDecorationTheme.copyWith(
          enabledBorder: edge,
          border: edge,
          focusedBorder: edge.copyWith(
            borderSide: BorderSide(color: ink, width: 1.5),
          ),
          filled: false,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            minimumSize: const Size(0, 54),
            backgroundColor: t.colorScheme.primaryFixed,
            foregroundColor: t.colorScheme.onPrimaryFixed,
            textStyle: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: HType.heading,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: const StadiumBorder(),
            minimumSize: const Size(0, 54),
            foregroundColor: ink,
            side: BorderSide(color: ink),
            textStyle: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: HType.heading,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      child: DecoratedBox(decoration: pageDecoration(context), child: child),
    );
  }
}

class StudyCarousel extends StatefulWidget {
  const StudyCarousel({super.key});
  @override
  State<StudyCarousel> createState() => _StudyCarouselState();
}

class _StudyCarouselState extends State<StudyCarousel>
    with SingleTickerProviderStateMixin {
  final controller = PageController(initialPage: 3002, viewportFraction: .245);
  bool touching = false;
  bool paused = true;
  Duration? previous;
  late final ticker = createTicker((elapsed) {
    final dt = elapsed - (previous ?? elapsed);
    previous = elapsed;
    if (touching ||
        !controller.hasClients ||
        !controller.position.hasContentDimensions ||
        controller.position.isScrollingNotifier.value) {
      return;
    }
    final offset =
        controller.offset + dt.inMicroseconds.clamp(0, 50000) * 0.000023;
    controller.jumpTo(offset);
  });
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    paused =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context) ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    if (paused) {
      ticker.stop();
      previous = null;
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Listener(
      onPointerDown: (_) => touching = true,
      onPointerUp: (_) => touching = false,
      onPointerCancel: (_) => touching = false,
      child: AspectRatio(
        aspectRatio: 2.04,
        child: PageView.builder(
          pageSnapping: false,
          controller: controller,
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final dx =
                  (i -
                          (controller.hasClients &&
                                  controller.position.hasContentDimensions
                              ? controller.page ?? 3002
                              : 3002))
                      .clamp(-3, 3);
              return FractionalTranslation(
                translation: Offset(0, .12 - .068 * dx * dx),
                child: Transform.rotate(angle: -dx * .115, child: child),
              );
            },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AspectRatio(
                  aspectRatio: .76,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: ColoredBox(
                      color: i.isEven
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                      child: LayoutBuilder(
                        builder: (ctx, c) =>
                            Center(child: CoachPose(i % 6, size: c.maxWidth)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
