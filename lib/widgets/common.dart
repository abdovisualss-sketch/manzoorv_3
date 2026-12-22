// الهيدر والفوتر وأدوات الإتاحة والأزرار والتخطيط: المشترك بين كل الصفحات
import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../responsive.dart';
import '../services/pdf.dart';
import '../theme.dart';
import 'fx.dart';
import 'glossary_text.dart';
import 'site_search.dart';
import 'subscribe.dart';

extension Ctx on BuildContext {
  AppController get app => AppScope.of(this);
  Pal get pal => AppScope.of(this).pal;
  double get vw => MediaQuery.of(this).size.width;
  bool get reduceMotion => MediaQuery.of(this).disableAnimations || AppScope.of(this).reduceMotion;
}

/// true على تطبيق الموبايل (أندرويد / آيفون) بس. الويب والويندوز بيفضلوا على تخطيط الموقع.
bool get kIsApp => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

// ===================== التنقل =====================
class ReaderArgs {
  const ReaderArgs({this.issue = 1, this.page});
  final int issue;
  final int? page; // رقم الصفحة (بيبدأ من ١)، زي read.html#p4
}

void goTo(BuildContext context, String route, {Object? args}) {
  final nav = Navigator.of(context);
  if (route == '/') {
    nav.popUntil((r) => r.isFirst);
  } else {
    nav.pushNamedAndRemoveUntil(route, (r) => r.isFirst, arguments: args);
  }
}

// الصفحات اللي إشعار (جهاز أو داخلي) يقدر يفتحها
const _openable = {'/', '/read', '/issues', '/activities', '/download', '/why', '/myths', '/team', '/settings', '/notifications', '/surveys'};

/// بيفتح صفحة من إشعار جهاز من غير BuildContext (عن طريق navKey بتاع التطبيق)
void openRoute(NavigatorState nav, String? route, {int? issue}) {
  if (route == null || !_openable.contains(route)) return;
  if (route == '/') {
    nav.popUntil((r) => r.isFirst);
  } else {
    nav.pushNamedAndRemoveUntil(route, (r) => r.isFirst, arguments: route == '/read' ? ReaderArgs(issue: issue ?? 1) : null);
  }
}

void goSection(BuildContext context, String id) {
  final app = context.app;
  goTo(context, '/');
  app.requestSection(id);
}

String routeForPage(String page) => switch (page) {
      'why' => '/why',
      'myths' => '/myths',
      'team' => '/team',
      'issues' => '/issues',
      'activities' => '/activities',
      'download' => '/download',
      'read' => '/read',
      'profile' => '/profile',
      'settings' => '/settings',
      'notifications' => '/notifications',
      'users' => '/users',
      'glossary' => '/glossary',
      'surveys' => '/surveys',
      _ => '/',
    };

// ===================== تفاعل (hover / focus / press) =====================
class TapState {
  const TapState(this.hover, this.focus, this.down);
  final bool hover, focus, down;
}

class Tap extends StatefulWidget {
  const Tap({super.key, required this.onTap, required this.builder, this.label, this.radius = 99, this.selected});
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, TapState s) builder;
  final String? label;
  final double radius;
  final bool? selected;
  @override
  State<Tap> createState() => _TapStateW();
}

class _TapStateW extends State<Tap> {
  bool _hover = false, _focus = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final pal = context.pal;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      selected: widget.selected,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap?.call();
            return null;
          }),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: on ? (_) => setState(() => _down = true) : null,
          onTapUp: on ? (_) => setState(() => _down = false) : null,
          onTapCancel: on ? () => setState(() => _down = false) : null,
          onTap: widget.onTap,
          child: Container(
            foregroundDecoration: _focus ? BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: Border.all(color: pal.y, width: 3)) : null,
            child: widget.builder(context, TapState(_hover && on, _focus, _down)),
          ),
        ),
      ),
    );
  }
}

class HoverBuilder extends StatefulWidget {
  const HoverBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, bool hover) builder;
  @override
  State<HoverBuilder> createState() => _HoverBuilderState();
}

class _HoverBuilderState extends State<HoverBuilder> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _h = true),
        onExit: (_) => setState(() => _h = false),
        child: widget.builder(context, _h),
      );
}

// ===================== أزرار =====================
enum BtnKind { accent, yellow, outline, coral }

class NBtn extends StatelessWidget {
  const NBtn({super.key, required this.label, required this.onTap, this.icon, this.kind = BtnKind.accent, this.small = false, this.full = false, this.loading = false, this.outlineColor});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final BtnKind kind;
  final bool small, full, loading;
  final Color? outlineColor;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    late Color bg, fg, border;
    Color? shadow;
    switch (kind) {
      case BtnKind.accent:
        bg = pal.accent; fg = pal.onAccent; border = pal.accent; shadow = pal.y;
      case BtnKind.yellow:
        bg = pal.y; fg = kDeepGreen; border = pal.y; shadow = pal.coral;
      case BtnKind.coral:
        bg = pal.coral; fg = kDeepGreen; border = pal.coral; shadow = pal.y;
      case BtnKind.outline:
        bg = const Color(0x00000000); fg = outlineColor ?? pal.fg; border = fg; shadow = null;
    }
    final sh = small ? 3.0 : 4.0;
    return Tap(
      onTap: loading ? null : onTap,
      label: label,
      builder: (c, s) {
        final off = s.down ? const Offset(3, 3) : (s.hover ? const Offset(-2, -3) : Offset.zero);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: kSpring,
          transform: Matrix4.translationValues(off.dx, off.dy, 0),
          padding: EdgeInsets.symmetric(horizontal: small ? 18 : 26, vertical: small ? 6 : 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: border, width: 3),
            boxShadow: shadow == null ? null : [BoxShadow(color: shadow, offset: s.down ? const Offset(1, 1) : Offset(sh, sh))],
          ),
          child: Row(
            mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 3, color: fg)),
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 8),
              ],
              Text(label, style: bodyStyle(fg, small ? 15.2 : 16.8, w: FontWeight.w700, height: 1.5)),
            ],
          ),
        );
      },
    );
  }
}

class IconCircle extends StatelessWidget {
  const IconCircle({super.key, required this.icon, required this.label, required this.onTap, this.size = 42, this.selected, this.turns = 0, this.ink});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size, turns;
  final bool? selected;
  final Color? ink; // لون الحد والأيقونة وهي هادية (الافتراضي: كريمي للخلفيات الغامقة)

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final base = ink ?? pal.cr;
    return Tooltip(
      message: label,
      child: Tap(
        onTap: onTap,
        label: label,
        radius: size,
        selected: selected,
        builder: (c, s) {
          final hot = s.hover || selected == true;
          return Opacity(
            opacity: onTap == null ? .3 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, color: hot ? pal.y : const Color(0x00000000), border: Border.all(color: hot ? pal.y : base, width: 2)),
              child: AnimatedRotation(
                turns: turns,
                duration: const Duration(milliseconds: 700),
                curve: kSpring,
                child: Icon(icon, size: 21, color: hot ? pal.g : base, textDirection: TextDirection.ltr),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ===================== زجاج =====================
/// طبقة زجاج: بتعمل blur للي وراها + لون أبيض شفاف + حد رفيع (بتتستخدم في الوضع الفاتح)
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 0, this.blur = 18, this.tint, this.border, this.padding});
  final Widget child;
  final double radius, blur;
  final Color? tint;
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final br = radius > 0 ? BorderRadius.circular(radius) : null;
    return ClipRRect(
      borderRadius: br ?? BorderRadius.zero,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(color: tint ?? alpha(const Color(0xFFFFFFFF), .5), borderRadius: br, border: border),
          child: child,
        ),
      ),
    );
  }
}

// ===================== تخطيط =====================
class W extends StatelessWidget {
  const W({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1140), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: child)),
      );
}

class Section extends StatelessWidget {
  const Section({super.key, required this.child, this.alt = false, this.color, this.padding});
  final Widget child;
  final bool alt;
  final Color? color;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      width: double.infinity,
      color: color ?? (alt ? pal.bgAlt : null),
      padding: padding ?? EdgeInsets.symmetric(vertical: context.vw <= 760 ? 60 : 84),
      child: W(child: child),
    );
  }
}

/// عمودين على الشاشة العريضة، وعمود واحد على الصغيرة (.split)
class SplitLayout extends StatelessWidget {
  const SplitLayout({super.key, required this.first, required this.second, this.flexFirst = 125, this.flexSecond = 75});
  final Widget first, second;
  final int flexFirst, flexSecond;
  @override
  Widget build(BuildContext context) {
    if (context.vw > 760) {
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(flex: flexFirst, child: first),
        const SizedBox(width: 44),
        Expanded(flex: flexSecond, child: second),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, const SizedBox(height: 44), second]);
  }
}

/// شبكة تلقائية (auto-fill / auto-fit) بارتفاع موحّد للصف
class AutoGrid extends StatelessWidget {
  const AutoGrid({super.key, required this.minWidth, required this.children, this.gap = 24, this.fit = false, this.cols});
  final double minWidth, gap;
  final List<Widget> children;
  final bool fit; // true = auto-fit (العناصر القليلة بتتمدّد)
  final int? cols;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        var n = cols ?? ((c.maxWidth + gap) / (minWidth + gap)).floor();
        if (n < 1) n = 1;
        if (fit && n > children.length) n = max(1, children.length);
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += n) {
          final slice = children.sublist(i, min(i + n, children.length));
          rows.add(IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = 0; j < n; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < slice.length ? slice[j] : const SizedBox()),
              ],
            ]),
          ));
          if (i + n < children.length) rows.add(SizedBox(height: gap));
        }
        return Column(children: rows);
      });
}

// ===================== نصوص =====================
class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.center = false});
  final String text;
  final bool center;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Align(
          alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
          child: Transform.rotate(
            angle: -2 * pi / 180,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: context.pal.y, borderRadius: BorderRadius.circular(99)),
              child: Text(text, style: bodyStyle(kDeepGreen, 16, w: FontWeight.w700, height: 1.8)),
            ),
          ),
        ),
      );
}

/// عنوان بخط بانوراما. الكلمة اللي بين نجمتين *كده* بتتظلّل بالأصفر
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size, this.color, this.align = TextAlign.start, this.height = 1.45, this.bottom = 6});
  final String text;
  final double? size, bottom;
  final Color? color;
  final TextAlign align;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final s = size ?? (context.vw * .052).clamp(33.6, 56.0);
    final parts = text.split('*');
    return Padding(
      padding: EdgeInsets.only(bottom: bottom ?? 0),
      child: Text.rich(
        TextSpan(
          style: headStyle(color ?? pal.fg, s, height: height),
          children: [
            for (var i = 0; i < parts.length; i++)
              if (i.isEven)
                TextSpan(text: parts[i])
              else
                WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: PopMark(parts[i], size: s)),
          ],
        ),
        textAlign: align,
      ),
    );
  }
}

class Prose extends StatelessWidget {
  const Prose(this.text, {super.key, this.size, this.color, this.w = FontWeight.w400, this.spans, this.maxWidth = 736, this.bottom = 16});
  final String text;
  final List<InlineSpan>? spans;
  final double? size, bottom;
  final double maxWidth;
  final Color? color;
  final FontWeight w;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final base = size ?? (context.vw <= 760 ? 16.8 : 17.6);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom ?? 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          // المصطلحات اللي في القاموس (الإتاحة الرقمية، التوحد…) بتتنقّط وتتفتح بالضغط
          child: GlossaryRich(TextSpan(text: spans == null ? text : null, children: spans, style: bodyStyle(color ?? pal.fg, base, w: w))),
        ),
      ),
    );
  }
}

TextSpan boldSpan(String t) => TextSpan(text: t, style: const TextStyle(fontWeight: FontWeight.w700));

/// بطاقة بحدود سميكة وظل صلب (.box)
class NBox extends StatelessWidget {
  const NBox({super.key, required this.child, this.color, this.radius = 24, this.padding = const EdgeInsets.fromLTRB(28, 26, 28, 26), this.shadowColor, this.shadowOffset = const Offset(6, 6), this.lift = 0, this.dashed = false});
  final Widget child;
  final Color? color, shadowColor;
  final double radius, lift;
  final EdgeInsets padding;
  final Offset shadowOffset;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return HoverBuilder(builder: (c, hover) {
      final up = hover && lift > 0;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: kEase,
        transform: Matrix4.translationValues(0, up ? -lift : 0, 0),
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? pal.card,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: pal.line, width: 3),
          boxShadow: dashed ? null : [BoxShadow(color: shadowColor ?? pal.shadow, offset: up ? Offset(shadowOffset.dx + 3, shadowOffset.dy + 5) : shadowOffset)],
        ),
        child: child,
      );
    });
  }
}

/// صورة بحدود وظل وميل خفيف (.pic)، بتتعدّل لما الماوس يعدّي عليها
class PicFrame extends StatelessWidget {
  const PicFrame({super.key, required this.asset, required this.alt, this.rotate = 2, this.shadowOffset = const Offset(-10, 10), this.shadowColor, this.maxWidth = 360, this.radius = 22});
  final String asset, alt;
  final double rotate, maxWidth, radius;
  final Offset shadowOffset;
  final Color? shadowColor;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return HoverBuilder(
      builder: (c, hover) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: hover ? 0.0 : rotate),
            duration: const Duration(milliseconds: 350),
            curve: kEase,
            builder: (c, a, ch) => Transform.rotate(angle: a * pi / 180, child: ch),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: pal.line, width: 3),
                boxShadow: [BoxShadow(color: shadowColor ?? pal.shadow, offset: shadowOffset)],
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(radius - 3), child: Image.asset(asset, fit: BoxFit.fitWidth, width: double.infinity, semanticLabel: alt)),
            ),
          ),
        ),
      ),
    );
  }
}

// ===================== إشعار صغير =====================
void showToast(BuildContext context, String text) {
  final pal = context.pal;
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (c) => _ToastView(text: text, pal: pal, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _ToastView extends StatefulWidget {
  const _ToastView({required this.text, required this.pal, required this.onDone});
  final String text;
  final Pal pal;
  final VoidCallback onDone;
  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), reverseDuration: const Duration(milliseconds: 300));

  @override
  void initState() {
    super.initState();
    _c.forward();
    Future.delayed(const Duration(milliseconds: 3200), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final t = widget.pal;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 26 + bottom + (MediaQuery.of(context).size.width <= 760 ? 72 : 0), // فوق الشريط السفلي على الموبايل
      child: IgnorePointer(
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (c, ch) {
              final v = CurvedAnimation(parent: _c, curve: kSpring, reverseCurve: kEase).value;
              return Opacity(opacity: _c.value.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: Transform.scale(scale: .92 + .08 * v, child: ch)));
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .9),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                decoration: BoxDecoration(color: t.g, borderRadius: BorderRadius.circular(99), border: Border.all(color: t.y, width: 2)),
                child: Text(widget.text, style: bodyStyle(t.cr, 16.8, w: FontWeight.w500, height: 1.7)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ===================== الهيدر =====================
class _NavItem {
  const _NavItem(this.label, this.page, this.route);
  final String label, page, route;
}

// اللوجو بحبر غامق (أخضر + كورال) للهيدر الزجاج في الوضع الفاتح.
// حط الملف في assets/images/ (kLogo العادي حروفه فاتحة للخلفيات الغامقة)
const kLogoOnLight = 'assets/images/logo_light.png';

// كل عنوان في الهيدر = صفحة لوحده
const _navItems = [
  _NavItem('الرئيسية', 'home', '/'),
  _NavItem('ليه منظور؟', 'why', '/why'),
  _NavItem('خدعوك فقالوا', 'myths', '/myths'),
  _NavItem('الفريق', 'team', '/team'),
  _NavItem('الأعداد', 'issues', '/issues'),
  _NavItem('الأنشطة', 'activities', '/activities'),
];

// بيظهر في قائمة الموبايل بس (لأن الشريط السفلي مفيهوش إعدادات)
const _settingsItem = _NavItem('الإعدادات', 'settings', '/settings');

// صفحة التنزيل: في صف الهيدر لما العرض يكفي (١٢٨٠+)، وفي القائمة المنسدلة والفوتر وقائمة الحساب دايمًا
const _downloadItem = _NavItem('حمّل التطبيق', 'download', '/download');

// قاموس منظور: في صف الهيدر لما العرض يكفي (١٢٨٠+)، وفي القائمة المنسدلة والفوتر دايمًا
const _glossaryItem = _NavItem('قاموس منظور', 'glossary', '/glossary');

class SiteHeader extends StatefulWidget {
  const SiteHeader({super.key, required this.page, this.progress, this.onSection});
  final String page;
  final ValueListenable<double>? progress;
  final void Function(String id)? onSection;
  @override
  State<SiteHeader> createState() => _SiteHeaderState();
}

class _SiteHeaderState extends State<SiteHeader> {
  bool _open = false;

  void _go(_NavItem it) {
    setState(() => _open = false);
    if (it.page == widget.page) {
      widget.onSection?.call('top'); // لو إنت فيها أصلًا: ارجع لأولها
      return;
    }
    goTo(context, it.route);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final w = context.vw;
    // مستويات العرض: كامل / قائمة منسدلة / موبايل
    final wideNav = w >= 1060, compact = w <= 760;
    // على الموبايل الجرس والحساب في الشريط السفلي، فمنكرّرهمش هنا والقائمة بتشيل الصفحات اللي فيه
    final tabs = ShellInfo.bottomBarOf(context);
    final menuItems = tabs ? [for (final it in _navItems) if (!const {'home', 'issues', 'activities'}.contains(it.page)) it, _glossaryItem, _downloadItem, _settingsItem] : <_NavItem>[..._navItems, _glossaryItem, _downloadItem];
    final top = MediaQuery.of(context).padding.top;
    // الوضع الفاتح: زجاج شفاف بنص غامق. باقي الأوضاع: أخضر غامق بنص كريمي زي ما كان
    final glass = pal.glass;
    final ink = glass ? pal.fg : pal.cr;
    final hotInk = glass ? pal.accent : pal.y;
    final hotBg = glass ? alpha(pal.g, .10) : alpha(const Color(0xFFFFFFFF), .14);

    Widget navLink(_NavItem it, {bool big = false}) => Tap(
          onTap: () => _go(it),
          label: it.label,
          builder: (c, s) {
            final hot = s.hover || it.page == widget.page;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: EdgeInsets.symmetric(horizontal: big ? 14 : 12, vertical: big ? 12 : 6),
              decoration: BoxDecoration(color: hot ? hotBg : const Color(0x00000000), borderRadius: BorderRadius.circular(99)),
              child: Text(it.label, style: bodyStyle(hot ? hotInk : ink, big ? 17.6 : 16, w: FontWeight.w500, height: 1.5)),
            );
          },
        );

    final logo = Tap(
      onTap: () => widget.page == 'home' && widget.onSection != null ? widget.onSection!('top') : goTo(context, '/'),
      label: 'منظور — الرئيسية',
      // الزجاج الفاتح: لوجو بحبر غامق. باقي الأوضاع: اللوجو الفاتح زي ما كان
      builder: (c, s) => Image.asset(glass ? kLogoOnLight : kLogo, height: compact ? 34 : 42, semanticLabel: 'منظور — الاختلاف لا يعني العجز'),
    );

    final tools = Row(mainAxisSize: MainAxisSize.min, children: [
      IconCircle(icon: Icons.search, label: 'بحث', ink: ink, onTap: () => showSiteSearch(context)),
      const SizedBox(width: 8),
      if (!tabs) ...[
        _BellButton(page: widget.page, ink: ink),
        if (!compact) ...[const SizedBox(width: 8), _ThemeButton(ink: ink)],
        const SizedBox(width: 8),
        _Acct(page: widget.page, ink: ink),
      ],
      if (!wideNav) ...[
        if (!tabs) const SizedBox(width: 8),
        IconCircle(icon: _open ? Icons.close : Icons.menu, label: 'القائمة', selected: _open, ink: ink, onTap: () => setState(() => _open = !_open)),
      ],
    ]);

    final bar = Container(
      decoration: BoxDecoration(
        color: glass ? alpha(pal.bg, .58) : pal.g,
        border: glass ? Border(bottom: BorderSide(color: alpha(pal.line, .14), width: 1)) : null,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: top),
        SizedBox(
          height: 68,
          child: Stack(children: [
            Positioned.fill(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 22),
                    child: Row(children: [
                      logo,
                      const Spacer(),
                      if (wideNav) ...[
                        Row(children: [for (final it in <_NavItem>[..._navItems, if (w >= 1280) ...[_glossaryItem, _downloadItem]]) navLink(it)]),
                        const SizedBox(width: 14),
                      ],
                      tools,
                    ]),
                  ),
                ),
              ),
            ),
            if (widget.progress != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: widget.progress!,
                    builder: (c, v, _) => Align(alignment: Alignment.centerRight, child: FractionallySizedBox(widthFactor: v, child: Container(color: glass ? pal.accent : pal.y))),
                  ),
                ),
              ),
          ]),
        ),
        if (!wideNav)
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: kEase,
            alignment: Alignment.topCenter,
            child: _open
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: glass ? alpha(pal.fg, .12) : alpha(const Color(0xFFFFFFFF), .15), width: 2))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final it in menuItems) navLink(it, big: true),
                      if (compact) ...[
                        const SizedBox(height: 8),
                        Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [_ThemeTextButton(ink: ink)]),
                      ],
                    ]),
                  )
                : const SizedBox(width: double.infinity),
          ),
      ]),
    );
    // blur للخلفية الملوّنة اللي ورا الهيدر (في SiteScaffold)
    return glass ? ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: bar)) : bar;
  }
}

/// جرس الإشعارات + عدّاد «جديد»
class _BellButton extends StatelessWidget {
  const _BellButton({required this.page, required this.ink});
  final String page;
  final Color ink;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final n = context.app.unread;
    return Stack(clipBehavior: Clip.none, children: [
      IconCircle(
        icon: n > 0 ? Icons.notifications_active_outlined : Icons.notifications_none,
        label: n > 0 ? 'الإشعارات: ${arNum(n)} جديد' : 'الإشعارات',
        selected: page == 'notifications' ? true : null,
        ink: ink,
        onTap: () => goTo(context, '/notifications'),
      ),
      if (n > 0)
        PositionedDirectional(
          top: -4,
          end: -4,
          child: IgnorePointer(
            child: Container(
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pal.coral, borderRadius: BorderRadius.circular(99), border: Border.all(color: pal.glass ? pal.bg : pal.g, width: 2)),
              child: Text(n > 9 ? '٩+' : arNum(n), style: bodyStyle(kDeepGreen, 12, w: FontWeight.w700, height: 1.3)),
            ),
          ),
        ),
    ]);
  }
}

class _ThemeButton extends StatefulWidget {
  const _ThemeButton({required this.ink});
  final Color ink;
  @override
  State<_ThemeButton> createState() => _ThemeButtonState();
}

class _ThemeButtonState extends State<_ThemeButton> {
  int _turns = 0;
  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Builder(
      builder: (ctx) => IconCircle(
        icon: app.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        label: app.dark ? 'التبديل للوضع الفاتح' : 'التبديل للوضع الداكن',
        turns: _turns.toDouble(),
        ink: widget.ink,
        onTap: () {
          setState(() => _turns++);
          final box = ctx.findRenderObject() as RenderBox;
          switchThemeAnimated(ctx, box.localToGlobal(box.size.center(Offset.zero)));
        },
      ),
    );
  }
}

/// زرار الوضع الداكن/الفاتح جوه قائمة الموبايل
class _ThemeTextButton extends StatelessWidget {
  const _ThemeTextButton({required this.ink});
  final Color ink;
  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Builder(
      builder: (ctx) => NBtn(
        label: app.dark ? 'الوضع الفاتح' : 'الوضع الداكن',
        icon: app.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        kind: BtnKind.outline,
        outlineColor: ink,
        small: true,
        onTap: () {
          final box = ctx.findRenderObject() as RenderBox;
          switchThemeAnimated(ctx, box.localToGlobal(box.size.center(Offset.zero)));
        },
      ),
    );
  }
}

/// زرار الحساب: دايرة بتفتح قائمة (ملفي الشخصي / الإعدادات / الإشعارات / خروج)
class _Acct extends StatelessWidget {
  const _Acct({required this.page, required this.ink});
  final String page;
  final Color ink;

  Future<void> _menu(BuildContext context) async {
    final app = context.app;
    final pal = context.pal;
    final u = app.user;
    final box = context.findRenderObject() as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final pos = RelativeRect.fromRect(
      Rect.fromPoints(box.localToGlobal(Offset(0, box.size.height + 8), ancestor: overlay), box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay)),
      Offset.zero & overlay.size,
    );
    PopupMenuItem<String> item(String value, IconData ic, String label) => PopupMenuItem<String>(
          value: value,
          child: Row(children: [
            Icon(ic, size: 20, color: pal.fg),
            const SizedBox(width: 10),
            Text(label, style: bodyStyle(pal.fg, 16, w: FontWeight.w500, height: 1.5)),
          ]),
        );
    final r = await showMenu<String>(
      context: context,
      position: pos,
      color: pal.card,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: pal.line, width: 3)),
      items: [
        if (u != null)
          PopupMenuItem<String>(
            enabled: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(u.name, style: bodyStyle(pal.fg, 16.8, w: FontWeight.w700, height: 1.5)),
              Directionality(textDirection: TextDirection.ltr, child: Text(u.email, style: bodyStyle(pal.muted, 14.5, height: 1.6))),
            ]),
          ),
        if (u == null) item('login', Icons.login, 'تسجيل الدخول / حساب جديد') else item('profile', Icons.person_outline, 'ملفي الشخصي'),
        item('notifications', Icons.notifications_none, 'الإشعارات'),
        item('surveys', Icons.poll_outlined, 'الاستبانات'),
        item('download', Icons.file_download_outlined, 'حمّل التطبيق'),
        item('settings', Icons.settings_outlined, 'الإعدادات'),
        if (app.isOwner) item('users', Icons.groups_outlined, 'إدارة المستخدمين'),
        if (u != null)
          PopupMenuItem<String>(
            value: 'out',
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: pal.accent, borderRadius: BorderRadius.circular(99)),
              child: Text('تسجيل الخروج', textAlign: TextAlign.center, style: bodyStyle(pal.onAccent, 16, w: FontWeight.w700, height: 1.5)),
            ),
          ),
      ],
    );
    if (!context.mounted || r == null) return;
    switch (r) {
      case 'login':
        goTo(context, '/login', args: routeForPage(page));
      case 'out':
        await app.signOut();
      default:
        goTo(context, '/$r');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final u = context.app.user;
    final current = const {'profile', 'login', 'settings', 'users'}.contains(page);
    return Tap(
      onTap: () => _menu(context),
      label: u == null ? 'حسابي: تسجيل الدخول' : 'حسابي: ${u.name}',
      radius: 42,
      builder: (c, s) {
        final hot = s.hover || current;
        final inner = u == null
            ? Icon(Icons.person_outline, size: 21, color: hot ? pal.g : ink)
            : Text(u.name.isEmpty ? '' : u.name.substring(0, 1), style: headStyle(kDeepGreen, 19, height: 1));
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: u != null ? (s.hover ? pal.cr : pal.y) : (hot ? pal.y : const Color(0x00000000)),
            border: Border.all(color: hot || u != null ? pal.y : ink, width: 2),
          ),
          child: inner,
        );
      },
    );
  }
}

// ===================== الفوتر =====================
/// لوجو الجامعة ولوجو منظور جنب بعض (بيصغروا لوحدهم على الشاشات الضيقة)
Widget _footerLogos(double logo, double uni) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/images/university.png', height: uni, filterQuality: FilterQuality.medium, semanticLabel: 'كلية التربية، جامعة العاصمة'),
        const SizedBox(width: 24),
        Image.asset(kLogo, height: logo, semanticLabel: 'منظور'),
      ]),
    );

class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key});
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    // التطبيق: الشريط السفلي والقائمة فيهم كل الصفحات، فالفوتر سطرين بس من غير اشتراك ولينكات مكرّرة
    if (kIsApp) {
      return Container(
        width: double.infinity,
        color: pal.g,
        padding: EdgeInsets.fromLTRB(20, 28, 20, 24 + MediaQuery.of(context).padding.bottom),
        child: Column(children: [
          _footerLogos(44, 56),
          const SizedBox(height: 8),
          Text('كلية التربية · مشروع التخرج · عمل الفرقة الرابعة دفعة ٢٠٢٦/٢٠٢٧', textAlign: TextAlign.center, style: bodyStyle(pal.cr, 14, height: 1.7)),
          Text('© جميع الحقوق محفوظة لدى مجلة منظور', textAlign: TextAlign.center, style: bodyStyle(pal.cr, 14, height: 1.7)),
        ]),
      );
    }
    final u = context.app.user;
    Widget link(String t, VoidCallback f) => Tap(
          onTap: f,
          label: t,
          builder: (c, s) => Text(t, style: bodyStyle(pal.y, 17.6, height: 1.95).copyWith(decoration: TextDecoration.underline, decorationColor: pal.y)),
        );
    return Container(
      width: double.infinity,
      color: pal.g,
      padding: EdgeInsets.fromLTRB(20, 48, 20, 48 + MediaQuery.of(context).padding.bottom),
      child: Column(children: [
        // اشتراك سريع بالإيميل في كل الصفحات
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: const SubscribeCard(compact: true, onDark: true)),
        const SizedBox(height: 36),
        _footerLogos(70, 92),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 18, runSpacing: 6, children: [
          link('تصفّح العدد', () => goTo(context, '/read', args: const ReaderArgs())),
          link('تنزيل العدد (PDF)', () => downloadIssue(context, kIssues.first)),
          link('ليه منظور؟', () => goTo(context, '/why')),
          link('خدعوك فقالوا', () => goTo(context, '/myths')),
          link('الأعداد', () => goTo(context, '/issues')),
          link('الأنشطة', () => goTo(context, '/activities')),
          link('قاموس منظور', () => goTo(context, '/glossary')),
          link('حمّل التطبيق', () => goTo(context, '/download')),
          link('فريق العمل', () => goTo(context, '/team')),
          link('الإشعارات', () => goTo(context, '/notifications')),
          link('الإعدادات', () => goTo(context, '/settings')),
          link(u == null ? 'تسجيل الدخول' : 'ملفي الشخصي', () => goTo(context, u == null ? '/login' : '/profile')),
        ]),
        const SizedBox(height: 12),
        Text('كلية التربية · مشروع التخرج · عمل الفرقة الرابعة دفعة ٢٠٢٦/٢٠٢٧', textAlign: TextAlign.center, style: bodyStyle(pal.cr, 17.6, height: 1.95)),
        Text('© جميع الحقوق محفوظة لدى مجلة منظور', textAlign: TextAlign.center, style: bodyStyle(pal.cr, 17.6, height: 1.95)),
      ]),
    );
  }
}

// ===================== أدوات الإتاحة =====================
// على الشاشات الضيقة بتبقى دايرة صغيرة بتتفتح بالضغط، عشان ما تغطّيش على المحتوى.
// على الشاشات العريضة جدًا (فيها هامش فاضي) بتفضل مفتوحة.
class AccessBar extends StatefulWidget {
  const AccessBar({super.key});
  @override
  State<AccessBar> createState() => _AccessBarState();
}

class _AccessBarState extends State<AccessBar> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final alwaysOpen = context.vw >= 1360;
    Widget b(String label, Widget child, VoidCallback f, {bool? sel}) => Tap(
          onTap: f,
          label: label,
          selected: sel,
          builder: (c, s) => Container(
            constraints: const BoxConstraints(minWidth: 38),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: s.hover || sel == true ? pal.cr : pal.y, borderRadius: BorderRadius.circular(99)),
            child: child,
          ),
        );
    final TextStyle st = bodyStyle(kDeepGreen, 15.2, w: FontWeight.w700, height: 1.2);
    if (!alwaysOpen && !_open) {
      return Tooltip(
        message: 'أدوات الإتاحة',
        child: Tap(
          onTap: () => setState(() => _open = true),
          label: 'أدوات الإتاحة',
          builder: (c, s) => Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: pal.g, shape: BoxShape.circle, border: Border.all(color: pal.y, width: 2)),
            child: Icon(Icons.accessibility_new, size: 24, color: pal.y),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      label: 'أدوات الإتاحة',
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: pal.g, borderRadius: BorderRadius.circular(99), border: Border.all(color: pal.y, width: 2)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          b('تكبير الخط', Text('A+', style: st), () => app.bumpFont(10)),
          const SizedBox(width: 6),
          b('تصغير الخط', Text('A−', style: st), () => app.bumpFont(-10)),
          const SizedBox(width: 6),
          b('تباين عالٍ', const Icon(Icons.contrast, size: 20, color: kDeepGreen), app.toggleHc, sel: app.hc),
          if (!alwaysOpen) ...[
            const SizedBox(width: 6),
            b('قفل أدوات الإتاحة', const Icon(Icons.close, size: 20, color: kDeepGreen), () => setState(() => _open = false)),
          ],
        ]),
      ),
    );
  }
}

// ===================== هيكل الصفحة =====================
class SiteScaffold extends StatefulWidget {
  const SiteScaffold({super.key, required this.page, this.children = const [], this.fixed, this.controller, this.onSection, this.footer = true, this.access = true, this.progress = true, this.background});
  final String page;
  final List<Widget> children; // صفحة بتتمرّر
  final Widget? fixed; // صفحة ثابتة (القارئ)
  final ScrollController? controller;
  final void Function(String id)? onSection;
  final bool footer, access, progress;
  final Color? background;
  @override
  State<SiteScaffold> createState() => _SiteScaffoldState();
}

class _SiteScaffoldState extends State<SiteScaffold> {
  late final ScrollController _sc = widget.controller ?? ScrollController();
  final _prog = ValueNotifier<double>(0);
  final _scrolled = ValueNotifier<bool>(false);
  AppController? _app;

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_app == null) {
      _app = context.app;
      _app!.incoming.addListener(_onIncoming);
    }
  }

  // إشعار جديد وصل (عدد/نشاط/تحديث): بنظهره toast في الصفحة المفتوحة بس
  void _onIncoming() {
    final n = _app?.incoming.value;
    if (n == null || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _app!.incoming.value = null;
    showToast(context, '${n.kind.label}: ${n.title}');
  }

  void _onScroll() {
    if (!_sc.hasClients) return;
    final p = _sc.position;
    final max = p.hasContentDimensions ? p.maxScrollExtent : 0.0;
    _prog.value = max > 0 ? (p.pixels / max).clamp(0.0, 1.0) : 0.0;
    _scrolled.value = p.pixels > 8;
  }

  @override
  void dispose() {
    _app?.incoming.removeListener(_onIncoming);
    _sc.removeListener(_onScroll);
    if (widget.controller == null) _sc.dispose();
    _prog.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final ambient = pal.glass && widget.background == null; // خلفية ملوّنة ناعمة ورا الزجاج
    final body = widget.fixed ??
        ScrollScope(
          controller: _sc,
          child: SingleChildScrollView(
            controller: _sc,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ...widget.children,
              if (widget.footer) const SiteFooter(),
            ]),
          ),
        );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pal.glass ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: widget.background ?? pal.bg,
        body: Stack(children: [
          if (ambient) Positioned.fill(child: _AmbientGlow(pal: pal)),
          Column(children: [
            SiteHeader(page: widget.page, progress: widget.progress && widget.fixed == null ? _prog : null, onSection: widget.onSection),
            Expanded(
              child: Stack(children: [
                Positioned.fill(child: body),
                // ظل الهيدر بعد التمرير
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 22,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _scrolled,
                      builder: (c, v, _) => AnimatedOpacity(
                        opacity: v ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(pal.glass ? 0x1A000000 : 0x47000000), const Color(0x00000000)]))),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
          if (widget.access) Positioned(left: 12, bottom: 12 + MediaQuery.of(context).padding.bottom, child: const AccessBar()),
        ]),
      ),
    );
  }
}

/// بقع ألوان ناعمة (كورال / أصفر / أخضر) ثابتة ورا الصفحة في الوضع الفاتح،
/// عشان الهيدر ولوح الهيرو الزجاج يبقى فيه حاجة يعملوا لها blur.
class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.pal});
  final Pal pal;

  Widget _blob(Color c, double size, double a) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [alpha(c, a), alpha(c, 0)])),
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          PositionedDirectional(top: -170, end: -60, child: _blob(pal.coral, 540, .30)),
          PositionedDirectional(top: -130, start: 160, child: _blob(pal.y, 440, .40)),
          PositionedDirectional(top: 280, start: -200, child: _blob(pal.g2, 540, .20)),
          PositionedDirectional(bottom: -220, end: 40, child: _blob(pal.coral, 520, .22)),
        ]),
      );
}
