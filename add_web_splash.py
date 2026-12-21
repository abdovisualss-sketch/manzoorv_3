# حط الملف ده جنب pubspec.yaml وشغّله مرة واحدة:  python add_web_splash.py
import re
import shutil
import sys
from pathlib import Path

SNIPPET = """
  <div id="mz-splash"><i></i><i></i></div>
  <style>
    #mz-splash{position:fixed;inset:0;z-index:99999;background:#FF6B4B;
      display:flex;align-items:center;justify-content:center;gap:14px}
    #mz-splash i{width:34px;height:34px;border-radius:50%;background:#F4F1E9;
      animation:mz-hop .9s ease-in-out infinite}
    #mz-splash i+i{animation-delay:.15s}
    @keyframes mz-hop{50%{transform:translateY(-18px)}}
  </style>
  <script>
    (function () {
      function hide() { var s = document.getElementById('mz-splash'); if (s) s.remove(); }
      addEventListener('flutter-first-frame', hide);
      setTimeout(hide, 20000); // لو Flutter محمّلش، ما نفضلش حابسين الزائر
    })();
  </script>
"""

root = Path(__file__).resolve().parent
index = root / "web" / "index.html"
if not index.exists():
    sys.exit("web/index.html not found. Put this script next to pubspec.yaml.")

html = index.read_text(encoding="utf-8")
if 'id="mz-splash"' in html:
    sys.exit("Splash already added, nothing to do.")

new, count = re.subn(r"<body\b[^>]*>", lambda m: m.group(0) + SNIPPET, html, count=1, flags=re.I)
if not count:
    sys.exit("No <body> tag found in web/index.html.")

shutil.copy(index, root / "index.backup.html")
index.write_text(new, encoding="utf-8")
print("Done. Backup saved as index.backup.html")
