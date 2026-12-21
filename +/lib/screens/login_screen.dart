// تسجيل الدخول وإنشاء حساب (login.html + js/login.js)
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/social_buttons.dart';

final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

String _ruleEmail(String v) => v.trim().isEmpty ? 'اكتب الإيميل.' : (!_emailRe.hasMatch(v.trim()) ? 'الإيميل شكله مش مظبوط.' : '');
String _ruleName(String v) => v.trim().isEmpty ? 'اكتب اسمك.' : (v.trim().length < 2 ? 'الاسم قصير أوي.' : '');
String _rulePassLogin(String v) => v.isEmpty ? 'اكتب كلمة السر.' : '';
String _rulePassNew(String v) => v.isEmpty ? 'اكتب كلمة السر.' : (v.length < 8 ? 'كلمة السر لازم ٨ حروف على الأقل.' : '');

String _errMsg(Object e) {
  switch (e is AuthException ? e.code : '') {
    case 'invalid':
      return 'الإيميل أو كلمة السر مش مظبوطين.';
    case 'exists':
      return 'الإيميل ده عليه حساب بالفعل. جرّب تسجّل دخول.';
    case 'unavailable':
      return 'الجهاز مش قادر يشفّر كلمة السر هنا.';
    case 'storage':
      return 'مقدرناش نحفظ البيانات على الجهاز. جرّب تاني.';
    case 'confirm':
      return 'عملنا حسابك! بعتنالك إيميل تأكيد، دوس على اللينك اللي فيه وبعدها سجّل دخول.';
    case 'unconfirmed':
      return 'لازم تأكّد الإيميل الأول من اللينك اللي بعتناهولك.';
    default:
      return 'حصلت مشكلة. جرّب تاني بعد شوية.';
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.next = '/'});
  final String next; // الصفحة اللي نروحلها بعد الدخول
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _signup = false, _busy = false, _rememberL = true, _rememberS = true;
  String? _doneTitle, _msg, _msgKind, _msgLink;
  SocialProvider? _socialBusy; // جوجل أو فيسبوك بيتفتح دلوقتي
  bool _socialPending = false; // مستنيين الجلسة ترجع من المتصفح (موبايل وكمبيوتر)
  int _strength = -1;

  final _lEmail = TextEditingController(), _lPass = TextEditingController();
  final _sName = TextEditingController(), _sEmail = TextEditingController(), _sPass = TextEditingController(), _sPass2 = TextEditingController();
  final _kLEmail = GlobalKey<AuthFieldState>(), _kLPass = GlobalKey<AuthFieldState>();
  final _kSName = GlobalKey<AuthFieldState>(), _kSEmail = GlobalKey<AuthFieldState>(), _kSPass = GlobalKey<AuthFieldState>(), _kSPass2 = GlobalKey<AuthFieldState>();
  final _shakeL = GlobalKey<ShakeState>(), _shakeS = GlobalKey<ShakeState>();

  // على الموبايل والكمبيوتر الجلسة بتوصل بعد ما المتصفح يرجع: أول ما الحساب يظهر نعرض الترحيب ونكمّل
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_socialPending && !_busy && _doneTitle == null && context.app.user != null) {
      _socialPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _finishSocial();
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_lEmail, _lPass, _sName, _sEmail, _sPass, _sPass2]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setMode(bool signup) {
    if (signup == _signup) return;
    setState(() {
      _signup = signup;
      _msg = null;
    });
  }

  void _clearMsg() {
    if (_msg != null) setState(() => _msg = null);
  }

  bool _validate(List<GlobalKey<AuthFieldState>> keys, GlobalKey<ShakeState> shake) {
    GlobalKey<AuthFieldState>? first;
    for (final k in keys) {
      final e = k.currentState?.validate();
      if (e != null) first ??= k;
    }
    if (first != null) {
      first.currentState?.requestFocus();
      shake.currentState?.shake();
      return false;
    }
    return true;
  }

  Future<void> _run(Future<AuthUser> Function() f, String title, GlobalKey<ShakeState> shake) async {
    final app = context.app;
    final reduce = context.reduceMotion;
    _socialPending = false;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final r = await Future.wait<Object?>([f(), Future<void>.delayed(const Duration(milliseconds: 650))]);
      final user = r[0] as AuthUser;
      app.refreshUser();
      if (!mounted) return;
      setState(() => _doneTitle = '$title يا ${user.name}');
      await Future<void>.delayed(Duration(milliseconds: reduce ? 400 : 1300));
      if (!mounted) return;
      goTo(context, widget.next);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _msg = _errMsg(e);
        _msgKind = (e is AuthException && e.code == 'confirm') ? 'ok' : 'bad';
        _msgLink = (e is AuthException && e.code == 'exists') ? 'روح لتسجيل الدخول' : null;
      });
      shake.currentState?.shake();
    }
  }

  Future<void> _social(SocialProvider p) async {
    if (_busy || _socialBusy != null) return;
    final auth = context.app.auth;
    setState(() {
      _socialBusy = p;
      _socialPending = true;
      _msg = null;
    });
    var failed = false;
    try {
      await auth.signInWithProvider(p);
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _socialBusy = null;
      if (failed) {
        _socialPending = false;
        _msg = p == SocialProvider.google ? 'ماتمش تسجيل الدخول بجوجل. جرّب تاني.' : 'ماتمش تسجيل الدخول بفيسبوك. جرّب تاني.';
        _msgKind = 'bad';
        _msgLink = null;
      }
    });
    if (failed) {
      (_signup ? _shakeS : _shakeL).currentState?.shake();
    } else if (_socialPending && context.app.user != null) {
      // على الكمبيوتر الجلسة بتوصل قبل ما الدالة ترجع
      _socialPending = false;
      _finishSocial();
    }
  }

  Future<void> _finishSocial() async {
    final app = context.app;
    final user = app.user;
    if (user == null || _doneTitle != null) return;
    final reduce = context.reduceMotion;
    setState(() => _doneTitle = 'أهلًا بيك يا ${user.name}');
    await Future<void>.delayed(Duration(milliseconds: reduce ? 400 : 1300));
    if (!mounted) return;
    goTo(context, widget.next);
  }

  void _submitLogin() {
    if (_busy || !_validate([_kLEmail, _kLPass], _shakeL)) return;
    final auth = context.app.auth;
    _run(() => auth.signIn(email: _lEmail.text, password: _lPass.text, remember: _rememberL), 'أهلًا بعودتك', _shakeL);
  }

  void _submitSignup() {
    if (_busy || !_validate([_kSName, _kSEmail, _kSPass, _kSPass2], _shakeS)) return;
    final auth = context.app.auth;
    _run(() => auth.signUp(name: _sName.text, email: _sEmail.text, password: _sPass.text, remember: _rememberS), 'أهلًا بيك', _shakeS);
  }

  Future<void> _forgot() async {
    final t = _ruleEmail(_lEmail.text);
    _kLEmail.currentState?.validate();
    if (t.isNotEmpty) {
      _kLEmail.currentState?.requestFocus();
      return;
    }
    try {
      await context.app.auth.resetPassword(_lEmail.text);
      if (mounted) setState(() { _msg = 'بعتنالك لينك على الإيميل.'; _msgKind = 'ok'; _msgLink = null; });
    } catch (e) {
      if (mounted) setState(() { _msg = _errMsg(e); _msgKind = 'bad'; _msgLink = null; });
    }
  }

  void _calcStrength(String v) {
    var s = 0;
    if (v.length >= 8) s++;
    if (v.length >= 12) s++;
    if (RegExp(r'[a-z]').hasMatch(v) && RegExp(r'[A-Z]').hasMatch(v)) s++;
    if (RegExp(r'\d').hasMatch(v) && RegExp(r'[^A-Za-z0-9]').hasMatch(v)) s++;
    setState(() => _strength = v.isEmpty ? -1 : s);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final wide = context.vw > 900;
    final user = app.user;
    final h1 = (context.vw * .04).clamp(32.0, 41.6);
    final minH = MediaQuery.of(context).size.height - 68 - MediaQuery.of(context).padding.top;

    Widget content;
    if (_doneTitle != null) {
      content = Padding(
        key: const ValueKey('done'),
        padding: const EdgeInsets.fromLTRB(0, 28, 0, 20),
        child: Column(children: [
          const _DoneMark(),
          Text(_doneTitle!, textAlign: TextAlign.center, style: headStyle(pal.fg, 32, height: 1.45)),
          Text('بنوديك دلوقتي…', style: bodyStyle(pal.muted, 17.6)),
        ]),
      );
    } else if (user != null) {
      content = Column(key: const ValueKey('already'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('حسابك'),
        Heading('أهلًا يا ${user.name.replaceAll('*', '')}', size: h1),
        Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text(user.email, style: bodyStyle(pal.muted, 17.6)))),
        const SizedBox(height: 18),
        Wrap(spacing: 14, runSpacing: 14, children: [
          NBtn(label: 'كمّل للموقع', kind: BtnKind.yellow, onTap: () => goTo(context, widget.next)),
          NBtn(label: 'ملفي الشخصي', kind: BtnKind.outline, outlineColor: pal.fg, onTap: () => goTo(context, '/profile')),
          NBtn(label: 'تسجيل الخروج', kind: BtnKind.outline, outlineColor: pal.fg, onTap: () => app.signOut()),
        ]),
      ]);
    } else {
      content = Column(key: const ValueKey('forms'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker(_signup ? 'حساب جديد' : 'أهلًا بيك'),
        Heading(_signup ? 'اعمل حسابك' : 'ادخل على حسابك', size: h1, bottom: 2),
        Text(_signup ? 'دقيقة واحدة، وتبقى جاهز تكمّل قراءتك من أي مكان وقفت عنده.' : 'كمّل قراءة العدد من آخر صفحة وصلتلها.', style: bodyStyle(pal.muted, 16.8, height: 1.8)),
        _AuthTabs(signup: _signup, onChange: _setMode),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: kEase,
          alignment: Alignment.topCenter,
          child: _msg == null
              ? const SizedBox(width: double.infinity)
              : Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(color: _msgKind == 'ok' ? pal.y : pal.accent, borderRadius: BorderRadius.circular(16), border: Border.all(color: _msgKind == 'ok' ? pal.y : pal.accent, width: 3)),
                  child: Text.rich(TextSpan(style: bodyStyle(_msgKind == 'ok' ? kDeepGreen : pal.onAccent, 16.8, w: FontWeight.w500, height: 1.7), children: [
                    TextSpan(text: _msg),
                    if (_msgLink != null) ...[
                      const TextSpan(text: ' '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Tap(
                          onTap: () {
                            _lEmail.text = _sEmail.text;
                            _setMode(false);
                          },
                          label: _msgLink,
                          builder: (c, s) => Text(_msgLink!, style: bodyStyle(pal.onAccent, 16.8, w: FontWeight.w700, height: 1.7).copyWith(decoration: TextDecoration.underline, decorationColor: pal.onAccent)),
                        ),
                      ),
                    ],
                  ])),
                ),
        ),
        AnimatedCrossFade(
          duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 350),
          sizeCurve: kEase,
          crossFadeState: _signup ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          firstChild: _loginForm(pal),
          secondChild: _signupForm(pal),
        ),
        if (app.auth.canSocial) ...[
          const SizedBox(height: 24),
          SocialSection(busy: _socialBusy, onTap: _social),
        ],
      ]);
    }

    final card = Container(
      padding: EdgeInsets.fromLTRB(wide ? 34 : 20, wide ? 34 : 26, wide ? 34 : 20, wide ? 28 : 22),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(wide ? 28 : 24), border: Border.all(color: pal.line, width: 3), boxShadow: [BoxShadow(color: pal.shadow, offset: const Offset(8, 8))]),
      child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: content),
    );

    final side = Container(
      constraints: const BoxConstraints(minHeight: 440),
      padding: const EdgeInsets.fromLTRB(28, 84, 28, 52),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), gradient: RadialGradient(center: const Alignment(-.4, -.6), radius: 1.1, colors: [pal.g2, pal.g], stops: const [0, .7])),
      child: ExcludeSemantics(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Fan(images: ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c4.jpg'], float: true, scale: 1.1),
          const SizedBox(height: 26),
          Text.rich(
            TextSpan(style: headStyle(pal.cr, (context.vw * .034).clamp(32.0, 46.4), height: 1.4), children: const [
              TextSpan(text: 'الاختلاف '),
              TextSpan(text: 'لا يعني', style: TextStyle(color: Color(0xFFFF8A6B))),
              TextSpan(text: ' العجز.'),
            ]),
            textAlign: TextAlign.center,
          ),
        ]),
      ),
    );

    return SiteScaffold(
      page: 'login',
      footer: false,
      access: false,
      progress: false,
      children: [
        ClipRect(
          child: Stack(children: [
            Positioned.fill(child: _Bubbles(pal: pal)),
            Container(
              constraints: BoxConstraints(minHeight: minH),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(vertical: wide ? 48 : 28),
              child: W(
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        SizedBox(width: 520, child: Rise(delayMs: 0, dy: 34, ms: 800, child: card)),
                        const SizedBox(width: 48),
                        Expanded(child: Rise(delayMs: 150, dy: 34, ms: 900, child: side)),
                      ])
                    : Rise(delayMs: 0, dy: 34, ms: 800, child: card),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _loginForm(Pal pal) => Shake(
        key: _shakeL,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AuthField(key: _kLEmail, label: 'الإيميل', controller: _lEmail, rule: _ruleEmail, ltr: true, keyboard: TextInputType.emailAddress, onEdit: _clearMsg, hints: const [AutofillHints.email]),
          AuthField(key: _kLPass, label: 'كلمة السر', controller: _lPass, rule: _rulePassLogin, ltr: true, password: true, onEdit: _clearMsg, onSubmit: _submitLogin, hints: const [AutofillHints.password]),
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 8, children: [
            _Check(label: 'خليني مسجّل دخول', value: _rememberL, onChanged: (v) => setState(() => _rememberL = v)),
            if (context.app.auth.canReset)
              Tap(onTap: _forgot, label: 'نسيت كلمة السر؟', builder: (c, s) => Text('نسيت كلمة السر؟', style: bodyStyle(pal.link, 15.7, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline, decorationColor: pal.link))),
          ]),
          const SizedBox(height: 14),
          NBtn(label: _busy ? 'لحظة…' : 'ادخل', kind: BtnKind.yellow, full: true, loading: _busy, onTap: _submitLogin),
        ]),
      );

  Widget _signupForm(Pal pal) {
    const meterColors = [Color(0xFFC0392B), Color(0xFFD9822B), Color(0xFFD4A300), Color(0xFF2F9E6B), Color(0xFF1F8F5F)];
    const labels = ['ضعيفة', 'مقبولة', 'كويسة', 'قوية', 'قوية جدًا'];
    return Shake(
      key: _shakeS,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AuthField(key: _kSName, label: 'الاسم', controller: _sName, rule: _ruleName, onEdit: _clearMsg, hints: const [AutofillHints.name]),
        AuthField(key: _kSEmail, label: 'الإيميل', controller: _sEmail, rule: _ruleEmail, ltr: true, keyboard: TextInputType.emailAddress, onEdit: _clearMsg, hints: const [AutofillHints.email]),
        AuthField(
          key: _kSPass,
          label: 'كلمة السر',
          labelHint: '(٨ حروف على الأقل)',
          controller: _sPass,
          rule: _rulePassNew,
          ltr: true,
          password: true,
          onEdit: _clearMsg,
          onChanged: _calcStrength,
          below: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                height: 6,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(99)),
                child: AnimatedFractionallySizedBox(
                  alignment: Alignment.centerRight,
                  duration: const Duration(milliseconds: 450),
                  curve: kEase,
                  widthFactor: _strength < 0 ? 0 : (_strength + 1) / 5,
                  heightFactor: 1,
                  child: AnimatedContainer(duration: const Duration(milliseconds: 300), decoration: BoxDecoration(color: meterColors[_strength < 0 ? 0 : _strength], borderRadius: BorderRadius.circular(99))),
                ),
              ),
              SizedBox(height: 22, child: Text(_strength < 0 ? '' : labels[_strength], style: bodyStyle(pal.fg, 15.2, w: FontWeight.w700, height: 1.4))),
            ]),
          ),
        ),
        AuthField(
          key: _kSPass2,
          label: 'تأكيد كلمة السر',
          controller: _sPass2,
          rule: (v) => v.isEmpty ? 'أكّد كلمة السر.' : (v != _sPass.text ? 'كلمتين السر مش زي بعض.' : ''),
          ltr: true,
          password: true,
          onEdit: _clearMsg,
          onSubmit: _submitSignup,
          hints: const [AutofillHints.newPassword],
        ),
        _Check(label: 'خليني مسجّل دخول', value: _rememberS, onChanged: (v) => setState(() => _rememberS = v)),
        const SizedBox(height: 14),
        NBtn(label: _busy ? 'لحظة…' : 'اعمل الحساب', kind: BtnKind.yellow, full: true, loading: _busy, onTap: _submitSignup),
      ]),
    );
  }
}

// ===================== حقل إدخال =====================
class AuthField extends StatefulWidget {
  const AuthField({super.key, required this.label, required this.controller, required this.rule, this.labelHint, this.ltr = false, this.password = false, this.keyboard, this.onEdit, this.onChanged, this.onSubmit, this.below, this.hints});
  final String label;
  final String? labelHint;
  final TextEditingController controller;
  final String Function(String) rule;
  final bool ltr, password;
  final TextInputType? keyboard;
  final VoidCallback? onEdit, onSubmit;
  final ValueChanged<String>? onChanged;
  final Widget? below;
  final Iterable<String>? hints;
  @override
  State<AuthField> createState() => AuthFieldState();
}

class AuthFieldState extends State<AuthField> {
  final _focus = FocusNode();
  String _err = '';
  bool _touched = false, _show = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      setState(() {});
      if (!_focus.hasFocus && (widget.controller.text.isNotEmpty || _touched)) validate();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// بيرجّع رسالة الخطأ، أو null لو الحقل سليم
  String? validate() {
    final t = widget.rule(widget.controller.text);
    setState(() => _err = t);
    return t.isEmpty ? null : t;
  }

  void requestFocus() => _focus.requestFocus();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final focused = _focus.hasFocus;
    final invalid = _err.isNotEmpty;
    final input = Directionality(
      textDirection: widget.ltr ? TextDirection.ltr : TextDirection.rtl,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: kEase,
        transform: Matrix4.translationValues(0, focused ? -1 : 0, 0),
        decoration: BoxDecoration(
          color: pal.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: (invalid || focused) ? pal.accent : pal.line, width: 3),
          boxShadow: focused ? [BoxShadow(color: alpha(pal.y, .55), spreadRadius: 5)] : null,
        ),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              obscureText: widget.password && !_show,
              keyboardType: widget.keyboard,
              autofillHints: widget.hints,
              enableSuggestions: !widget.password,
              autocorrect: false,
              cursorColor: pal.accent,
              style: bodyStyle(pal.fg, 16.8, w: FontWeight.w500, height: 1.4),
              textInputAction: widget.onSubmit != null ? TextInputAction.done : TextInputAction.next,
              onSubmitted: (_) => widget.onSubmit?.call(),
              onChanged: (v) {
                _touched = true;
                if (invalid) validate();
                widget.onEdit?.call();
                widget.onChanged?.call(v);
              },
              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
            ),
          ),
          if (widget.password)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Tap(
                onTap: () => setState(() => _show = !_show),
                label: _show ? 'إخفاء كلمة السر' : 'إظهار كلمة السر',
                radius: 40,
                selected: _show,
                builder: (c, s) => Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: s.hover ? pal.bgAlt : const Color(0x00000000)),
                  child: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 22, color: s.hover ? pal.fg : pal.muted),
                ),
              ),
            ),
        ]),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.6), children: [
          TextSpan(text: widget.label),
          if (widget.labelHint != null) TextSpan(text: ' ${widget.labelHint}', style: bodyStyle(pal.muted, 14.4, height: 1.6)),
        ])),
        const SizedBox(height: 6),
        input,
        if (widget.below != null) widget.below!,
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: kEase,
          alignment: Alignment.topCenter,
          child: invalid ? Padding(padding: const EdgeInsets.only(top: 6), child: Text(_err, style: bodyStyle(pal.accent, 15.2, w: FontWeight.w500, height: 1.5))) : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

// ===================== تابات الدخول / حساب جديد =====================
class _AuthTabs extends StatelessWidget {
  const _AuthTabs({required this.signup, required this.onChange});
  final bool signup;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget tab(String t, bool isSignup) => Expanded(
          child: Tap(
            onTap: () => onChange(isSignup),
            label: t,
            selected: signup == isSignup,
            builder: (c, s) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
              child: Center(child: AnimatedDefaultTextStyle(duration: const Duration(milliseconds: 250), style: bodyStyle(signup == isSignup ? kDeepGreen : pal.fg, 16, w: FontWeight.w700, height: 1.5), child: Text(t))),
            ),
          ),
        );
    return Focus(
      onKeyEvent: (n, e) {
        if (e is KeyDownEvent && (e.logicalKey == LogicalKeyboardKey.arrowLeft || e.logicalKey == LogicalKeyboardKey.arrowRight)) {
          onChange(!signup);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 18),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(99)),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: signup ? Alignment.centerLeft : Alignment.centerRight,
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 500),
              curve: kSpring,
              child: FractionallySizedBox(widthFactor: .5, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(99)))),
            ),
          ),
          Row(children: [tab('تسجيل الدخول', false), tab('حساب جديد', true)]),
        ]),
      ),
    );
  }
}

// ===================== خانة اختيار =====================
class _Check extends StatelessWidget {
  const _Check({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Tap(
      onTap: () => onChanged(!value),
      label: label,
      selected: value,
      radius: 10,
      builder: (c, s) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedScale(
            scale: s.down ? .9 : 1,
            duration: const Duration(milliseconds: 250),
            curve: kSpring,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: value ? pal.y : const Color(0x00000000), borderRadius: BorderRadius.circular(7), border: Border.all(color: value ? pal.y : pal.line, width: 3)),
              child: AnimatedScale(scale: value ? 1 : 0, duration: const Duration(milliseconds: 250), curve: kSpring, child: const Icon(Icons.check, size: 14, color: kDeepGreen)),
            ),
          ),
          const SizedBox(width: 10),
          Text(label, style: bodyStyle(pal.fg, 16, height: 1.6)),
        ]),
      ),
    );
  }
}

// ===================== علامة الصح بعد النجاح =====================
class _DoneMark extends StatelessWidget {
  const _DoneMark();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: context.reduceMotion ? 1.0 : 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1150),
      builder: (c, t, _) => SizedBox(width: 104, height: 104, child: CustomPaint(painter: _DonePainter(t, pal.y, pal.accent))),
    );
  }
}

class _DonePainter extends CustomPainter {
  _DonePainter(this.t, this.c1, this.c2);
  final double t;
  final Color c1, c2;
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 52;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final circle = Path()..addOval(Rect.fromCircle(center: Offset(26 * k, 26 * k), radius: 23 * k));
    final check = Path()
      ..moveTo(15 * k, 27 * k)
      ..lineTo(23 * k, 35 * k)
      ..lineTo(38 * k, 18 * k);
    void draw(Path p, double prog, Paint paint) {
      for (final m in p.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * prog.clamp(0.0, 1.0)), paint);
      }
    }

    draw(circle, t / .565, stroke..color = c1..strokeWidth = 4 * k);
    draw(check, (t - .43) / .35, stroke..color = c2..strokeWidth = 5 * k);
  }

  @override
  bool shouldRepaint(_DonePainter o) => o.t != t;
}

// ===================== فقاعات الخلفية =====================
class _Bubbles extends StatefulWidget {
  const _Bubbles({required this.pal});
  final Pal pal;
  @override
  State<_Bubbles> createState() => _BubblesState();
}

class _BubblesState extends State<_Bubbles> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 16));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !context.reduceMotion) {
      _started = true;
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: IgnorePointer(
          child: LayoutBuilder(builder: (c, k) {
            Widget dot(double size, Color col, double phase) => AnimatedBuilder(
                  animation: _c,
                  builder: (c, _) {
                    final t = Curves.easeInOut.transform((_c.value + phase) % 1.0);
                    return Transform.translate(offset: Offset(18 * t, -26 * t), child: Transform.scale(scale: 1 + .06 * t, child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: alpha(col, .22)))));
                  },
                );
            return Stack(children: [
              Positioned(top: -90, right: -80, child: dot(340, widget.pal.y, 0)),
              Positioned(bottom: -70, right: k.maxWidth * .3, child: dot(240, widget.pal.coral, .3)),
              Positioned(top: k.maxHeight * .3, right: -50, child: dot(160, widget.pal.g2, .55)),
            ]);
          }),
        ),
      );
}
