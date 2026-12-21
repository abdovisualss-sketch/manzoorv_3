// أرشيف الأعداد (issues.html) + فورم رفع عدد جديد (للمشرف بس)
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:page_flip_view/page_flip_view.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/content.dart';
import '../services/analytics.dart';
import '../services/backend.dart';
import '../services/pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class IssuesScreen extends StatelessWidget {
  const IssuesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final issues = app.issues;
    return SiteScaffold(
      page: 'issues',
      children: [
        const PageHero(
          kicker: 'الأرشيف',
          title: 'كل *أعداد* منظور',
          body: 'العدد الأول طالع، والباقي جاي في الطريق. اقرأ أي عدد جوه الموقع أو نزّله PDF.',
          fan: ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c4.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 48, 0, 84),
          child: W(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AutoGrid(minWidth: 270, children: [
                for (var i = 0; i < issues.length; i++) Reveal(delayMs: (i % 3) * 80, child: _IssueCard(issues[i])),
              ]),
              // رفع الأعداد للمشرف بس (ومع Supabase بس). الحماية الحقيقية في سياسات RLS مش هنا.
              if (app.canManageIssues) ...[
                const SizedBox(height: 44),
                const _UploadIssueForm(),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _IssueCard extends StatelessWidget {
  const _IssueCard(this.issue);
  final Issue issue;

  /// تنزيل الـPDF: بيتفتح برا التطبيق
  Future<void> _openPdf(BuildContext context) => _launchIssuePdf(context, issue);

  /// حذف العدد (المشرف بس): الصف + الـPDF والغلاف
  Future<void> _delete(BuildContext context) async {
    final app = context.app;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('حذف العدد ${arNum(issue.n)}؟'),
        content: const Text('الـPDF والغلاف هيتمسحوا ومش هيرجعوا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await app.deleteIssue(issue);
      if (context.mounted) showToast(context, 'اتحذف العدد ${arNum(issue.n)}.');
    } on BackendException catch (e) {
      if (context.mounted) {
        showToast(context, e.code == 'forbidden' ? 'مش مسموحلك تحذف. ادخل بحساب المشرف (وسجّل خروج ودخول تاني).' : 'مقدرناش نحذف العدد. جرّب تاني.');
      }
    } catch (_) {
      if (context.mounted) showToast(context, 'مقدرناش نحذف العدد. جرّب تاني.');
    }
  }

  /// تعديل العدد كله (المشرف بس): الاسم والتاريخ والـPDF والغلاف
  Future<void> _edit(BuildContext context) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _EditIssueDialog(issue));
    if (ok == true && context.mounted) showToast(context, 'اتعدّل العدد ${arNum(issue.n)}.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final head = [
      Kicker('العدد ${arNum(issue.n)}', center: true),
      Text(issue.title, textAlign: TextAlign.center, style: headStyle(pal.fg, 26.4, height: 1.45)),
      if (issue.date.isNotEmpty) Text(issue.date, textAlign: TextAlign.center, style: bodyStyle(pal.muted, 17.6)),
    ];
    if (!issue.out) {
      return DashedBox(
        color: pal.line,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 230),
              child: AspectRatio(
                aspectRatio: 620 / 877,
                child: DashedBox(color: pal.line, radius: 14, fill: pal.bgAlt, child: Center(child: StarShape(size: 48, color: pal.muted, points: 4, inner: .32))),
              ),
            ),
            const SizedBox(height: 12),
            ...head,
          ]),
        ),
      );
    }
    final remote = issue.remote;
    final cover = issue.cover;
    final Widget coverBox;
    if (cover == null) {
      // عدد اتنشر من غير غلاف
      coverBox = AspectRatio(aspectRatio: 620 / 877, child: Container(color: pal.bgAlt, child: Center(child: Icon(Icons.menu_book_outlined, size: 48, color: pal.muted))));
    } else if (remote) {
      // نحجز المساحة قبل ما الصورة تنزل عشان الكارت ميقفزش
      coverBox = AspectRatio(aspectRatio: 620 / 877, child: coverImage(cover, width: double.infinity, fit: BoxFit.cover, semanticLabel: 'غلاف العدد ${arNum(issue.n)}'));
    } else {
      coverBox = coverImage(cover, width: double.infinity, fit: BoxFit.fitWidth, semanticLabel: 'غلاف العدد ${arNum(issue.n)}');
    }
    return NBox(
      radius: 22,
      padding: const EdgeInsets.all(22),
      shadowColor: pal.y,
      lift: 6,
      child: Column(children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 230),
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: pal.line, width: 3)),
            child: ClipRRect(borderRadius: BorderRadius.circular(11), child: coverBox),
          ),
        ),
        const SizedBox(height: 12),
        ...head,
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
          if (remote) ...[
            NBtn(label: 'تصفّح', icon: Icons.menu_book_outlined, kind: BtnKind.yellow, small: true, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => IssueBookScreen(issue)))),
            NBtn(label: 'PDF', icon: Icons.file_download_outlined, small: true, onTap: () => _openPdf(context)),
          ] else ...[
            NBtn(label: 'تصفّح', icon: Icons.menu_book_outlined, kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/read', args: ReaderArgs(issue: issue.n))),
            NBtn(label: 'PDF', icon: Icons.file_download_outlined, small: true, onTap: () => downloadIssue(context, issue)),
          ],
          // تعديل: للمشرف بس وعلى كل الأعداد. حذف: على الأعداد المنشورة من الأدمن بس (الحماية الحقيقية في سياسات RLS)
          if (context.app.canManageIssues) ...[
            NBtn(label: 'تعديل', icon: Icons.edit_outlined, small: true, onTap: () => _edit(context)),
            if (remote) NBtn(label: 'حذف', icon: Icons.delete_outline, small: true, onTap: () => _delete(context)),
          ],
        ]),
      ]),
    );
  }
}

// ===== أدوات مشتركة =====
/// بيفتح رابط الـPDF برا التطبيق (تنزيل)
Future<void> _launchIssuePdf(BuildContext context, Issue issue) async {
  final uri = Uri.tryParse(issue.pdf ?? '');
  var ok = false;
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
  if (!ok && context.mounted) showToast(context, 'مقدرناش نفتح الملف. جرّب تاني.');
}

Future<UploadFile?> _pickUploadFile(BuildContext context, List<String> exts) async {
  try {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: exts);
    if (f == null) return null;
    return UploadFile(f.name, await f.readAsBytes());
  } catch (_) {
    if (context.mounted) showToast(context, 'مقدرناش نفتح اختيار الملفات.');
    return null;
  }
}

String _fileSize(UploadFile f) => '${f.name} · ${(f.bytes.lengthInBytes / 1048576).toStringAsFixed(1)} MB';

/// مسار /read: كل أزرار القراءة في التطبيق بتفتح نفس قارئ الأعداد
class IssueReader extends StatelessWidget {
  const IssueReader({super.key, required this.args});
  final ReaderArgs args;

  @override
  Widget build(BuildContext context) {
    final all = context.app.issues;
    final issue = all.firstWhere((x) => x.n == args.issue, orElse: () => all.first);
    return IssueBookScreen(issue, page: args.page);
  }
}

// ===== عارض الكتاب: صفحات بتتقلّب 3D زي الكندل، لكل الأعداد المنشورة (PDF) =====
// الكتاب عربي: الكعب يمين، والصفحة الجاية على الشمال (reverse). على الشاشات العريضة بيتفتح صفحتين زي الكتاب.
class IssueBookScreen extends StatefulWidget {
  const IssueBookScreen(this.issue, {super.key, this.page});
  final Issue issue;
  final int? page; // رقم الصفحة من ١، ولو فاضي بنكمّل من آخر صفحة

  @override
  State<IssueBookScreen> createState() => _IssueBookScreenState();
}

class _IssueBookScreenState extends State<IssueBookScreen> {
  final _ctrl = PageFlipController();
  int _page = 0;
  bool _resumed = false, _thumbs = false, _ended = false;
  int _z = 0;
  late final PdfDocumentRef _doc = (widget.issue.pdf ?? '').startsWith('assets/')
      ? PdfDocumentRefAsset(widget.issue.pdf!)
      : PdfDocumentRefUri(Uri.parse(widget.issue.pdf ?? ''), preferRangeAccess: true);

  @override
  void initState() {
    super.initState();
    Analytics.track('read_start', issue: widget.issue.n);
  }

  void _resume(int total) {
    if (_resumed) return;
    _resumed = true;
    final start = ((widget.page != null ? widget.page! - 1 : context.app.lastPage(widget.issue.n) ?? 0)).clamp(0, total - 1);
    if (start == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ctrl.jumpTo(start);
      setState(() => _page = start);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _controls(BuildContext context, int total) {
    final pal = context.pal;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
        child: Row(children: [
          IconButton(
            tooltip: 'الصفحة اللي قبلها',
            color: Colors.white,
            icon: const Icon(Icons.chevron_right),
            onPressed: _page > 0 ? () => _ctrl.previous() : null,
          ),
          Expanded(
            child: total > 1
                ? Slider(
                    value: _page.clamp(0, total - 1).toDouble(),
                    min: 0,
                    max: (total - 1).toDouble(),
                    divisions: total - 1,
                    activeColor: pal.y,
                    onChanged: (v) {
                      final i = v.round();
                      _ctrl.jumpTo(i);
                      setState(() => _page = i);
                    },
                  )
                : const SizedBox.shrink(),
          ),
          Text('${arNum(_page + 1)} / ${arNum(total)}', style: bodyStyle(Colors.white, 15)),
          IconButton(
            tooltip: 'الصفحة اللي بعدها',
            color: Colors.white,
            icon: const Icon(Icons.chevron_left),
            onPressed: _page < total - 1 ? () => _ctrl.next() : null,
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final uri = Uri.tryParse(issue.pdf ?? '');
    final valid = uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
    final local = (issue.pdf ?? '').startsWith('assets/');

    Widget book(BuildContext context, PdfDocument? document) {
                if (document == null) return const Center(child: CircularProgressIndicator());
                final pages = document.pages;
                if (pages.isEmpty) return Center(child: Text('الملف فاضي.', style: bodyStyle(Colors.white, 16)));
                final ratio = pages.first.width / pages.first.height;
                final total = pages.length;
                _resume(total);
                return Column(children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Stack(fit: StackFit.expand, children: [LayoutBuilder(builder: (c, box) {
                        const spread = false; // صفحة واحدة: وضع الصفحتين كان بيعرض صفحات غلط وقت التقليب
                        return Center(
                          child: AspectRatio(
                            aspectRatio: spread ? ratio * 2 : ratio,
                            child: PageFlipView(
                              controller: _ctrl,
                              reverse: true,
                              spread: spread,
                              itemCount: total,
                              onPageChanged: (p) {
                                if (p != _page) context.app.flipSound(); // صوت ورقة بتتقلّب
                                context.app.saveLastPage(issue.n, p);
                                if (!_ended && p >= total - 2) {
                                  if (p == total - 1 || spread) {
                                    _ended = true;
                                    Analytics.track('read_end', issue: issue.n);
                                  }
                                }
                                setState(() => _page = p);
                              },
                              itemBuilder: (c, i) => PdfPageView(document: document, pageNumber: i + 1, alignment: Alignment.center),
                            ),
                          ),
                        );
                      }),
                        if (_z > 0)
                          ColoredBox(
                            color: const Color(0xFF12281F),
                            child: LayoutBuilder(builder: (c, box) {
                              final w = box.maxWidth * const [1.0, 1.0, 1.6, 2.4][_z];
                              return SingleChildScrollView(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(width: w, height: w / ratio, child: PdfPageView(key: ValueKey('z$_page/$_z'), document: document, pageNumber: _page + 1)),
                                ),
                              );
                            }),
                          ),
                      ]),
                    ),
                  ),
                  _controls(context, total),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      IconButton(tooltip: 'تصغير', color: Colors.white, icon: const Icon(Icons.zoom_out), onPressed: _z > 0 ? () => setState(() => _z--) : null),
                      IconButton(tooltip: 'تكبير', color: Colors.white, icon: const Icon(Icons.zoom_in), onPressed: _z < 3 ? () => setState(() => _z++) : null),
                      IconButton(tooltip: 'الصور المصغرة', color: Colors.white, icon: const Icon(Icons.grid_view), onPressed: () => setState(() => _thumbs = !_thumbs)),
                      if (context.app.soundAvailable)
                        IconButton(
                          tooltip: context.app.soundOn ? 'اقفل صوت التقليب' : 'شغّل صوت التقليب',
                          color: Colors.white,
                          icon: Icon(context.app.soundOn ? Icons.volume_up_outlined : Icons.volume_off_outlined),
                          onPressed: () => setState(() => context.app.setSoundOn(!context.app.soundOn)),
                        ),
                      LikeButton(issue: issue.n),
                    ]),
                  ),
                  if (_thumbs)
                    SizedBox(
                      height: 96,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: total,
                        itemBuilder: (c, i) => GestureDetector(
                          onTap: () {
                            _ctrl.jumpTo(i);
                            setState(() => _page = i);
                          },
                          child: Container(
                            width: 96 * ratio,
                            margin: const EdgeInsets.all(4),
                            decoration: BoxDecoration(border: Border.all(color: i == _page ? context.pal.y : Colors.transparent, width: 2)),
                            child: PdfPageView(document: document, pageNumber: i + 1, maximumDpi: 72),
                          ),
                        ),
                      ),
                    ),
                ]);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF12281F),
      appBar: AppBar(
        backgroundColor: kDeepGreen,
        foregroundColor: Colors.white,
        title: Text('العدد ${arNum(issue.n)} · ${issue.title}'),
        actions: [
          IconButton(tooltip: 'نزّل الـPDF', icon: const Icon(Icons.file_download_outlined), onPressed: () => local ? downloadIssue(context, issue) : _launchIssuePdf(context, issue)),
        ],
      ),
      body: local
          ? PdfDocumentViewBuilder(documentRef: _doc, builder: book)
          : !valid
              ? Center(child: Text('رابط الملف مش صالح.', style: bodyStyle(Colors.white, 16)))
              // preferRangeAccess: بينزّل أجزاء الصفحات المطلوبة بس بدل الملف كله
              : PdfDocumentViewBuilder(documentRef: _doc, builder: book),
    );
  }
}

// ===== تعديل العدد كله: الاسم والتاريخ والـPDF والغلاف =====
// عدد منشور من الأدمن: الملفات اختيارية (لو معملتش اختيار بتفضل زي ما هي).
// عدد جوه التطبيق: لازم PDF وغلاف، وبيتحوّل لعدد عادي من غير إشعار ولا إيميل للمشتركين.
class _EditIssueDialog extends StatefulWidget {
  const _EditIssueDialog(this.issue);
  final Issue issue;

  @override
  State<_EditIssueDialog> createState() => _EditIssueDialogState();
}

class _EditIssueDialogState extends State<_EditIssueDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.issue.title);
  late final TextEditingController _date = TextEditingController(text: widget.issue.date);
  UploadFile? _pdf, _cover;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final f = await _pickUploadFile(context, const ['pdf']);
    if (f != null && mounted) setState(() => _pdf = f);
  }

  Future<void> _pickCover() async {
    final f = await _pickUploadFile(context, const ['jpg', 'jpeg', 'png', 'webp']);
    if (f != null && mounted) setState(() => _cover = f);
  }

  Future<void> _save() async {
    final app = context.app;
    final issue = widget.issue;
    final title = _title.text.trim(), date = _date.text.trim();
    if (title.isEmpty || date.isEmpty) {
      showToast(context, 'اسم العدد والتاريخ مينفعش يبقوا فاضيين.');
      return;
    }
    if (!issue.remote && (_pdf == null || _cover == null)) {
      showToast(context, 'العدد ده جوه التطبيق: اختار الـPDF والغلاف بتوعه عشان يتحوّل لعدد عادي ويتعدّل.');
      return;
    }
    setState(() => _busy = true);
    var done = false;
    try {
      await app.updateIssue(n: issue.n, title: title, date: date, pdf: _pdf, cover: _cover);
      done = true;
    } on BackendException catch (e) {
      if (mounted) {
        showToast(
          context,
          switch (e.code) {
            'type' => 'الملف لازم يكون PDF، والغلاف jpg أو png أو webp.',
            'size' => 'الملف كبير: الحد الأقصى ٥٠ ميجا للـPDF و١٠ ميجا للغلاف.',
            'forbidden' => 'مش مسموحلك تعدّل. ادخل بحساب المشرف (وسجّل خروج ودخول تاني).',
            'pdf' => 'اختار ملف الـPDF.',
            _ => 'مقدرناش نحفظ التعديل. جرّب تاني.',
          },
        );
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نحفظ التعديل. جرّب تاني.');
    }
    if (!mounted) return;
    if (done) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  Widget _filePick({required String label, required UploadFile? file, required VoidCallback onPick}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : onPick,
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: Text(file == null ? label : 'غيّر الملف'),
          ),
          if (file != null) Directionality(textDirection: TextDirection.ltr, child: Text(_fileSize(file), style: const TextStyle(fontSize: 13))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final fresh = !issue.remote;
    return AlertDialog(
      title: Text('تعديل العدد ${arNum(issue.n)}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (fresh)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('العدد ده جوه التطبيق. لتعديله كله ارفع الـPDF والغلاف بتوعه، وبعدها يبقى عدد عادي تقدر تعدّله وتحذفه.', style: TextStyle(fontSize: 14)),
              ),
            TextField(controller: _title, enabled: !_busy, decoration: const InputDecoration(labelText: 'اسم العدد')),
            const SizedBox(height: 8),
            TextField(controller: _date, enabled: !_busy, decoration: const InputDecoration(labelText: 'تاريخ النزول')),
            const SizedBox(height: 16),
            _filePick(label: fresh ? 'اختار الـPDF' : 'استبدل الـPDF (اختياري)', file: _pdf, onPick: _pickPdf),
            _filePick(label: fresh ? 'اختار الغلاف' : 'استبدل الغلاف (اختياري)', file: _cover, onPick: _pickCover),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('إلغاء')),
        TextButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'جاري الحفظ...' : 'احفظ')),
      ],
    );
  }
}

// ===== فورم رفع عدد جديد =====
class _UploadIssueForm extends StatefulWidget {
  const _UploadIssueForm();
  @override
  State<_UploadIssueForm> createState() => _UploadIssueFormState();
}

class _UploadIssueFormState extends State<_UploadIssueForm> {
  bool _open = false, _busy = false;
  int? _n;
  UploadFile? _pdf, _cover;
  final _title = TextEditingController(), _date = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<UploadFile?> _pick(List<String> exts) async {
    try {
      // file_picker 12 وما بعده: دوال static (من غير .platform)، والمحتوى بيتقري بـreadAsBytes
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: exts);
      if (f == null) return null;
      return UploadFile(f.name, await f.readAsBytes());
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نفتح اختيار الملفات.');
      return null;
    }
  }

  Future<void> _submit() async {
    final app = context.app;
    final n = _n;
    final pdf = _pdf;
    if (n == null || _title.text.trim().isEmpty || _date.text.trim().isEmpty || pdf == null) {
      showToast(context, 'املا الحقول واختار ملف الـPDF.');
      return;
    }
    setState(() => _busy = true);
    try {
      await app.addIssue(IssueUpload(n: n, title: _title.text.trim(), date: _date.text.trim(), pdf: pdf, cover: _cover));
      if (!mounted) return;
      showToast(context, 'اتنشر العدد ${arNum(n)}، والمشتركين هيوصلهم إشعار وإيميل.');
      setState(() {
        _title.clear();
        _date.clear();
        _pdf = null;
        _cover = null;
      });
    } on BackendException catch (e) {
      if (mounted) {
        showToast(
          context,
          switch (e.code) {
            'type' => 'الملف لازم يكون PDF، والغلاف jpg أو png أو webp.',
            'size' => 'الملف كبير: الحد الأقصى ٥٠ ميجا للـPDF و١٠ ميجا للغلاف.',
            'forbidden' => 'مش مسموحلك ترفع. ادخل بحساب المشرف (وسجّل خروج ودخول تاني لو لسه مشغّل admin_setup.sql).',
            _ => 'مقدرناش ننشر العدد. اتأكد من الاتصال وإنك شغّلت admin_features.sql وجرّب تاني.',
          },
        );
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش ننشر العدد. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(UploadFile f) => '${f.name} · ${(f.bytes.lengthInBytes / 1048576).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    // العدد الأول (اللي جوه التطبيق) مينفعش يتستبدل من هنا. باقي الأرقام لسه فاضية أو اتنشرت قبل كده من الأدمن.
    final slots = [for (final i in context.app.issues) if (!i.out || i.remote) i];
    if (slots.isEmpty) return const SizedBox.shrink();
    final cur = slots.firstWhere((s) => s.n == _n, orElse: () => slots.first);
    _n = cur.n;

    InputDecoration deco() => InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFFFFAF0),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
        );
    final inStyle = bodyStyle(const Color(0xFF12281F), 16, w: FontWeight.w500, height: 1.5);
    Widget lbl(String t, Widget f) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: bodyStyle(kDeepGreen, 16, w: FontWeight.w700, height: 1.6)),
            const SizedBox(height: 4),
            f,
          ]),
        );
    Widget pill(String t, VoidCallback? f, {IconData? icon, bool outlined = false}) => Tap(
          onTap: f ?? () {},
          label: t,
          builder: (c, s) => AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            decoration: BoxDecoration(
              color: outlined ? const Color(0xFFFFFAF0) : (f == null ? pal.muted : (s.hover ? pal.g2 : kDeepGreen)),
              borderRadius: BorderRadius.circular(99),
              border: outlined ? Border.all(color: kDeepGreen, width: 3) : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 18, color: outlined ? kDeepGreen : pal.y), const SizedBox(width: 6)],
              Text(t, style: bodyStyle(outlined ? kDeepGreen : pal.y, 16, w: FontWeight.w700, height: 1.5)),
            ]),
          ),
        );
    Widget filePicker({required UploadFile? file, required String empty, required VoidCallback onPick, VoidCallback? onClear}) => Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            pill(file == null ? empty : 'غيّر الملف', _busy ? null : onPick, icon: Icons.upload_file_outlined, outlined: true),
            if (file != null) Directionality(textDirection: TextDirection.ltr, child: Text(_size(file), style: bodyStyle(kDeepGreen, 14.5, w: FontWeight.w600, height: 1.5))),
            if (file != null && onClear != null && !_busy) pill('شيله', onClear, outlined: true),
          ],
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tap(
          onTap: () => setState(() => _open = !_open),
          label: 'ارفع عدد جديد',
          selected: _open,
          radius: 12,
          builder: (c, s) => Text('＋ ارفع عدد جديد', style: headStyle(kDeepGreen, 24, height: 1.6)),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: kEase,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      lbl(
                        'رقم العدد',
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: cur.n,
                              isExpanded: true,
                              dropdownColor: const Color(0xFFFFFAF0),
                              style: inStyle,
                              items: [for (final s in slots) DropdownMenuItem(value: s.n, child: Text(s.remote ? 'العدد ${arNum(s.n)} (منشور: هيتستبدل)' : 'العدد ${arNum(s.n)}', style: inStyle))],
                              onChanged: _busy
                                  ? null
                                  : (v) => setState(() {
                                        _n = v;
                                        final s = slots.firstWhere((x) => x.n == v, orElse: () => cur);
                                        // اسم العدد اللي كنا حاطينه قبل كده بيتكتب لوحده لو الخانة فاضية
                                        if (_title.text.trim().isEmpty && s.title != 'قريبًا') _title.text = s.title;
                                      }),
                            ),
                          ),
                        ),
                      ),
                      lbl('اسم العدد', TextField(controller: _title, enabled: !_busy, style: inStyle, decoration: deco())),
                      lbl('تاريخ النزول', TextField(controller: _date, enabled: !_busy, style: inStyle, decoration: deco().copyWith(hintText: 'يناير ٢٠٢٧'))),
                      lbl('ملف الـPDF', filePicker(file: _pdf, empty: 'اختار الـPDF', onPick: () async => _set(await _pick(const ['pdf']), pdf: true))),
                      lbl(
                        'غلاف العدد (اختياري)',
                        filePicker(file: _cover, empty: 'اختار صورة الغلاف', onPick: () async => _set(await _pick(const ['jpg', 'jpeg', 'png', 'webp']), pdf: false), onClear: () => setState(() => _cover = null)),
                      ),
                      const SizedBox(height: 4),
                      Align(alignment: AlignmentDirectional.centerStart, child: pill(_busy ? 'جاري الرفع...' : 'انشر العدد', _busy ? null : _submit)),
                      const SizedBox(height: 10),
                      Text(
                        'المشتركين هيوصلهم إشعار وإيميل بالعدد الجديد. لو رفعت رقم منشور قبل كده، ملفاته بتتستبدل من غير إشعار جديد.',
                        style: bodyStyle(kDeepGreen, 14.5, w: FontWeight.w600, height: 1.7),
                      ),
                    ]),
                  ),
                ),
        ),
      ]),
    );
  }

  void _set(UploadFile? f, {required bool pdf}) {
    if (f == null || !mounted) return;
    setState(() {
      if (pdf) {
        _pdf = f;
      } else {
        _cover = f;
      }
    });
  }
}
