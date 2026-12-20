// أندرويد / iOS / ويندوز / ماك / لينكس: بنكتب الـPDF في ملف مؤقت ونفتحه بتطبيق الجهاز
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<bool> openPdfAsset(String assetPath, String filename) async {
  try {
    final data = await rootBundle.load(assetPath);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    final r = await OpenFilex.open(file.path);
    return r.type == ResultType.done;
  } catch (_) {
    return false;
  }
}
