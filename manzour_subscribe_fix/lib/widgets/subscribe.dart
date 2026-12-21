// الاشتراك بالإيميل: كل عدد أو نشاط أو تحديث جديد يوصلك على بريدك
import 'dart:math';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../services/backend.dart';
import '../theme.dart';
import 'common.dart';
import 'forms.dart';

class SubscribeCard extends StatefulWidget {
  const SubscribeCard({super.key, this.compact = false, this.onDark = false, this.showTitle = true});

  /// compact = الفوتر: إيميل وزرار بس (كل الأنواع). الكامل بيظهر اختيار الأنواع.
  final bool compact, onDark, showTitle;
  @override
  State<SubscribeCard> createState() => _SubscribeCardState();
}

class _SubscribeCardState extends State<SubscribeCard> {
  final _email = TextEditingController();
  bool _init = false, _issues = true, _acts = true, _updates = true, _busy = false;
  String? _err;
  DateTime _next = DateTime.fromMillisecondsSinceEpoch(0); // مهلة صغيرة بين المحاولات (والسيرفر ليه حدوده كمان)

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final app = context.app;
    final s = app.sub;
    _email.text = s?.email ?? app.user?.email ?? '';
    _issues = s?.issues ?? true;
    _acts = s?.activities ?? true;
    _updates = s?.updates ?? true;
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.app;
    final mail = _email.text.trim();
    if (DateTime.now().isBefore(_next)) {
      setState(() => _err = 'استنى كام ثانية قبل ما تجرّب تاني.');
      return;
    }
    if (!emailRe.hasMatch(mail)) {
      setState(() => _err = 'الإيميل شكله مش مظبوط.');
      return;
    }
    final all = widget.compact;
    final s = Subscription(email: mail, issues: all || _issues, activities: all || _acts, updates: all || _updates);
    if (s.topics.isEmpty) {
      setState(() => _err = 'اختار نوع واحد على الأقل.');
      return;
    }
    _next = DateTime.now().add(const Duration(seconds: 15));
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final st = await app.subscribe(s);
      if (!mounted) return;
      showToast(context, st == 'pending' ? 'بعتنالك إيميل تأكيد. دوس على اللينك اللي فيه.' : (app.backend.remote ? 'اشتراكك اتفعّل.' : 'اتحفظ اشتراكك على الجهاز.'));
    } on RateLimitedException {
      if (mounted) setState(() => _err = 'طلبات كتير في وقت قصير. استنى شوية وجرّب تاني.');
    } on MailFailedException {
      if (mounted) setState(() => _err = 'مقدرناش نبعت إيميل التأكيد دلوقتي. جرّب تاني بعد شوية.');
    } catch (_) {
      if (mounted) setState(() => _err = 'مقدرناش نسجّل اشتراكك دلوقتي. جرّب تاني بعد شوية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final app = context.app;
    try {
      await app.unsubscribe();
      if (mounted) showToast(context, 'اتلغى الاشتراك.');
    } catch (_) {
      if (mounted) showToast(context, 'استخدم لينك «إلغاء الاشتراك» اللي في أي إيميل بعتناه.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final sub = app.sub;
    final onDark = widget.onDark;
    final fg = onDark ? pal.cr : pal.fg;
    final muted = onDark ? pal.cr : pal.muted;
    final fieldW = min(320.0, context.vw - 80);

    final topics = [
      if (sub != null && sub.issues) NoticeKind.issue.plural,
      if (sub != null && sub.activities) NoticeKind.activity.plural,
      if (sub != null && sub.updates) NoticeKind.update.plural,
    ].join('، ');

    return Column(crossAxisAlignment: widget.compact ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      if (widget.showTitle) ...[
        Text('خلّي منظور يوصلك', textAlign: widget.compact ? TextAlign.center : TextAlign.start, style: headStyle(fg, widget.compact ? 26 : 24, height: 1.5)),
        const SizedBox(height: 4),
      ],
      Text('اشترك بإيميلك، وكل عدد أو نشاط جديد هيتبعتلك أول ما ينزل.', textAlign: widget.compact ? TextAlign.center : TextAlign.start, style: bodyStyle(muted, 16.3, height: 1.8)),
      const SizedBox(height: 14),
      if (!widget.compact) ...[
        Wrap(spacing: 10, runSpacing: 10, children: [
          NChip(label: NoticeKind.issue.plural, selected: _issues, icon: NoticeKind.issue.icon, onTap: () => setState(() => _issues = !_issues)),
          NChip(label: NoticeKind.activity.plural, selected: _acts, icon: NoticeKind.activity.icon, onTap: () => setState(() => _acts = !_acts)),
          NChip(label: NoticeKind.update.plural, selected: _updates, icon: NoticeKind.update.icon, onTap: () => setState(() => _updates = !_updates)),
        ]),
        const SizedBox(height: 14),
      ],
      Wrap(alignment: widget.compact ? WrapAlignment.center : WrapAlignment.start, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 12, children: [
        SizedBox(
          width: fieldW,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              style: fieldText(pal, onDark: onDark),
              decoration: fieldDeco(pal, hint: 'name@example.com', onDark: onDark),
              onSubmitted: (_) => _submit(),
            ),
          ),
        ),
        NBtn(label: sub == null ? 'اشترك' : (sub.status == 'pending' ? 'ابعت اللينك تاني' : 'حدّث اشتراكي'), icon: Icons.mark_email_unread_outlined, kind: onDark ? BtnKind.yellow : BtnKind.accent, small: true, loading: _busy, onTap: _submit),
      ]),
      if (_err != null) FormMsg(_err!, onDark: onDark),
      if (sub != null) ...[
        const SizedBox(height: 12),
        Text(sub.status == 'pending' ? 'مستني تأكيدك: افتح الإيميل اللي بعتناهولك ودوس على اللينك. لو مش لاقيه بص في الرسائل غير المرغوبة (Spam).' : 'مشترك: $topics هتوصلك على ${sub.email}.', textAlign: widget.compact ? TextAlign.center : TextAlign.start, style: bodyStyle(fg, 15.5, w: FontWeight.w700, height: 1.7)),
        Tap(
          onTap: _cancel,
          label: 'إلغاء الاشتراك',
          builder: (c, s) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('إلغاء الاشتراك', style: bodyStyle(onDark ? pal.y : pal.link, 15.5, w: FontWeight.w700, height: 1.6).copyWith(decoration: TextDecoration.underline))),
        ),
      ],
      // ملحوظة المطوّر بتظهر في الـ debug على الويب/الويندوز بس، مش في التطبيق ولا في الـ release
      if (!app.backend.remote && !kIsApp && !kReleaseMode)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('ملحوظة للمطوّر: التطبيق لسه مش متوصّل بقاعدة بيانات، فالاشتراك بيتحفظ على الجهاز بس ومفيش إيميلات بتتبعت. الربط في DATABASE_SETUP.md.', textAlign: widget.compact ? TextAlign.center : TextAlign.start, style: bodyStyle(muted, 13.5, height: 1.7)),
        ),
    ]);
  }
}
