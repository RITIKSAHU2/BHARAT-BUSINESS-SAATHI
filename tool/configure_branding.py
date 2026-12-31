from pathlib import Path
import shutil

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

# Legacy launcher icon densities.
for density in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
    target = res / f"mipmap-{density}"
    target.mkdir(parents=True, exist_ok=True)
    # Remove Flutter's generated PNGs first; Android treats same-name PNG/JPG
    # files as duplicate resources even when their extensions differ.
    for generated in ("ic_launcher.png", "ic_launcher_round.png"):
        stale = target / generated
        if stale.exists():
            stale.unlink()
    shutil.copy2(icon_source, target / "ic_launcher.jpg")
    shutil.copy2(icon_source, target / "ic_launcher_round.jpg")

(res / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)
(res / "mipmap-anydpi-v26" / "ic_launcher.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/bbs_app_icon"/>
</adaptive-icon>
""", encoding="utf-8")
(res / "mipmap-anydpi-v26" / "ic_launcher_round.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/bbs_app_icon"/>
</adaptive-icon>
""", encoding="utf-8")

(res / "values").mkdir(parents=True, exist_ok=True)
(res / "values" / "ic_launcher_background.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<resources><color name="ic_launcher_background">#101B34</color></resources>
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
