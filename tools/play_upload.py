#!/usr/bin/env python3
"""Carica un AAB sul Google Play Store con la Google Play Developer API (v3).

Uso tipico:
    python3 tools/play_upload.py --login          # una volta sola, apre il browser
    python3 tools/play_upload.py --list-tracks
    python3 tools/play_upload.py --track beta --status draft

Due modi per autenticarsi:

1. Accesso utente (OAuth), consigliato se l'organizzazione blocca le chiavi:
   il primo comando salva un token in ~/.config/baubook/play_token.json.
   Serve il JSON del client OAuth "Applicazione desktop" nel percorso indicato da
   PLAY_OAUTH_CLIENT_JSON.
2. Account di servizio: il percorso della chiave JSON si legge dalla variabile
   d'ambiente PLAY_SERVICE_ACCOUNT_JSON.

Nessuno dei due file va mai committato.
"""

from __future__ import annotations

import argparse
import os
import re
import socket
import sys
import time
from pathlib import Path

SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]
CLIENT_ENV = "PLAY_OAUTH_CLIENT_JSON"
TOKEN_PATH = Path.home() / ".config" / "baubook" / "play_token.json"
DEFAULT_AAB = "build/app/outputs/bundle/release/app-release.aab"
DEFAULT_CHANGELOG = "changelog.md"
PACKAGE = "it.baubook.app"
STATUSES = ("draft", "inProgress", "halted", "completed")


def read_version(pubspec: Path) -> tuple[str, str]:
    """Legge 'version: 1.0.5+2019' e restituisce ('1.0.5', '2019')."""
    text = pubspec.read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([0-9.]+)\+(\d+)", text, re.MULTILINE)
    if not match:
        sys.exit(f"Versione non trovata in {pubspec}")
    return match.group(1), match.group(2)


def read_notes(changelog: Path, version: str) -> list[dict]:
    """Legge le note di rilascio dal file changelog.md.

    Cerca la sezione '## Versione <version>' e legge il blocco ```text con le
    voci <it-IT>...</it-IT>, una per lingua.
    """
    if not changelog.is_file():
        sys.exit(f"Changelog mancante: {changelog}")
    text = changelog.read_text(encoding="utf-8")
    start = text.find(f"## Versione {version}")
    if start == -1:
        sys.exit(f"Versione {version} non trovata in {changelog}")
    section = text[start:]
    end = section.find("\n## Versione", 1)
    if end != -1:
        section = section[:end]
    block = re.search(r"```text\n(.*?)```", section, re.S)
    if not block:
        sys.exit(f"Nessun blocco di note in {changelog} per la versione {version}")
    notes = [
        {"language": locale, "text": body.strip()}
        for locale, body in re.findall(
            r"<([A-Za-z-]+)>\n(.*?)\n</\1>", block.group(1), re.S)
        if body.strip()
    ]
    if not notes:
        sys.exit(f"Nessuna nota di rilascio in {changelog} per la versione {version}")
    return notes


def user_credentials(login: bool):
    """Credenziali dell'utente: token salvato, oppure nuovo login nel browser."""
    from google.auth.transport.requests import Request
    from google.oauth2.credentials import Credentials

    if TOKEN_PATH.is_file():
        creds = Credentials.from_authorized_user_file(str(TOKEN_PATH), SCOPES)
    elif login:
        client = os.environ.get(CLIENT_ENV, "")
        if not client or not Path(client).is_file():
            sys.exit(
                "Per il primo accesso serve il JSON del client OAuth. Imposta "
                f"{CLIENT_ENV} con il percorso del file."
            )
        from google_auth_oauthlib.flow import InstalledAppFlow

        flow = InstalledAppFlow.from_client_secrets_file(client, SCOPES)
        creds = flow.run_local_server(port=0, prompt="consent")
        TOKEN_PATH.parent.mkdir(parents=True, exist_ok=True)
        TOKEN_PATH.write_text(creds.to_json(), encoding="utf-8")
        os.chmod(TOKEN_PATH, 0o600)
        print(f"Accesso salvato in {TOKEN_PATH}")
    else:
        sys.exit(
            "Nessun accesso salvato. Esegui prima:\n"
            "  tools/.venv/bin/python tools/play_upload.py --login"
        )

    if not creds.valid:
        if creds.expired and creds.refresh_token:
            creds.refresh(Request())
            TOKEN_PATH.write_text(creds.to_json(), encoding="utf-8")
        else:
            sys.exit("Accesso scaduto. Rifai il login con --login.")
    return creds


def service(login: bool = False):
    try:
        from googleapiclient.discovery import build
    except ImportError:
        sys.exit(
            "Mancano le librerie. Esegui prima:\n"
            "  python3 -m venv tools/.venv\n"
            "  tools/.venv/bin/pip install google-api-python-client google-auth "
            "google-auth-oauthlib"
        )

    key = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "")
    if key and Path(key).is_file():
        from google.oauth2 import service_account

        creds = service_account.Credentials.from_service_account_file(key, scopes=SCOPES)
    else:
        creds = user_credentials(login)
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
        request = api.edits().bundles().upload(
            packageName=PACKAGE,
            editId=edit_id,
            media_body=MediaFileUpload(str(aab), mimetype="application/octet-stream",
                                       resumable=True),
        )
        bundle = None
        for attempt in range(1, 4):
            try:
                bundle = request.execute()
                break
            except (socket.timeout, TimeoutError) as exc:
                print(f"Timeout di rete (tentativo {attempt}/3): {exc}")
                if attempt == 3:
                    raise
                time.sleep(10)
        print(f"Bundle caricato, versionCode {bundle['versionCode']}")

        track = api.edits().tracks().get(
            packageName=PACKAGE, editId=edit_id, track=track_name).execute()
        release = {
            "name": version_name,
            "versionCodes": [str(bundle["versionCode"])],
            "status": status,
        }
        if status == "inProgress":
            # Play richiede la quota di tester per una release in corso.
            release["userFraction"] = 0.999999
        if notes_on:
            release["releaseNotes"] = notes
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
    # Un AAB grande richiede più di 60 secondi per l'upload: alzo il timeout.
    socket.setdefaulttimeout(600)
    parser = argparse.ArgumentParser(description="Carica BauBook sul Play Store.")
    parser.add_argument("--aab", default=DEFAULT_AAB, help="percorso dell'AAB firmato")
    parser.add_argument("--track", default="beta", help="nome della traccia (vedi --list-tracks)")
    parser.add_argument("--status", default="draft", choices=STATUSES,
                        help="draft = bozza, inProgress = manda in revisione")
    parser.add_argument("--changelog", default=DEFAULT_CHANGELOG,
                        help="file con le note di rilascio (default: changelog.md)")
    parser.add_argument("--no-notes", action="store_true", help="non inviare le note di rilascio")
    parser.add_argument("--list-tracks", action="store_true", help="elenca le tracce e esci")
    parser.add_argument("--login", action="store_true",
                        help="apre il browser e salva l'accesso utente (una volta sola)")
    args = parser.parse_args()

    api = service(login=args.login)
    if args.login:
        print("Accesso pronto. Ora puoi usare --list-tracks e --track.")
        return
    if args.list_tracks:
        show_tracks(api)
        return

    aab = Path(args.aab)
    if not aab.is_file():
        sys.exit(f"AAB non trovato: {aab}")
    version_name, version_code = read_version(Path("pubspec.yaml"))
    notes = [] if args.no_notes else read_notes(Path(args.changelog), version_name)
    upload(api, aab, args.track, args.status, notes, version_name, version_code,
           not args.no_notes)


if __name__ == "__main__":
    main()
