"""Check the 1.1.0 handoff against the local StoreKit catalog and an exported IPA."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import struct
import zipfile

ROOT = Path(__file__).resolve().parent
IOS = ROOT.parents[1]
IAP_LOCALES = {
    "en_US": "en", "ja": "ja", "ko": "ko", "zh_CN": "zh-Hans", "zh_TW": "zh-Hant",
    "es_ES": "es", "pt_BR": "pt-BR", "fr_FR": "fr", "de_DE": "de",
}
LOCALES = set(IAP_LOCALES.values())
PACKS = ["midnightCafe", "moonlightAcademy", "orbitalNightShift", "dawnPatrol", "collection"]


def check(condition, label):
    if not condition:
        raise ValueError(label)


def verify_copy():
    listing = json.loads((ROOT / "metadata/app-store.json").read_text())
    updates = json.loads((ROOT / "whats-new.json").read_text())
    check(set(listing) == set(updates) == LOCALES, "Missing language")
    check(updates["en"] == (ROOT / "whats-new-en.txt").read_text().strip(), "English release notes")
    for locale, fields in listing.items():
        for key, limit in {"name": 30, "subtitle": 30, "promotionalText": 170, "description": 4000}.items():
            check(0 < len(fields[key].strip()) <= limit, (locale, key))
        check(0 < len(fields["keywords"].encode()) <= 100, (locale, "keyword bytes"))
        check(0 < len(updates[locale].strip()) <= 4000, (locale, "release notes"))
    products = json.loads((ROOT / "metadata/in-app-purchases.json").read_text())
    local = json.loads((IOS / "Commerce/Companions.storekit").read_text())["products"]
    check(products == json.loads((IOS / "Commerce/localization-draft.json").read_text())["products"], "IAP draft")
    check(len(local) == len(products) == len(PACKS), "Product count")
    for pack in PACKS:
        pid = f"app.banke.companions.{pack}.v1"
        entry = next(p for p in local if p["productID"] == pid)
        check(entry["type"] == "NonConsumable", pid)
        check(entry["displayPrice"] == ("8.99" if pack == "collection" else "3.99"), pid)
        rows = entry["localizations"]
        check({"productID": pid, "localizations": rows} in products, pid)
        check(len(rows) == len(LOCALES) and {r["locale"] for r in rows} == IAP_LOCALES.keys(), pid)
        for row in rows:
            check(0 < len(row["displayName"]) <= 30 and 0 < len(row["description"]) <= 45, row)
            lang = IAP_LOCALES[row["locale"]]
            name = row["displayName"].casefold()
            check(name in listing[lang]["description"].casefold(), (lang, pid, "listing"))
            if pack == "dawnPatrol":
                check(name in updates[lang].casefold(), (lang, pid, "release notes"))


def verify_screenshots():
    stories = ["01-mochi-focus", "02-pip-focus", "03-pebble-focus", "04-your-rhythm",
               "05-companion-packs", "06-luna-focus", "07-dawn-patrol"]
    images = [ROOT / "screenshots/iphone" / f"{name}.png" for name in stories]
    images.extend(ROOT / "iap-review" / f"iap-{pack}-purchase.png" for pack in PACKS)
    for image in images:
        with image.open("rb") as handle:
            header = handle.read(26)
        check(header.startswith(b"\x89PNG\r\n\x1a\n") and header[25] == 2, image)
        check(struct.unpack(">II", header[16:24]) == (1206, 2622), image)
        check(image.stat().st_size < 10 * 1024 * 1024, image)


def verify_ipa(ipa):
    with zipfile.ZipFile(ipa) as archive:
        app = "Payload/Banke.app/"
        widget = app + "PlugIns/BankeWidgets.appex/"
        names = set(archive.namelist())
        check(not any(".storekit" in n or ".xctest" in n or "StoreKitTest" in n for n in names), "Test resources")
        for bundle, suffix in [(app, ""), (widget, ".widgets")]:
            info = plistlib.loads(archive.read(bundle + "Info.plist"))
            check(info["CFBundleIdentifier"] == "app.banke.timer" + suffix, bundle)
            check(info["CFBundleShortVersionString"] == ROOT.name and info["CFBundleVersion"] == "1", bundle)
            for lang in LOCALES:
                check(bundle + lang + ".lproj/Localizable.strings" in names, (bundle, lang))
            check(bundle + "Assets.car" in names, bundle)
            if bundle == app:
                check(info["NSSupportsLiveActivities"], "Live Activities")
                for name in ["PrivacyInfo.xcprivacy", "completion.wav", *info["UIAppFonts"]]:
                    check(app + name in names, name)
        source = IOS / "Banke"
        voices = list((source / "Audio/Voices").rglob("*.m4a"))
        check(len(voices) == sum(n.endswith(".m4a") for n in names) == 1248, "Voice count")
        for clip in voices:
            check(archive.read(app + clip.relative_to(source).as_posix()) == clip.read_bytes(), clip)
    print("IPA SHA-256", hashlib.sha256(ipa.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path, nargs="?", default=IOS / "ReleaseArtifacts/TickKin-1.1.0-1-rc2-AppStore/Banke.ipa")
    args = parser.parse_args()
    verify_copy()
    verify_screenshots()
    verify_ipa(args.ipa)
    print("Verified 9 languages, 5 products, 12 captures, app and widget bundles, and 1,248 voice files.")
