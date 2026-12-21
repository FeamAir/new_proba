#!/usr/bin/env python3
"""Выложить выпуск Cascado в закрытый тест (alpha) и обновить страницу магазина одним изменением.

ЗАПУСКАТЬ ТОЛЬКО ПОСЛЕ ЯВНОГО «ДА» ВЛАДИМИРА на эту версию (правило проекта).
Ключ — PLAY_SA_B64 (см. tools/play_report.py). Ключ и токены не печатаются.

python3 tools/play_publish.py --aab <файл.aab> --name "19 (0.19)" --texts store/listing/final_0_19 \
        --graphics store/graphics_0_19 [--dry-run]
--dry-run: всё загрузить и проверить (validate), но НЕ отправлять (правка удаляется).
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(__file__))
from play_report import PKG, call, token  # noqa: E402

API = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}/edits"
UP = f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}/edits"


def upload(tok, url, path, ctype):
    data = open(path, "rb").read()
    req = urllib.request.Request(url + ("&" if "?" in url else "?") + "uploadType=media", data=data,
                                 headers={"Authorization": "Bearer " + tok, "Content-Type": ctype}, method="POST")
    try:
        return json.loads(urllib.request.urlopen(req, timeout=600).read() or b"{}")
    except urllib.error.HTTPError as e:
        sys.exit(f"Ошибка загрузки {os.path.basename(path)}: {e.code} {e.read().decode()[:300]}")


def must(r, what):
    if isinstance(r, dict) and "_error" in r:
        sys.exit(f"Ошибка ({what}): {r['_error']} {r['_msg']}")
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--aab", default="")
    ap.add_argument("--name", default="")
    ap.add_argument("--texts", required=True)
    ap.add_argument("--graphics", default="")
    ap.add_argument("--track", default="alpha")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--release-only", action="store_true", help="только выпуск, страницу магазина не трогать")
    ap.add_argument("--listing-only", action="store_true", help="только страница магазина (тексты, баннер, снимки), без выпуска")
    a = ap.parse_args()
    t = lambda f: open(os.path.join(a.texts, f), encoding="utf-8").read().strip()

    tok = token("https://www.googleapis.com/auth/androidpublisher")
    ed = must(call(tok, API, {}), "создание правки")["id"]
    try:
        if not a.listing_only:
            b = upload(tok, f"{UP}/{ed}/bundles", a.aab, "application/octet-stream")
            vc = int(b["versionCode"])
            print(f"Загружен файл игры: versionCode {vc}")
            notes = [{"language": "en-US", "text": t("en_notes.txt")}, {"language": "ru-RU", "text": t("ru_notes.txt")}]
            must(call(tok, f"{API}/{ed}/tracks/{a.track}",
                      {"track": a.track, "releases": [{"name": a.name, "versionCodes": [str(vc)], "status": "completed",
                                                        "releaseNotes": notes}]}, method="PUT"), "трек")
            print(f"Выпуск {a.name} назначен в трек {a.track}")
        for lang, pre in (() if a.release_only else (("en-US", "en"), ("ru-RU", "ru"))):
            must(call(tok, f"{API}/{ed}/listings/{lang}",
                      {"language": lang, "title": t(f"{pre}_title.txt"), "shortDescription": t(f"{pre}_short.txt"),
                       "fullDescription": t(f"{pre}_full.txt")}, method="PUT"), f"страница {lang}")
            for kind in ("phoneScreenshots", "featureGraphic"):
                must(call(tok, f"{API}/{ed}/listings/{lang}/{kind}", method="DELETE"), f"очистка {kind} {lang}")
            upload(tok, f"{UP}/{ed}/listings/{lang}/featureGraphic", os.path.join(a.graphics, "feature_1024x500.png"), "image/png")
            shots = os.path.join(a.graphics, f"phone_{pre}")
            for f in sorted(os.listdir(shots)):
                if f.endswith(".png"):
                    upload(tok, f"{UP}/{ed}/listings/{lang}/phoneScreenshots", os.path.join(shots, f), "image/png")
            print(f"Страница {lang}: тексты, баннер и снимки обновлены")
        must(call(tok, f"{API}/{ed}:validate", {}), "проверка")
        print("Проверка Google: без ошибок")
        if a.dry_run:
            call(tok, f"{API}/{ed}", method="DELETE")
            print("Пробный запуск: ничего не отправлено")
            return
        must(call(tok, f"{API}/{ed}:commit", {}), "отправка")
        print("Отправлено в Google Play на проверку")
    except SystemExit:
        call(tok, f"{API}/{ed}", method="DELETE")
        raise


if __name__ == "__main__":
    main()
