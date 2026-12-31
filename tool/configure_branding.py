from pathlib import Path
import shutil
from PIL import Image, ImageChops, ImageStat

root = Path("android/app/src/main")
res = root / "res"
assets = Path("assets/branding")
icon_source = assets / "bbs_app_icon.jpg"
splash_source = assets / "bbs_splash_screen.jpg"
if not icon_source.is_file() or not splash_source.is_file():
    raise SystemExit("Approved branding images are missing from assets/branding")

# Keep the supplied app icon artwork intact; Android applies the launcher mask.
(res / "drawable-nodpi").mkdir(parents=True, exist_ok=True)
shutil.copy2(icon_source, res / "drawable-nodpi" / "bbs_app_icon.jpg")
shutil.copy2(splash_source, res / "drawable-nodpi" / "bbs_splash_screen.jpg")

# Prepare a tightly framed, launcher-friendly icon from the approved artwork.
# Trim only the outer near-white margins, then center it on a clean square canvas.
with Image.open(icon_source) as original:
    icon = original.convert("RGB")
    corner = Image.new("RGB", (1, 1), tuple(int(v) for v in ImageStat.Stat(icon.crop((0, 0, min(24, icon.width), min(24, icon.height)))).mean))
    diff = ImageChops.difference(icon, corner.resize(icon.size))
    mask = diff.convert("L").point(lambda value: 255 if value > 24 else 0)
    bounds = mask.getbbox()
    if bounds:
        icon = icon.crop(bounds)
    icon.thumbnail((430, 430), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (512, 512), (255, 255, 255, 255))
    canvas.alpha_composite(icon.convert("RGBA"), ((512 - icon.width) // 2, (512 - icon.height) // 2))
    icon_png = res / "drawable-nodpi" / "bbs_app_icon_foreground.png"
    canvas.save(icon_png, format="PNG", optimize=True)

# Generate density-specific launcher PNGs, replacing Flutter's default resources.
density_sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
for density, size in density_sizes.items():
    target = res / f"mipmap-{density}"
    target.mkdir(parents=True, exist_ok=True)
    rendered = canvas.resize((size, size), Image.Resampling.LANCZOS)
    rendered.save(target / "ic_launcher.png", format="PNG", optimize=True)
    rendered.save(target / "ic_launcher_round.png", format="PNG", optimize=True)

(res / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)
adaptive = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/bbs_app_icon_foreground"/>
</adaptive-icon>
"""
(res / "mipmap-anydpi-v26" / "ic_launcher.xml").write_text(adaptive, encoding="utf-8")
(res / "mipmap-anydpi-v26" / "ic_launcher_round.xml").write_text(adaptive, encoding="utf-8")

(res / "values").mkdir(parents=True, exist_ok=True)
(res / "values" / "ic_launcher_background.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<resources><color name="ic_launcher_background">#FFFFFF</color></resources>
""", encoding="utf-8")

# Full approved portrait artwork for the native launch screen. No baked-in loading label.
(res / "drawable").mkdir(parents=True, exist_ok=True)
launch_xml = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@android:color/white"/>
    <item>
        <bitmap android:src="@drawable/bbs_splash_screen" android:gravity="fill"/>
    </item>
</layer-list>
"""
(res / "drawable" / "launch_background.xml").write_text(launch_xml, encoding="utf-8")
(res / "drawable-v21").mkdir(parents=True, exist_ok=True)
(res / "drawable-v21" / "launch_background.xml").write_text(launch_xml, encoding="utf-8")

manifest = root / "AndroidManifest.xml"
if not manifest.is_file():
    raise SystemExit("AndroidManifest.xml was not generated")
text = manifest.read_text(encoding="utf-8")
if 'android:icon="@mipmap/ic_launcher"' not in text:
    text = text.replace("<application", '<application android:icon="@mipmap/ic_launcher" android:roundIcon="@mipmap/ic_launcher_round"', 1)
elif 'android:roundIcon=' not in text:
    text = text.replace('android:icon="@mipmap/ic_launcher"', 'android:icon="@mipmap/ic_launcher" android:roundIcon="@mipmap/ic_launcher_round"', 1)
manifest.write_text(text, encoding="utf-8")
print("Applied the user's approved BHARAT BUSINESS SAATHI app icon and full splash artwork.")
