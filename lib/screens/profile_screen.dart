// الملف الشخصي: بياناتي، كمّل القراءة، كلمة السر، اشتراكي
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../responsive.dart';
import '../services/avatar_picker.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController(), _old = TextEditingController(), _new1 = TextEditingController(), _new2 = TextEditingController();
  bool _init = false, _busyName = false, _busyPass = false, _busyAvatar = false;
  String? _nameMsg, _passMsg, _avatarMsg;
  Uint8List? _localAvatarBytes;
  bool _nameOk = false, _passOk = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    _name.text = context.app.user?.name ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _old, _new1, _new2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAndSaveAvatar() async {
    setState(() {
      _busyAvatar = true;
      _avatarMsg = null;
    });
    try {
      final file = await pickAvatar();
      if (file == null) return;

      // TODO: اربط حفظ الصورة في الباك إند/الحالة حسب تعريفك في app_state.dart أو backend.dart
      if (mounted) {
        setState(() {
          _localAvatarBytes = file.bytes;
          _avatarMsg = 'تم تحديث صورة الحساب.';
        });
      }
    } on BackendException catch (e) {
      if (mounted) {
        setState(() {
          _avatarMsg = e.code == 'size' ? 'حجم الصورة كبير أوي.' : 'الملف المختار مش صورة مدعومة.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _avatarMsg = 'حصل خطأ أثناء تجهيز الصورة.');
      }
    } finally {
      if (mounted) setState(() => _busyAvatar = false);
    }
  }

  Future<void> _saveName() async {
    final app = context.app;
    final n = _name.text.trim();
    if (n.length < 2) {
      setState(() {
        _nameMsg = 'الاسم قصير أوي.';
        _nameOk = false;
      });
      return;
    }
    setState(() {
      _busyName = true;
      _nameMsg = null;
    });
    try {
      await app.updateName(n);
      if (mounted) {
        setState(() {
          _nameMsg = 'اتحفظ الاسم.';
          _nameOk = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _nameMsg = 'مقدرناش نحفظ الاسم. جرّب تاني.';
          _nameOk = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busyName = false);
    }
  }

  Future<void> _savePass() async {
    final app = context.app;
    String? err;
    if (_old.text.isEmpty) {
      err = 'اكتب كلمة السر الحالية.';
    } else if (_new1.text.length < 8) {
      err = 'كلمة السر الجديدة لازم ٨ حروف على الأقل.';
    } else if (_new1.text != _new2.text) {
      err = 'كلمتين السر الجديدتين مش زي بعض.';
    }
    if (err != null) {
      setState(() {
        _passMsg = err;
        _passOk = false;
      });
      return;
    }
    setState(() {
      _busyPass = true;
      _passMsg = null;
    });
    try {
      await app.auth.changePassword(oldPassword: _old.text, newPassword: _new1.text);
      if (mounted) {
        for (final c in [_old, _new1, _new2]) {
          c.clear();
        }
        setState(() {
          _passMsg = 'اتغيّرت كلمة السر.';
          _passOk = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _passMsg = e is AuthException && e.code == 'invalid' ? 'كلمة السر الحالية مش مظبوطة.' : 'مقدرناش نغيّر كلمة السر. جرّب تاني.';
          _passOk = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busyPass = false);
    }
  }

  Widget _field(Pal pal, String label, TextEditingController c, {bool pass = false, String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.6)),
          const SizedBox(height: 4),
          TextField(controller: c, obscureText: pass, enableSuggestions: !pass, autocorrect: !pass, style: fieldText(pal), decoration: fieldDeco(pal, hint: hint)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final u = app.user;

    if (u == null) {
      return SiteScaffold(
        page: 'profile',
        children: [
          const PageHero(
            kicker: 'حسابك',
            title: 'ادخل على *ملفك*',
            body: 'سجّل دخولك عشان تكمّل قراءتك من آخر صفحة وصلتلها، وتظبط بياناتك واشتراكك.',
            fan: ['assets/images/cover.jpg', 'assets/images/c1.jpg', 'assets/images/c5.jpg'],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
            child: W(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: NCard(
                    title: 'لسه مسجّلتش دخول',
                    icon: Icons.person_outline,
                    child: Wrap(spacing: 12, runSpacing: 12, children: [
                      NBtn(label: 'تسجيل الدخول / حساب جديد', icon: Icons.login, kind: BtnKind.yellow, onTap: () => goTo(context, '/login', args: '/profile')),
                      NBtn(label: 'الإعدادات', icon: Icons.settings_outlined, kind: BtnKind.outline, onTap: () => goTo(context, '/settings')),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final sub = app.sub;
    final desktop = context.isDesktop;

    final info = NCard(
      title: 'بياناتي',
      icon: Icons.badge_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (app.isOwner)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('الرئيس: بتنشر وبتدير المستخدمين (تشوف المسجّلين، تخلّي حد مشرف، وتحذف حسابات) وبتحدّث نسخ التطبيق', style: bodyStyle(pal.link, 15, w: FontWeight.w700, height: 1.6)),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                NBtn(label: 'إدارة المستخدمين', icon: Icons.groups_outlined, kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/users')),
                NBtn(label: 'مؤشرات منظور', icon: Icons.insights_outlined, kind: BtnKind.accent, small: true, onTap: () => goTo(context, '/stats')),
                NBtn(label: 'حدّث نسخ التطبيق', icon: Icons.system_update_alt_outlined, kind: BtnKind.outline, small: true, onTap: () => goTo(context, '/download')),
              ]),
            ]),
          )
        else if (u.isAdmin)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text('مشرف: تقدر تنشر أنشطة وأعداد', style: bodyStyle(pal.link, 15, w: FontWeight.w700, height: 1.6)),
          ),
        _field(pal, 'الاسم', _name),
        NBtn(label: 'احفظ الاسم', icon: Icons.check, kind: BtnKind.accent, small: true, loading: _busyName, onTap: _saveName),
        if (_nameMsg != null) FormMsg(_nameMsg!, ok: _nameOk),
        if (app.auth.isLocal)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('الحساب ده تجريبي ومتخزّن على جهازك بس. بعد ربط قاعدة البيانات هيتنقل معاك لأي جهاز.', style: bodyStyle(pal.muted, 14.7, height: 1.75)),
          ),
      ]),
    );

    final reading = NCard(
      title: 'كمّل القراءة',
      icon: Icons.menu_book_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in kIssues.where((x) => x.out))
          Builder(builder: (context) {
            final total = kPages[i.n]?.length ?? 0;
            final saved = app.lastPage(i.n) ?? 0;
            final started = saved > 0;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                if (i.cover != null)
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(i.cover!, width: 56, fit: BoxFit.fitWidth, excludeFromSemantics: true)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('العدد ${arNum(i.n)}: ${i.title}', style: bodyStyle(pal.fg, 17, w: FontWeight.w700, height: 1.6)),
                    Text(started ? 'وقفت عند صفحة ${arNum(saved + 1)} من ${arNum(total)}' : 'لسه ما بدأتش القراءة', style: bodyStyle(pal.muted, 15, height: 1.6)),
                  ]),
                ),
                const SizedBox(width: 10),
                NBtn(label: started ? 'كمّل' : 'ابدأ', kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/read', args: ReaderArgs(issue: i.n, page: started ? saved + 1 : null))),
              ]),
            );
          }),
      ]),
    );

    final password = NCard(
      title: 'كلمة السر',
      icon: Icons.lock_outline,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _field(pal, 'كلمة السر الحالية', _old, pass: true),
        _field(pal, 'كلمة السر الجديدة (٨ حروف على الأقل)', _new1, pass: true),
        _field(pal, 'أكّد كلمة السر الجديدة', _new2, pass: true),
        NBtn(label: 'غيّر كلمة السر', icon: Icons.lock_reset, kind: BtnKind.accent, small: true, loading: _busyPass, onTap: _savePass),
        if (_passMsg != null) FormMsg(_passMsg!, ok: _passOk),
      ]),
    );

    final mine = NCard(
      title: 'الاشتراك والإشعارات',
      icon: Icons.notifications_none,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          sub == null ? 'مش مشترك بالإيميل لسه.' : (sub.status == 'pending' ? 'اشتراكك مستني تأكيد من الإيميل (${sub.email}).' : 'مشترك بالإيميل على ${sub.email}.'),
          style: bodyStyle(pal.fg, 17, height: 1.8),
        ),
        const SizedBox(height: 6),
        Text(app.unread > 0 ? 'عندك ${arNum(app.unread)} إشعار جديد.' : 'مفيش إشعارات جديدة.', style: bodyStyle(pal.muted, 16, height: 1.7)),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, children: [
          NBtn(label: 'الإشعارات', icon: Icons.notifications_none, kind: BtnKind.outline, small: true, onTap: () => goTo(context, '/notifications')),
          NBtn(label: 'إعدادات الاشتراك', icon: Icons.settings_outlined, kind: BtnKind.outline, small: true, onTap: () => goTo(context, '/settings')),
        ]),
      ]),
    );

    final logout = NBtn(
      label: 'تسجيل الخروج',
      icon: Icons.logout,
      kind: BtnKind.outline,
      full: true,
      onTap: () async {
        final nav = Navigator.of(context);
        await app.signOut();
        nav.popUntil((r) => r.isFirst);
      },
    );

    Widget block(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 26), child: Reveal(child: w));

    final Widget body = desktop
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 7, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [block(reading), block(info), block(password)])),
            const SizedBox(width: 28),
            Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [block(mine), logout])),
          ])
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [block(reading), block(mine), block(info), block(password), logout]),
            ),
          );

    return SiteScaffold(
      page: 'profile',
      children: [
        _ProfileHeader(
          name: u.name,
          email: u.email,
          isAdmin: u.isAdmin,
          isOwner: app.isOwner,
          subLabel: sub == null ? 'مش مشترك بالإيميل' : (sub.status == 'pending' ? 'اشتراك مستني التأكيد' : 'مشترك بالإيميل'),
          unread: app.unread,
          avatarBytes: _localAvatarBytes,
          busyAvatar: _busyAvatar,
          avatarMsg: _avatarMsg,
          onPickAvatar: _pickAndSaveAvatar,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 40, 0, 84),
          child: W(child: body),
        ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.email,
    required this.isAdmin,
    this.isOwner = false,
    required this.subLabel,
    required this.unread,
    required this.onPickAvatar,
    this.avatarBytes,
    this.busyAvatar = false,
    this.avatarMsg,
  });

  final String name, email, subLabel;
  final bool isAdmin, isOwner, busyAvatar;
  final int unread;
  final Uint8List? avatarBytes;
  final String? avatarMsg;
  final VoidCallback onPickAvatar;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final wide = context.vw > 760;
    final first = name.replaceAll('*', '').trim().split(' ').first;
    final size = wide ? 104.0 : 76.0;
    final badgeSize = wide ? 32.0 : 26.0;

    final avatar = MouseRegion(
      cursor: busyAvatar ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: Tooltip(
        message: 'تغيير صورة الحساب',
        child: GestureDetector(
          onTap: busyAvatar ? null : onPickAvatar,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: pal.y,
                    shape: BoxShape.circle,
                    border: Border.all(color: pal.cr, width: 3),
                    boxShadow: [BoxShadow(color: pal.coral, offset: const Offset(-5, 5))],
                    image: avatarBytes != null ? DecorationImage(image: MemoryImage(avatarBytes!), fit: BoxFit.cover) : null,
                  ),
                  child: avatarBytes == null
                      ? Text(name.isEmpty ? '' : String.fromCharCode(name.runes.first), style: headStyle(kDeepGreen, wide ? 50 : 36, height: 1))
                      : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      color: pal.y,
                      shape: BoxShape.circle,
                      border: Border.all(color: pal.cr, width: 2),
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      size: wide ? 16 : 13,
                      color: kDeepGreen,
                    ),
                  ),
                ),
                if (busyAvatar)
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: alpha(kDeepGreen, .45),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Rise(index: 0, child: Kicker('ملفي الشخصي')),
      Rise(index: 1, child: Heading('أهلًا يا *${first.isEmpty ? 'صديقي' : first}*', color: pal.cr, size: wide ? 48 : 30, bottom: 2)),
      Rise(
        index: 2,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(textDirection: TextDirection.ltr, child: Text(email, style: bodyStyle(pal.cr, 16, w: FontWeight.w500, height: 1.7))),
        ),
      ),
      if (avatarMsg != null) ...[
        const SizedBox(height: 6),
        Text(avatarMsg!, style: bodyStyle(pal.y, 14, w: FontWeight.w600, height: 1.5)),
      ],
      const SizedBox(height: 12),
      Rise(
        index: 3,
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          if (isOwner) const _Pill(Icons.workspace_premium_outlined, 'الرئيس') else if (isAdmin) const _Pill(Icons.verified_outlined, 'مشرف'),
          _Pill(Icons.mark_email_read_outlined, subLabel),
          if (unread > 0) _Pill(Icons.notifications_active_outlined, '${arNum(unread)} إشعار جديد'),
        ]),
      ),
    ]);

    return Container(
      width: double.infinity,
      color: pal.g,
      padding: EdgeInsets.symmetric(vertical: wide ? 44 : 30),
      child: W(
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          avatar,
          SizedBox(width: wide ? 28 : 16),
          Expanded(child: text),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: alpha(pal.cr, .1), borderRadius: BorderRadius.circular(99), border: Border.all(color: alpha(pal.cr, .4), width: 2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: pal.y),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: bodyStyle(pal.cr, 14.5, w: FontWeight.w600, height: 1.5))),
      ]),
    );
  }
}