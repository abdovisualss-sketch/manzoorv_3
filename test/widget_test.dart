import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:manzour_app/data/content.dart';
import 'package:manzour_app/services/backend.dart';
import 'package:manzour_app/theme.dart';

void main() {
  test('الأرقام العربية', () {
    expect(arNum(2026), '٢٠٢٦');
  });

  test('اشتراك الإيميل: الأنواع بتتحفظ وتتقرأ', () {
    const s = Subscription(email: 'a@b.co', updates: false);
    expect(s.topics, ['issue', 'activity']);
    final back = Subscription.tryParse(jsonEncode(s.toJson()))!;
    expect(back.updates, false);
    expect(back.issues, true);
  });

  test('إشعار جاي من قاعدة البيانات', () {
    final n = Notice.fromJson({'id': 'x', 'kind': 'activity', 'title': 't', 'body': 'b', 'created_at': '2026-12-03T10:00:00Z', 'route': '/activities', 'issue': 2});
    expect(n.kind, NoticeKind.activity);
    expect(n.issue, 2);
    expect(noticeKindFrom('غلط'), NoticeKind.update);
  });

  test('الوقت بالعربي', () {
    final now = DateTime(2026, 12, 3, 12);
    expect(agoAr(now, now), 'دلوقتي');
    expect(agoAr(now.subtract(const Duration(minutes: 5)), now), 'من ٥ دقيقة');
    expect(agoAr(now.subtract(const Duration(days: 1)), now), 'امبارح');
  });
}
