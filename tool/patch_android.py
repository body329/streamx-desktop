"""Adds what an IPTV player needs to the generated Android manifest.

Run after `flutter create`:  python tool/patch_android.py
 - INTERNET permission (release builds do not get it by default)
 - cleartext HTTP (most IPTV servers are plain http://)
 - app name "StreamX"
"""
import re
import sys

PATH = "android/app/src/main/AndroidManifest.xml"

try:
    xml = open(PATH, encoding="utf-8").read()
except FileNotFoundError:
    sys.exit(f"{PATH} not found - run `flutter create --platforms=android .` first")

if "android.permission.INTERNET" not in xml:
    xml = xml.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)

if "usesCleartextTraffic" not in xml:
    xml = xml.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)

xml = re.sub(r'android:label="[^"]*"', 'android:label="StreamX"', xml, count=1)

open(PATH, "w", encoding="utf-8").write(xml)
print("manifest patched")
