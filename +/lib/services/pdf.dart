import 'analytics.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../widgets/common.dart';
import 'pdf_native.dart' if (dart.library.js_interop) 'pdf_web.dart' as impl;

/// «نزّل العدد PDF»
Future<void> downloadIssue(BuildContext context, Issue issue) async {
  Analytics.track('pdf', issue: issue.n);
  final path = issue.pdf;
  if (path == null) return;
  final ok = await impl.openPdfAsset(path, 'manzour-issue-${issue.n}.pdf');
  if (!ok && context.mounted) showToast(context, 'مقدرناش نفتح الملف. جرّب تاني أو ثبّت تطبيق PDF.');
}
