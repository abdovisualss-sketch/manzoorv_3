// إدارة المستخدمين: الرئيس (إيميل واحد) بس بيشوف كل المسجّلين، يخلّي حد مشرف أو يشيله، ويحذف حسابات.
// الصفحة دي واجهة بس: الصلاحية الحقيقية بتتفحص في قاعدة البيانات عند كل طلب (backend/admin_users.sql).
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/page_hero.dart';

enum _Filter { all, admins, readers }

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _search = TextEditingController();
  final Set<String> _busy = {}; // الحسابات اللي عليها عملية شغّالة دلوقتي
  List<ManagedUser>? _users;
  bool _loading = false, _started = false;
  String? _error;
  String _q = '';
  _Filter _filter = _Filter.all;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.app.isOwner) {
      _loading = true;
      _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _msg(Object e) {
    final code = e is BackendException ? e.code : 'unknown';
    return switch (code) {
      'forbidden' => 'مش مسموحلك. الصفحة دي للرئيس بس (وسجّل خروج ودخول تاني لو لسه مشغّل admin_users.sql).',
      'unsupported' => 'لازم تشغّل backend/admin_users.sql في Supabase الأول، وبعدها حدّث الصفحة.',
      'self' => 'مينفعش تعمل ده على حسابك.',
      'owner' => 'الرئيس مينفعش يتعدّل ولا يتحذف.',
      'notfound' => 'الحساب ده مش موجود (يمكن اتحذف قبل كده). حدّث القايمة.',
      'in_use' => 'الحساب ده مرتبط ببيانات تانية في القاعدة فمقدرناش نحذفه.',
      _ => 'حصلت مشكلة. اتأكد من الاتصال وجرّب تاني.',
    };
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await context.app.loadUsers();
      if (!mounted) return;
      setState(() => _users = list);
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm({required String title, required String body, required String yes}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _toggleAdmin(ManagedUser u) async {
    final make = !u.isAdmin;
    final ok = await _confirm(
      title: make ? 'تخلّي ${u.name} مشرف؟' : 'تشيل الإشراف من ${u.name}؟',
      body: make
          ? 'هيقدر ينشر أعداد وأنشطة ومعتقدات ويعدّلها. مش هيقدر يشوف المستخدمين ولا يحذفهم، ده للرئيس بس.'
          : 'هيرجع قارئ عادي ومش هيقدر ينشر ولا يعدّل حاجة.',
      yes: make ? 'خلّيه مشرف' : 'شيل الإشراف',
    );
    if (!ok || !mounted) return;
    final app = context.app;
    setState(() => _busy.add(u.id));
    try {
      await app.setUserAdmin(u.id, make);
      if (!mounted) return;
      setState(() {
        final i = _users?.indexWhere((x) => x.id == u.id) ?? -1;
        if (i >= 0) _users![i] = u.withRole(make ? UserRole.admin : UserRole.user);
      });
      showToast(context, make ? '${u.name} بقى مشرف. هتظهر له الصلاحية بعد ما يفتح التطبيق تاني أو يسجّل دخول.' : 'اتشال الإشراف من ${u.name}.');
    } catch (e) {
      if (mounted) showToast(context, _msg(e));
    } finally {
      if (mounted) setState(() => _busy.remove(u.id));
    }
  }

  Future<void> _delete(ManagedUser u) async {
    final ok = await _confirm(
      title: 'تحذف حساب ${u.name}؟',
      body: 'الحساب (${u.email.isEmpty ? u.name : u.email}) هيتمسح نهائيًا ومش هيرجع. يقدر يسجّل من جديد بعدين لو حب.',
      yes: 'احذف الحساب',
    );
    if (!ok || !mounted) return;
    final app = context.app;
    setState(() => _busy.add(u.id));
    try {
      await app.deleteUser(u.id);
      if (!mounted) return;
      setState(() => _users?.removeWhere((x) => x.id == u.id));
      showToast(context, 'اتحذف حساب ${u.name}.');
    } catch (e) {
      if (mounted) showToast(context, _msg(e));
    } finally {
      if (mounted) setState(() => _busy.remove(u.id));
    }
  }

  List<ManagedUser> get _visible {
    final q = _q.trim().toLowerCase();
    final out = <ManagedUser>[];
    for (final u in _users ?? const <ManagedUser>[]) {
      final byRole = _filter == _Filter.all || (_filter == _Filter.admins ? u.isAdmin : !u.isAdmin);
      final byText = q.isEmpty || u.name.toLowerCase().contains(q) || u.email.toLowerCase().contains(q);
      if (byRole && byText) out.add(u);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;

    final Widget body;
    if (!app.isOwner) {
      body = NBox(
        radius: 24,
        shadowColor: pal.y,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lock_outline, size: 26, color: pal.fg),
            const SizedBox(width: 10),
            Expanded(child: Text('الصفحة دي للرئيس بس', style: headStyle(pal.fg, 24, height: 1.5))),
          ]),
          const SizedBox(height: 10),
          Text('إدارة المستخدمين متاحة لحساب واحد بس. لو انت الرئيس، ادخل بحسابك وتأكد إن backend/admin_users.sql اتشغّل.', style: bodyStyle(pal.muted, 16.5, height: 1.8)),
          const SizedBox(height: 16),
          NBtn(label: 'الرئيسية', icon: Icons.home_outlined, kind: BtnKind.outline, small: true, onTap: () => goTo(context, '/')),
        ]),
      );
    } else {
      final all = _users ?? const <ManagedUser>[];
      final admins = all.where((u) => u.isAdmin).length;
      final list = _visible;
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 12, children: [
          Text(_users == null ? 'المستخدمين' : '${arNum(all.length)} حساب مسجّل', style: headStyle(pal.fg, 28, height: 1.5)),
          NBtn(label: 'تحديث', icon: Icons.refresh, kind: BtnKind.outline, small: true, loading: _loading, onTap: () => _load()),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          NChip(label: 'الكل (${arNum(all.length)})', selected: _filter == _Filter.all, onTap: () => setState(() => _filter = _Filter.all)),
          NChip(label: 'المشرفين (${arNum(admins)})', icon: Icons.verified_outlined, selected: _filter == _Filter.admins, onTap: () => setState(() => _filter = _Filter.admins)),
          NChip(label: 'القرّاء (${arNum(all.length - admins)})', icon: Icons.person_outline, selected: _filter == _Filter.readers, onTap: () => setState(() => _filter = _Filter.readers)),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _q = v),
          style: fieldText(pal),
          decoration: fieldDeco(pal, hint: 'دوّر بالاسم أو الإيميل').copyWith(prefixIcon: Icon(Icons.search, color: pal.muted)),
        ),
        const SizedBox(height: 22),
        if (_error != null) FormMsg(_error!),
        if (_loading && _users == null)
          Padding(padding: const EdgeInsets.symmetric(vertical: 36), child: Center(child: CircularProgressIndicator(color: pal.accent)))
        else if (_users != null && list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(all.isEmpty ? 'مفيش حسابات مسجّلة لسه.' : 'مفيش نتايج بالبحث ده.', style: bodyStyle(pal.muted, 17.6)))
        else
          for (final u in list) ...[
            _UserTile(
              user: u,
              busy: _busy.contains(u.id),
              onToggleAdmin: () => _toggleAdmin(u),
              onDelete: () => _delete(u),
            ),
            const SizedBox(height: 18),
          ],
      ]);
    }

    return SiteScaffold(
      page: 'users',
      children: [
        const PageHero(
          kicker: 'للرئيس بس',
          title: 'إدارة *المستخدمين*',
          body: 'شوف مين سجّل في منظور، خلّي اللي تثق فيه مشرف، واحذف أي حساب مش عايزه.',
          fan: ['assets/images/cover.jpg', 'assets/images/c3.jpg', 'assets/images/c6.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
          child: W(
            child: Center(
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: body),
            ),
          ),
        ),
      ],
    );
  }
}

String _date(DateTime t) => '${arNum(t.day)}/${arNum(t.month)}/${arNum(t.year)}';

String _provider(String p) => switch (p) {
      'google' => 'جوجل',
      'facebook' => 'فيسبوك',
      'email' => 'إيميل',
      _ => p,
    };

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.busy, required this.onToggleAdmin, required this.onDelete});
  final ManagedUser user;
  final bool busy;
  final VoidCallback onToggleAdmin, onDelete;

  Widget _avatar(Pal pal) {
    final initial = Text(user.name.isEmpty ? '؟' : user.name.substring(0, 1), style: headStyle(kDeepGreen, 22, height: 1));
    final url = user.avatarUrl;
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: pal.y, shape: BoxShape.circle, border: Border.all(color: pal.line, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? initial
          : Image.network(url, width: 48, height: 48, fit: BoxFit.cover, excludeFromSemantics: true, errorBuilder: (_, __, ___) => initial),
    );
  }

  Widget _pill(IconData icon, String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 4),
          Text(text, style: bodyStyle(fg, 13.5, w: FontWeight.w700, height: 1.7)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final u = user;
    final last = u.lastSignInAt;
    return NBox(
      radius: 22,
      shadowColor: u.isOwner ? pal.y : (u.isAdmin ? pal.coral : pal.bgAlt),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _avatar(pal),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(u.name, style: headStyle(pal.fg, 21, height: 1.55)),
                if (u.isOwner) _pill(Icons.workspace_premium_outlined, 'الرئيس', pal.y, kDeepGreen),
                if (u.role == UserRole.admin) _pill(Icons.verified_outlined, 'مشرف', pal.accent, pal.onAccent),
                if (!u.confirmed) _pill(Icons.mark_email_unread_outlined, 'الإيميل مش مؤكّد', pal.bgAlt, pal.fg),
              ]),
              if (u.email.isNotEmpty) Align(alignment: AlignmentDirectional.centerStart, child: Directionality(textDirection: TextDirection.ltr, child: Text(u.email, style: bodyStyle(pal.fg, 15.5, height: 1.7)))),
              Text(
                [
                  if (u.createdAt != null) 'سجّل ${_date(u.createdAt!)}',
                  last == null ? 'ما دخلش لسه' : 'آخر دخول ${agoAr(last)}',
                  'بـ${_provider(u.provider)}',
                ].join('  •  '),
                style: bodyStyle(pal.muted, 14.5, height: 1.7),
              ),
            ]),
          ),
        ]),
        if (!u.isOwner) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            NBtn(
              label: u.isAdmin ? 'شيل الإشراف' : 'خلّيه مشرف',
              icon: u.isAdmin ? Icons.person_remove_outlined : Icons.verified_outlined,
              kind: u.isAdmin ? BtnKind.outline : BtnKind.yellow,
              small: true,
              loading: busy,
              onTap: busy ? null : onToggleAdmin,
            ),
            NBtn(label: 'احذف الحساب', icon: Icons.delete_outline, kind: BtnKind.coral, small: true, onTap: busy ? null : onDelete),
          ]),
        ],
      ]),
    );
  }
}
