// الويب: الـPDF متاح كملف من الـassets، بنفتحه في تبويب جديد (والمتصفح بيسمح بالتنزيل منه)
import 'package:url_launcher/url_launcher.dart';

Future<bool> openPdfAsset(String assetPath, String filename) async {
  try {
    return await launchUrl(Uri.base.resolve('assets/$assetPath'), mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
