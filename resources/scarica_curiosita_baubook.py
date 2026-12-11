#!/usr/bin/env python3
"""Scarica curiosita' originali in inglese da catfact.ninja e dogapi.dog.
Uso: python scarica_curiosita_baubook.py
Richiede solo Python 3, connessione Internet e nessuna API key.
"""
import json
import time
import urllib.request
import urllib.parse
from pathlib import Path

OUT = Path(__file__).resolve().parent
HEADERS = {'User-Agent': 'BauBook-Facts-Archiver/1.0', 'Accept': 'application/json'}

def get(url, attempts=4):
    for n in range(attempts):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=25) as response:
                return json.load(response)
        except Exception as exc:
            if n == attempts - 1:
                raise RuntimeError(f'Errore su {url}: {exc}') from exc
            time.sleep(min(20, 2 ** n * 2))

def save(filename, items):
    path = OUT / filename
    path.write_text(json.dumps({'count': len(items), 'facts': items}, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'Salvati {len(items)} record: {path}', flush=True)

def cats():
    result = {}
    page = 1
    while True:
        payload = get(f'https://catfact.ninja/facts?limit=100&page={page}')
        data = payload.get('data', [])
        if not data:
            break
        for item in data:
            text = (item.get('fact') or '').strip()
            if text:
                result.setdefault(text.casefold(), {'id': len(result)+1, 'category': 'gatti', 'fact': text, 'language': 'en', 'source': 'catfact.ninja'})
        last_page = payload.get('last_page')
        print(f'Gatti: pagina {page}/{last_page or "?"}, unici {len(result)}', flush=True)
        if (last_page and page >= last_page) or not payload.get('next_page_url'):
            break
        page += 1
        time.sleep(0.25)
    items = list(result.values())
    save('curiosita_gatti_originali.json', items)
    return items

def dogs():
    # L'API restituisce soltanto 1-5 fatti casuali per chiamata, senza endpoint di elenco completo.
    # Si prova a raccogliere i 483 fatti dichiarati, senza garantire completezza.
    expected = 483
    max_calls = 5500
    stall_limit = 1200
    result = {}
    last_new = 0
    for call in range(1, max_calls + 1):
        payload = get('https://dogapi.dog/api/v2/facts?limit=5')
        for entry in payload.get('data', []):
            attrs = entry.get('attributes') or {}
            text = (attrs.get('body') or '').strip()
            key = str(entry.get('id') or text.casefold())
            if text and key not in result:
                result[key] = {'id': len(result)+1, 'category': 'cani', 'fact': text, 'language': 'en', 'source': 'dogapi.dog', 'source_id': entry.get('id')}
                last_new = call
        if call % 100 == 0:
            print(f'Cani: {len(result)}/{expected} unici, richieste {call}', flush=True)
            save('curiosita_cani_originali.json', list(result.values()))
        if len(result) >= expected or call - last_new >= stall_limit:
            break
        time.sleep(0.24)  # sotto il limite di 300 richieste/minuto
    items = list(result.values())
    save('curiosita_cani_originali.json', items)
    if len(items) < expected:
        print('ATTENZIONE: API casuale; non e\' garantita la raccolta di tutti i 483 fatti.', flush=True)
    return items

def main():
    all_items = []
    for label, fn in [('gatti', cats), ('cani', dogs)]:
        try:
            all_items.extend(fn())
        except Exception as exc:
            print(f'Errore durante il download {label}: {exc}', flush=True)
    save('curiosita_baubook_originali.json', all_items)
    print('Finito. Testi originali non tradotti e non verificati scientificamente.', flush=True)

if __name__ == '__main__':
    main()
