#!/usr/bin/env python3
"""Carica un AAB sul Google Play Store con la Google Play Developer API (v3).

Uso tipico:
    python3 tools/play_upload.py --list-tracks
    python3 tools/play_upload.py --track beta --status draft

La chiave dell'account di servizio si legge dalla variabile d'ambiente
PLAY_SERVICE_ACCOUNT_JSON, che deve contenere il percorso del file JSON.
Il file non va mai committato.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]
DEFAULT_AAB = "build/app/outputs/bundle/release/app-release.aab"
DEFAULT_NOTES = "docs/store/release_notes"
PACKAGE = "it.baubook.app"
STATUSES = ("draft", "inProgress", "halted", "completed")


def read_version(pubspec: Path) -> tuple[str, str]:
    """Legge 'version: 1.0.5+2019' e restituisce ('1.0.5', '2019')."""
    text = pubspec.read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([0-9.]+)\+(\d+)", text, re.MULTILINE)
    if not match:
        sys.exit(f"Versione non trovata in {pubspec}")
    return match.group(1), match.group(2)


def read_notes(folder: Path, version: str) -> list[dict]:
    """Legge le note di rilascio, un file per lingua: <version>/<locale>.txt."""
    base = folder / version
    if not base.is_dir():
        sys.exit(f"Cartella delle note mancante: {base}")
    notes = []
    for file in sorted(base.glob("*.txt")):
        text = file.read_text(encoding="utf-8").strip()
        if text:
            notes.append({"language": file.stem, "text": text})
    if not notes:
        sys.exit(f"Nessuna nota di rilascio in {base}")
    return notes


def service():
    key = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "")
    if not key or not Path(key).is_file():
        sys.exit(
            "Manca la chiave. Imposta PLAY_SERVICE_ACCOUNT_JSON con il percorso "
            "del file JSON dell'account di servizio."
        )
    try:
        from google.oauth2 import service_account
        from googleapiclient.discovery import build
    except ImportError:
        sys.exit(
            "Mancano le librerie. Esegui prima:\n"
            "  python3 -m venv tools/.venv\n"
            "  tools/.venv/bin/pip install google-api-python-client google-auth"
        )
    creds = service_account.Credentials.from_service_account_file(key, scopes=SCOPES)
    return build("androidpublisher", "v3", credentials=creds, cache_discovery=False)


def show_tracks(api) -> None:
    edit = api.edits().insert(body={}, packageName=PACKAGE).execute()
    try:
        tracks = api.edits().tracks().list(packageName=PACKAGE, editId=edit["id"]).execute()
        print("Tracce disponibili:")
        for track in tracks.get("tracks", []):
            releases = track.get("releases") or []
            state = releases[0].get("status", "-") if releases else "-"
            print(f"  {track['track']:<28} {state}")
    finally:
        api.edits().delete(packageName=PACKAGE, editId=edit["id"]).execute()


def upload(api, aab: Path, track_name: str, status: str, notes: list[dict],
           version_name: str, version_code: str, notes_on: bool) -> None:
    from googleapiclient.http import MediaFileUpload

    edit = api.edits().insert(body={}, packageName=PACKAGE).execute()
    edit_id = edit["id"]
    try:
        print(f"Carico {aab} ({aab.stat().st_size / 1024 / 1024:.1f} MB)...")
        bundle = api.edits().bundles().upload(
            packageName=PACKAGE,
            editId=edit_id,
            media_body=MediaFileUpload(str(aab), mimetype="application/octet-stream",
                                       resumable=True),
        ).execute()
        print(f"Bundle caricato, versionCode {bundle['versionCode']}")

        track = api.edits().tracks().get(
            packageName=PACKAGE, editId=edit_id, track=track_name).execute()
        release = {
            "name": version_name,
            "versionCodes": [str(bundle["versionCode"])],
            "status": status,
        }
        if notes_on:
            release["releaseNotes"] = notes
        old = track.get("releases", [])
        if old:
            release["versionCodes"] = sorted(
                {*release["versionCodes"], *[c for r in old for c in r.get("versionCodes", [])]},
                key=int,
            )
        track["releases"] = [release]
        api.edits().tracks().update(
            packageName=PACKAGE, editId=edit_id, track=track_name, body=track).execute()
        api.edits().commit(packageName=PACKAGE, editId=edit_id).execute()
        print(f"Fatto: versione {version_name} ({version_code}) sulla traccia "
              f"'{track_name}' con stato '{status}'.")
        if status == "draft":
            print("È una bozza: aprilo nel Play Console e premi 'Avvia pubblicazione'.")
    except Exception:
        try:
            api.edits().delete(packageName=PACKAGE, editId=edit_id).execute()
        except Exception:
            pass
        raise


def main() -> None:
    parser = argparse.ArgumentParser(description="Carica BauBook sul Play Store.")
    parser.add_argument("--aab", default=DEFAULT_AAB, help="percorso dell'AAB firmato")
    parser.add_argument("--track", default="beta", help="nome della traccia (vedi --list-tracks)")
    parser.add_argument("--status", default="draft", choices=STATUSES,
                        help="draft = bozza, inProgress = manda in revisione")
    parser.add_argument("--notes-dir", default=DEFAULT_NOTES, help="cartella delle note di rilascio")
    parser.add_argument("--no-notes", action="store_true", help="non inviare le note di rilascio")
    parser.add_argument("--list-tracks", action="store_true", help="elenca le tracce e esci")
    args = parser.parse_args()

    api = service()
    if args.list_tracks:
        show_tracks(api)
        return

    aab = Path(args.aab)
    if not aab.is_file():
        sys.exit(f"AAB non trovato: {aab}")
    version_name, version_code = read_version(Path("pubspec.yaml"))
    notes = [] if args.no_notes else read_notes(Path(args.notes_dir), version_name)
    upload(api, aab, args.track, args.status, notes, version_name, version_code,
           not args.no_notes)


if __name__ == "__main__":
    main()
