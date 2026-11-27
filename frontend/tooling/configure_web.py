import html
import os
from pathlib import Path

web = Path(__file__).resolve().parents[1] / "web"
index = web / "index.html"
content = index.read_text()
marker = "  <!-- GOOGLE_MAPS_SCRIPT -->"
if marker not in content:
    raise SystemExit("Google Maps script marker is missing from web/index.html")

key = os.environ.get("GOOGLE_MAPS_API_KEY", "").strip()
script = ""
if key:
    script = f'  <script async defer src="https://maps.googleapis.com/maps/api/js?key={html.escape(key, quote=True)}"></script>'
content = content.replace(marker, script)
index.write_text(content)
