# يحوّل ملف PDF للعدد إلى صور صفحات للقارئ، ويطبع الكود اللي تلصقه في kPages (lib/data/content.dart).
# التثبيت (مرة واحدة):   pip install pymupdf
# الاستخدام:            python tools/pdf_to_pages.py assets/downloads/manzour-issue-2.pdf 2
#                       (الرقم الأخير = رقم العدد، لو سبته فاضي يبقى ١)
import os, sys
try:
    import pymupdf as fitz  # PyMuPDF (الاسم الجديد)
except ImportError:
    try:
        import fitz  # PyMuPDF (الاسم القديم)
    except ImportError:
        sys.exit("محتاج تثبّت المكتبة الأول:  pip install pymupdf")

if len(sys.argv) < 2:
    sys.exit("الاستخدام: python tools/pdf_to_pages.py <ملف.pdf> [رقم العدد]")
pdf = sys.argv[1]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 1
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out_dir = os.path.join(root, "assets", "images", "pages", f"issue{n}")
os.makedirs(out_dir, exist_ok=True)

AR = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")
doc = fitz.open(pdf)
lines = []
for i, page in enumerate(doc, 1):
    name = f"p{i:02d}.jpg"
    page.get_pixmap(dpi=130).save(os.path.join(out_dir, name), jpg_quality=82)
    lines.append(f"    PageImg('assets/images/pages/issue{n}/{name}', '{f'صفحة {i}'.translate(AR)}'),")
    print("تم:", name)

print(f"\nخلصنا: {len(lines)} صفحة للعدد {n}.\n")
print("1) أضف السطر ده في pubspec.yaml تحت assets:")
print(f"    - assets/images/pages/issue{n}/\n")
print(f"2) الصق الكود ده جوه kPages في lib/data/content.dart:")
print(f"  {n}: [")
print("\n".join(lines))
print("  ],")
