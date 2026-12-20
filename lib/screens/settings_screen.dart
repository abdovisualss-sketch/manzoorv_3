// الإعدادات: المظهر والإتاحة والإشعارات والاشتراك والحساب (كلها بتتحفظ على الجهاز)
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../services/nazzour_brain.dart';
import '../services/push.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';
import '../widgets/subscribe.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _togglePush(BuildContext context, bool on) async {
    final st = await context.app.setPush(on);
    if (!context.mounted) return;
    switch (st) {
      case PushState.ok:
        showToast(context, on ? 'اشتغلت إشعارات الجهاز.' : 'اتقفلت إشعارات الجهاز.');
      case PushState.denied:
        showToast(context, kIsApp ? 'الإذن مرفوض. فعّل الإشعارات من إعدادات الجهاز وجرّب تاني.' : 'الإذن مرفوض. فعّل الإشعارات من إعدادات المتصفح أو الجهاز وجرّب تاني.');
      case PushState.unavailable:
        showToast(context, 'إشعارات الجهاز مش متاحة هنا.');
      case PushState.error:
        showToast(context, 'مقدرناش نفعّل إشعارات الجهاز دلوقتي. جرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final u = app.user;
    final where = kIsApp ? 'التطبيق' : 'الموقع'; // نفس الصفحة بكلام مناسب لكل نسخة
    final devNotes = !kReleaseMode && !kIsApp; // ملاحظات المطوّر (Firebase / DATABASE_SETUP) متظهرش في التطبيق
    NazzourChat.instance.ensureLoaded(); // حالة «إظهار نظّور» من التخزين

    final appearance = NCard(
      title: 'المظهر والإتاحة',
      icon: Icons.palette_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('وضع الألوان', style: bodyStyle(pal.fg, 17.6, w: FontWeight.w700, height: 1.6)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          NChip(label: 'تلقائي (زي الجهاز)', icon: Icons.brightness_auto_outlined, selected: app.themeMode == ThemeChoice.system, onTap: () => app.setThemeMode(ThemeChoice.system)),
          NChip(label: 'فاتح', icon: Icons.light_mode_outlined, selected: app.themeMode == ThemeChoice.light, onTap: () => app.setThemeMode(ThemeChoice.light)),
          NChip(label: 'داكن', icon: Icons.dark_mode_outlined, selected: app.themeMode == ThemeChoice.dark, onTap: () => app.setThemeMode(ThemeChoice.dark)),
        ]),
        const SizedBox(height: 20),
        Text('حجم الخط: ${arNum(app.fontPct.round())}٪', style: bodyStyle(pal.fg, 17.6, w: FontWeight.w700, height: 1.6)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          NBtn(label: 'A−', kind: BtnKind.outline, small: true, onTap: () => app.bumpFont(-10)),
          NBtn(label: 'A+', kind: BtnKind.outline, small: true, onTap: () => app.bumpFont(10)),
          NBtn(label: 'الحجم الأصلي', kind: BtnKind.outline, small: true, onTap: () => app.setFont(100)),
        ]),
        const SizedBox(height: 12),
        NSwitchRow(title: 'تباين عالٍ', subtitle: 'ألوان أوضح للنص والأزرار', value: app.hc, onChanged: app.setHc),
        NSwitchRow(title: 'تقليل الحركة', subtitle: 'بيوقّف الحركات والانتقالات', value: app.reduceMotion, onChanged: app.setReduceMotion),
        if (app.soundAvailable) NSwitchRow(title: 'صوت تقليب الصفحات', subtitle: 'صوت ورقة بتتقلّب وانت بتقرأ العدد', value: app.soundOn, onChanged: app.setSoundOn),
        AnimatedBuilder(
          animation: NazzourChat.instance,
          builder: (context, _) {
            final nz = NazzourChat.instance;
            return NSwitchRow(
              title: 'إظهار نظّور',
              subtitle: 'مرشدك في $where: بيظهر في ركن الشاشة وبيجاوب أسئلتك',
              value: !nz.hidden,
              onChanged: (v) {
                if (v) {
                  nz.restore();
                } else {
                  nz.hide(undo: false);
                }
              },
            );
          },
        ),
      ]),
    );

    final pushSub = !app.pushSupported
        ? (!PushService.platformSupported
            ? 'مش مدعومة على الجهاز ده (ويندوز/لينكس). الإيميل بيغطّيها.'
            : (devNotes ? 'محتاجة ربط Firebase وقاعدة البيانات (الخطوات في DATABASE_SETUP.md).' : 'مش متاحة دلوقتي.'))
        : (kIsApp ? 'تنبيه على جهازك حتى لو التطبيق مقفول.' : 'تنبيه على جهازك حتى لو الموقع أو التطبيق مقفول.');

    final notifs = NCard(
      title: 'الإشعارات',
      icon: Icons.notifications_none,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NSwitchRow(title: 'تنبيهات جوه $where', subtitle: 'تنبيه صغير لما ينزل عدد أو نشاط أو تحديث جديد و$where مفتوح', value: app.notifyOn, onChanged: app.setNotifyOn),
        NSwitchRow(title: 'إشعارات الجهاز وهو مقفول', subtitle: pushSub, value: app.pushOn, onChanged: app.pushSupported ? (v) => _togglePush(context, v) : null),
        const SizedBox(height: 10),
        Text('الأنواع اللي توصلك (جوه $where وعلى الجهاز)', style: bodyStyle(pal.fg, 17.6, w: FontWeight.w700, height: 1.6)),
        for (final k in NoticeKind.values) NSwitchRow(title: k.plural, value: app.notifyKind(k), onChanged: (v) => app.setNotifyKind(k, v)),
        const SizedBox(height: 8),
        Text('وعشان يوصلك الجديد على الإيميل كمان، اشترك من الكارت اللي تحت.', style: bodyStyle(pal.muted, 15, height: 1.75)),
        const SizedBox(height: 12),
        NBtn(label: app.unread > 0 ? 'افتح الإشعارات (${arNum(app.unread)} جديد)' : 'افتح الإشعارات', icon: Icons.notifications_none, kind: BtnKind.outline, small: true, onTap: () => goTo(context, '/notifications')),
      ]),
    );

    final subscribe = NCard(title: 'الاشتراك بالإيميل', icon: Icons.mail_outline, child: const SubscribeCard(showTitle: false));

    final account = NCard(
      title: 'الحساب',
      icon: Icons.person_outline,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (u == null) ...[
          Text('سجّل دخولك عشان تكمّل قراءتك من آخر صفحة وصلتلها وتظبط بياناتك.', style: bodyStyle(pal.fg, 17, height: 1.8)),
          const SizedBox(height: 14),
          NBtn(label: 'تسجيل الدخول', icon: Icons.login, kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/login', args: '/settings')),
        ] else ...[
          Text(u.name, style: bodyStyle(pal.fg, 18, w: FontWeight.w700, height: 1.6)),
          Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerLeft, child: Text(u.email, style: bodyStyle(pal.muted, 16, height: 1.6)))),
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: [
            NBtn(label: 'ملفي الشخصي', icon: Icons.person_outline, kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/profile')),
            NBtn(label: 'تسجيل الخروج', kind: BtnKind.outline, small: true, onTap: () => app.signOut()),
          ]),
        ],
      ]),
    );

    return SiteScaffold(
      page: 'settings',
      children: [
        PageHero(
          kicker: 'تخصيص',
          title: '*إعدادات* منظور',
          body: 'اظبط شكل $where والإشعارات والاشتراك على مزاجك. اختياراتك بتتحفظ على جهازك.',
          fan: const ['assets/images/c2.jpg', 'assets/images/c4.jpg', 'assets/images/c7.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
          child: W(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Reveal(child: appearance),
                  const SizedBox(height: 26),
                  Reveal(child: notifs),
                  const SizedBox(height: 26),
                  Reveal(child: subscribe),
                  const SizedBox(height: 26),
                  Reveal(child: account),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
