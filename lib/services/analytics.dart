import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../widgets/common.dart';

/// تسجيل مؤشرات بدون أسماء: كل جهاز بيتعدّ مرة واحدة لكل حدث
class Analytics {
  static Future<String>? _device;

  static Future<String> _load() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString('mz_device');
    if (id == null) {
      final r = Random.secure();
      id = List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join();
      await p.setString('mz_device', id);
    }
    return id;
  }

  static Future<void> track(String kind, {int issue = 0, String ref = '', String? platform}) async {
    if (!kBackendOn) return;
    try {
      await Supabase.instance.client.from('app_events').insert({
        'kind': kind,
        'issue': issue,
        'ref': ref,
        'platform': platform ?? (kIsWeb ? 'web' : defaultTargetPlatform.name),
        'device': await (_device ??= _load()),
      });
    } catch (_) {} // متسجّل قبل كده أو مفيش نت
  }
}

class LikeButton extends StatefulWidget {
  const LikeButton({super.key, required this.issue});
  final int issue;
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> {
  bool _liked = false;
  String get _key => 'mz_like_${widget.issue}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _liked = p.getBool(_key) ?? false);
    });
  }

  Future<void> _like() async {
    if (_liked) return;
    setState(() => _liked = true);
    Analytics.track('like', issue: widget.issue);
    (await SharedPreferences.getInstance()).setBool(_key, true);
  }

  @override
  Widget build(BuildContext context) => NBtn(label: _liked ? 'عجبك العدد' : 'عجبني', icon: _liked ? Icons.favorite : Icons.favorite_border, kind: BtnKind.coral, small: true, onTap: _like);
}
