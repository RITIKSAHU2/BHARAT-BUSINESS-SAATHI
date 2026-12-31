from pathlib import Path

root = Path("android/app/src/main")
res = root / "res"
(res / "drawable").mkdir(parents=True, exist_ok=True)
(res / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)

# Clean, scalable BS monogram used by the adaptive launcher icon.
foreground = """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#FFFFFFFF" android:pathData="M25,23 L48,23 C62,23 69,30 69,41 C69,49 65,54 58,57 C68,59 74,66 74,76 C74,89 64,96 48,96 L25,96 Z M37,34 L37,52 L47,52 C54,52 58,49 58,43 C58,37 54,34 47,34 Z M37,63 L37,85 L48,85 C57,85 62,81 62,74 C62,67 57,63 48,63 Z"/>
    <path android:fillColor="#FFFFB547" android:pathData="M78,24 L89,24 L89,35 L78,35 Z"/>
    <path android:fillColor="#FF27AE78" android:pathData="M78,42 L89,42 L89,53 L78,53 Z"/>
</vector>
"""
(res / "drawable" / "ic_launcher_foreground.xml").write_text(foreground, encoding="utf-8")
(res / "mipmap-anydpi-v26" / "ic_launcher.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
""", encoding="utf-8")
(res / "mipmap-anydpi-v26" / "ic_launcher_round.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
""", encoding="utf-8")
(res / "values").mkdir(parents=True, exist_ok=True)
(res / "values" / "ic_launcher_background.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<resources><color name="ic_launcher_background">#1769C2</color></resources>
""", encoding="utf-8")

# Branded native launch screen: logo only, deliberately no "Loading..." text.
splash = """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="240dp" android:height="240dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#FF1769C2" android:pathData="M8,8 L100,8 L100,100 L8,100 Z"/>
    <path android:fillColor="#FFFFFFFF" android:pathData="M25,23 L48,23 C62,23 69,30 69,41 C69,49 65,54 58,57 C68,59 74,66 74,76 C74,89 64,96 48,96 L25,96 Z M37,34 L37,52 L47,52 C54,52 58,49 58,43 C58,37 54,34 47,34 Z M37,63 L37,85 L48,85 C57,85 62,81 62,74 C62,67 57,63 48,63 Z"/>
    <path android:fillColor="#FFFFB547" android:pathData="M78,24 L89,24 L89,35 L78,35 Z"/>
    <path android:fillColor="#FF27AE78" android:pathData="M78,42 L89,42 L89,53 L78,53 Z"/>
</vector>
"""
(res / "drawable" / "ic_splash_brand.xml").write_text(splash, encoding="utf-8")
(res / "drawable" / "launch_background.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@android:color/white"/>
    <item android:gravity="center" android:drawable="@drawable/ic_splash_brand"/>
</layer-list>
""", encoding="utf-8")

manifest = root / "AndroidManifest.xml"
if manifest.exists():
    text = manifest.read_text(encoding="utf-8")
    if 'android:icon="@mipmap/ic_launcher"' not in text:
        text = text.replace("<application", '<application android:icon="@mipmap/ic_launcher"', 1)
    manifest.write_text(text, encoding="utf-8")
else:
    raise SystemExit("AndroidManifest.xml was not generated")
print("Applied BHARAT BUSINESS SAATHI launcher icon and branded splash resources.")
