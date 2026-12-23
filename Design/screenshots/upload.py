#!/usr/bin/env python3
"""Uploads the screenshots capture.sh (and capture-mac.sh) made to the App Store version being prepared (en-US),
replacing what's there. iPhone and iPad shots go to the iOS version, Mac shots to the macOS version.

    Design/screenshots/upload.py            # every device in .build/screenshots/raw
    Design/screenshots/upload.py iphone     # one device
    Design/screenshots/upload.py mac        # the Mac's, from capture-mac.sh

Authenticates with the App Store Connect API through the `asc` helper (`asc token` prints a JWT; set ASC to its path
if it isn't at the default). Only a version that hasn't been submitted can be changed; the script refuses otherwise.
"""
import hashlib
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

APP_ID = "6839805704"
LOCALE = "en-US"
API = "https://api.appstoreconnect.apple.com"
ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / ".build/screenshots/raw"
# capture.sh's devices → App Store Connect's screenshot slots (6.9" iPhone, 13" iPad, Mac), and their platform.
DISPLAY_TYPES = {"iphone": "APP_IPHONE_67", "ipad": "APP_IPAD_PRO_3GEN_129", "mac": "APP_DESKTOP"}
PLATFORMS = {"iphone": "IOS", "ipad": "IOS", "mac": "MAC_OS"}
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}

_token = None


def token():
    global _token
    if _token is None:
        asc = os.environ.get("ASC", str(Path.home() / ".claude/skills/app-store-connect/asc"))
        _token = subprocess.run([asc, "token"], check=True, capture_output=True, text=True).stdout.strip()
    return _token


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            text = r.read()
            return json.loads(text) if text else None
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path}: {e.code} {e.read().decode()}")


def localization(platform):
    versions = call("GET", f"/v1/apps/{APP_ID}/appStoreVersions?filter[platform]={platform}"
                           "&fields[appStoreVersions]=versionString,appStoreState")["data"]
    editable = [v for v in versions if v["attributes"]["appStoreState"] in EDITABLE]
    if not editable:
        sys.exit(f"No {platform} version is being prepared; screenshots of a submitted version can't change.")
    v = editable[0]
    locs = call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]
    loc = next((l for l in locs if l["attributes"]["locale"] == LOCALE), None)
    if not loc:
        sys.exit(f"Version {v['attributes']['versionString']} has no {LOCALE} localization.")
    print(f"{platform} version {v['attributes']['versionString']} ({v['attributes']['appStoreState']}), {LOCALE}")
    return loc["id"]


def screenshot_set(loc_id, display_type):
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets"
                       f"?filter[screenshotDisplayType]={display_type}")["data"]
    if sets:
        s = sets[0]
        for shot in call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")["data"]:
            call("DELETE", f"/v1/appScreenshots/{shot['id']}")
        return s["id"]
    return call("POST", "/v1/appScreenshotSets", {"data": {
        "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": display_type},
        "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations",
                                                                    "id": loc_id}}}}})["data"]["id"]


def upload(set_id, path):
    data = path.read_bytes()
    shot = call("POST", "/v1/appScreenshots", {"data": {
        "type": "appScreenshots", "attributes": {"fileName": path.name, "fileSize": len(data)},
        "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
    for op in shot["attributes"]["uploadOperations"]:
        part = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                     headers={h["name"]: h["value"] for h in op["requestHeaders"]})
        urllib.request.urlopen(req).read()
    call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {
        "type": "appScreenshots", "id": shot["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    return shot["id"]


def wait_until_processed(ids):
    pending = set(ids)
    for _ in range(60):
        for i in list(pending):
            state = call("GET", f"/v1/appScreenshots/{i}")["data"]["attributes"]["assetDeliveryState"]["state"]
            if state == "COMPLETE":
                pending.discard(i)
            elif state == "FAILED":
                sys.exit(f"Screenshot {i} failed processing.")
        if not pending:
            return
        time.sleep(5)
    print(f"warning: {len(pending)} screenshots still processing", file=sys.stderr)


def main():
    devices = sys.argv[1:] or [d for d in DISPLAY_TYPES if (RAW / d).is_dir()]
    locs = {}
    for device in devices:
        platform = PLATFORMS[device]
        if platform not in locs:
            locs[platform] = localization(platform)
        loc_id = locs[platform]
        files = sorted((RAW / device).glob("*.png"))
        if not files:
            sys.exit(f"No screenshots in {RAW / device}; run capture.sh first.")
        set_id = screenshot_set(loc_id, DISPLAY_TYPES[device])
        ids = []
        for f in files:
            ids.append(upload(set_id, f))
            print(f"  {device}: {f.name}")
        wait_until_processed(ids)
        # Keep the listing in file-name order.
        call("PATCH", f"/v1/appScreenshotSets/{set_id}/relationships/appScreenshots",
             {"data": [{"type": "appScreenshots", "id": i} for i in ids]})
    print("Done.")


if __name__ == "__main__":
    main()
