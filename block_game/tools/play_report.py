#!/usr/bin/env python3
"""Ежедневная сводка Cascado из Google Play (только чтение, ничего не меняет).

Ключ помощника — переменная окружения PLAY_SA_B64 (base64 от JSON служебного аккаунта;
допускается лишняя приставка «PLAY_SA_B64=» в начале значения). Ключ и токены не печатаются.
Печатает сводку по-русски: треки и выпуски, игроки и сбои за последние дни (если Google
уже отдаёт данные), свежие отзывы. Запуск: python3 tools/play_report.py
"""
import base64
import datetime
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

PKG = "com.owlightgames.cascado"


def _b64(b: bytes) -> bytes:
    return base64.urlsafe_b64encode(b).rstrip(b"=")


def token(scopes: str) -> str:
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding

    v = os.environ.get("PLAY_SA_B64", "").strip()
    if v.startswith("PLAY_SA_B64="):
        v = v[len("PLAY_SA_B64="):]
    if not v:
        sys.exit("Нет переменной PLAY_SA_B64 — помощник не настроен в этой среде.")
    sa = json.loads(base64.b64decode(v))
    now = int(time.time())
    head = _b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claim = _b64(json.dumps({"iss": sa["client_email"], "scope": scopes,
                             "aud": "https://oauth2.googleapis.com/token",
                             "iat": now, "exp": now + 3600}).encode())
    key = serialization.load_pem_private_key(sa["private_key"].encode(), None)
    sig = _b64(key.sign(head + b"." + claim, padding.PKCS1v15(), hashes.SHA256()))
    body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                   "assertion": (head + b"." + claim + b"." + sig).decode()}).encode()
    return json.load(urllib.request.urlopen("https://oauth2.googleapis.com/token", body))["access_token"]


def call(tok, url, body=None, method=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"},
                                 method=method or ("POST" if body is not None else "GET"))
    try:
        raw = urllib.request.urlopen(req).read()
        return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        return {"_error": e.code, "_msg": e.read().decode()[:200]}


def tracks(tok):
    base = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}/edits"
    ed = call(tok, base, {})
    if "_error" in ed:
        return [f"Треки: не удалось прочитать (ошибка {ed['_error']})."]
    out = []
    try:
        for t in call(tok, f"{base}/{ed['id']}/tracks").get("tracks", []):
            for r in t.get("releases", []):
                out.append(f"• {t['track']}: {r.get('name', '?')} — {r.get('status', '?')}")
    finally:
        call(tok, f"{base}/{ed['id']}", method="DELETE")  # временная правка, без commit
    return out or ["• выпусков нет"]


def vitals(tok):
    base = f"https://playdeveloperreporting.googleapis.com/v1beta1/apps/{PKG}"
    out = []
    for ms, rate, label in (("crashRateMetricSet", "crashRate", "сбои"), ("anrRateMetricSet", "anrRate", "зависания (ANR)")):
        meta = call(tok, f"{base}/{ms}")
        end = None
        for f in meta.get("freshnessInfo", {}).get("freshnesses", []):
            if f.get("aggregationPeriod") == "DAILY":
                end = f.get("latestEndTime")
        if not end:
            continue
        e = datetime.date(end["year"], end["month"], end["day"])
        s = e - datetime.timedelta(days=7)
        tz = end.get("timeZone", {"id": "America/Los_Angeles"})
        d = lambda x: {"year": x.year, "month": x.month, "day": x.day, "timeZone": tz}
        q = call(tok, f"{base}/{ms}:query", {"timelineSpec": {"aggregationPeriod": "DAILY", "startTime": d(s), "endTime": d(e)},
                                             "metrics": ["distinctUsers", rate]})
        rows = q.get("rows", [])
        if not rows:
            continue
        for r in rows[-3:]:
            st = r["startTime"]
            vals = {m["metric"]: m.get("decimalValue", {}).get("value") for m in r.get("metrics", [])}
            users = vals.get("distinctUsers")
            rv = vals.get(rate)
            pct = f"{float(rv) * 100:.1f}%" if rv not in (None, "") else "—"
            out.append(f"• {st['day']:02d}.{st['month']:02d}: игроков {users}, {label} {pct}")
    return out


def reviews(tok):
    r = call(tok, f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}/reviews?maxResults=10")
    out = []
    for rv in r.get("reviews", []):
        for c in rv.get("comments", []):
            uc = c.get("userComment")
            if uc:
                out.append(f"• {uc.get('starRating', '?')}★: {uc.get('text', '').strip()[:200]}")
    return out


def main():
    tok_pub = token("https://www.googleapis.com/auth/androidpublisher")
    tok_rep = token("https://www.googleapis.com/auth/playdeveloperreporting")
    print("Сводка Cascado из Google Play")
    print("Выпуски:")
    print("\n".join(tracks(tok_pub)))
    v = vitals(tok_rep)
    print("Игроки и стабильность за последние дни:")
    print("\n".join(v) if v else "• Google пока не отдаёт данные (мало игроков или задержка ~сутки).")
    rv = reviews(tok_pub)
    print("Новые отзывы:")
    print("\n".join(rv) if rv else "• отзывов нет")


if __name__ == "__main__":
    main()
