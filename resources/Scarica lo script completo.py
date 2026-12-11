#!/usr/bin/env python3
"""BauBook: importa curiosita' da CatFact, DogAPI e seeds.rb; unisce miti locali.
Python >=3.9, solo libreria standard. Eseguire: python baubook_importa_contenuti.py
Per i miti: collocare baubook_falsi_miti.json accanto a questo script,
oppure passare --miti /percorso/al/file.json.
"""
import argparse
import base64
import json
import re
import shutil
import subprocess
import sys
import time
import unicodedata
import urllib.error
import urllib.request
from pathlib import Path

RAW = 'https://raw.githubusercontent.com/kinduff/dog-api/master/db/seeds.rb'
GITHUB_API = 'https://api.github.com/repos/kinduff/dog-api/contents/db/seeds.rb?ref=master'
UA = {'User-Agent': 'BauBook-Offline-Importer/1.0', 'Accept': 'application/json'}


def request(url, retries=4):
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=35) as r:
                return r.read()
        except Exception as exc:
            if attempt == retries - 1:
                raise RuntimeError(f'{url}: {exc}') from exc
            time.sleep(min(20, 2 ** attempt))


def normalize(text):
    return ' '.join(unicodedata.normalize('NFKC', text).casefold().split())


def write_json(path, records, key='facts'):
    path.write_text(json.dumps({key: records, 'count': len(records)}, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'  {path.name}: {len(records)}', flush=True)


def download_seeds(out):
    target = out / 'seeds.rb'
    for method in ('raw', 'github_api', 'git'):
        try:
            if method == 'raw':
                content = request(RAW)
            elif method == 'github_api':
                payload = json.loads(request(GITHUB_API))
                content = base64.b64decode(payload['content'])
            else:
                if not shutil.which('git'):
                    continue
                import tempfile
                with tempfile.TemporaryDirectory() as tmp:
                    subprocess.run(['git', 'clone', '--quiet', '--depth', '1',
                                    'https://github.com/kinduff/dog-api.git', tmp],
                                   check=True, timeout=120)
                    content = (Path(tmp) / 'db' / 'seeds.rb').read_bytes()
            if len(content) < 100 or b'Fact' not in content and b'fact' not in content:
                raise ValueError('Contenuto inatteso')
            target.write_bytes(content)
            print(f'  seeds.rb scaricato con {method} ({len(content)} byte)')
            return content.decode('utf-8-sig')
        except Exception as exc:
            print(f'  Tentativo {method} fallito: {exc}')
    if target.exists():
        return target.read_text(encoding='utf-8-sig')
    raise RuntimeError('Impossibile scaricare seeds.rb; puoi copiarlo manualmente nella cartella output e riprovare.')


def ruby_unescape(text, quote):
    if quote == "'":
        return text.replace("\\'", "'").replace('\\\\', '\\')
    return (text.replace('\\n', '\n').replace('\\t', '\t')
            .replace('\\"', '"').replace('\\\\', '\\'))


def extract_seed_facts(source):
    # Parse non esecutivo: non esegue codice Ruby scaricato da Internet.
    # Supporta array di stringhe, stringhe passate a Fact.create e attributi body/fact/text.
    literals = re.compile(r'([\'\"])((?:\\.|(?!\1)[^\\])*?)\1', re.S)
    candidates = []
    # Prima prova: valori espliciti in create / attributi.
    for m in re.finditer(r'(?:Fact\.(?:create!?|new)|(?:body|fact|text)\s*:)\s*(?:\(\s*)?([\'\"])((?:\\.|(?!\1)[^\\])*?)\1', source, re.S):
        candidates.append(ruby_unescape(m.group(2), m.group(1)))
    # Se il file contiene un array di stringhe, tipico dei seeds, leggilo senza Ruby.
    for m in re.finditer(r'(?:facts|dog_facts|FACTS)\s*=\s*\[(.*?)\]', source, re.S | re.I):
        for token in literals.finditer(m.group(1)):
            candidates.append(ruby_unescape(token.group(2), token.group(1)))
    # Fallback per seeds con una curiosita' per riga, senza nome di array standard.
    if len(candidates) < 10:
        for line in source.splitlines():
            line = line.strip()
            if line.startswith(('#', 'puts ', 'require ', 'import ')):
                continue
            for m in literals.finditer(line):
                text = ruby_unescape(m.group(2), m.group(1)).strip()
                if len(text) >= 45 and (' ' in text) and not text.startswith(('http:', 'https:')):
                    candidates.append(text)
    unique = {}
    for text in candidates:
        text = ' '.join(text.split())
        if len(text) >= 30 and ' ' in text:
            unique.setdefault(normalize(text), text)
    return list(unique.values())


def get_cats():
    unique = {}
    page = 1
    while True:
        payload = json.loads(request(f'https://catfact.ninja/facts?limit=100&page={page}'))
        data = payload.get('data', [])
        if not data:
            break
        for item in data:
            text = str(item.get('fact') or '').strip()
            if text:
                unique.setdefault(normalize(text), text)
        last = payload.get('last_page')
        print(f'  Gatti pagina {page}/{last or "?"}: {len(unique)} uniche')
        if (last and page >= int(last)) or not payload.get('next_page_url'):
            break
        page += 1
        if page > 500:
            raise RuntimeError('Troppi risultati: interrotto per sicurezza')
        time.sleep(0.3)
    return list(unique.values())


def get_dogs(existing, max_calls=3000, patience=800):
    unique = {normalize(t): t for t in existing}
    previous = len(unique)
    no_new = 0
    for call in range(1, max_calls + 1):
        payload = json.loads(request('https://dogapi.dog/api/v2/facts?limit=5'))
        for item in payload.get('data', []):
            attrs = item.get('attributes') or {}
            text = str(attrs.get('body') or attrs.get('fact') or '').strip()
            if text:
                unique.setdefault(normalize(text), text)
        if len(unique) == previous:
            no_new += 1
        else:
            no_new = 0
            previous = len(unique)
        if call % 100 == 0:
            print(f'  Cani API: {len(unique)} uniche, {call} richieste')
        if len(unique) >= 483 or no_new >= patience:
            break
        time.sleep(0.25)  # sotto 300 richieste/minuto/IP
    return list(unique.values())


def records(texts, category, source):
    return [{'id': n, 'category': category, 'fact': t, 'language': 'en', 'source': source}
            for n, t in enumerate(texts, 1)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', default='baubook_contenuti', help='Cartella di destinazione')
    parser.add_argument('--miti', help='Percorso del JSON dei falsi miti gia creato per BauBook')
    parser.add_argument('--max-calls', type=int, default=3000, help='Massimo chiamate casuali DogAPI')
    parser.add_argument('--solo-seeds', action='store_true', help='Salta le API delle curiosita')
    args = parser.parse_args()
    out = Path(args.output).expanduser().resolve()
    out.mkdir(parents=True, exist_ok=True)
    print('BauBook: importazione contenuti')
    dogs, cats = [], []
    try:
        seed_text = download_seeds(out)
        dogs = extract_seed_facts(seed_text)
        write_json(out / 'cani_da_seeds.json', records(dogs, 'cani', 'kinduff/dog-api db/seeds.rb'))
        if len(dogs) < 20:
            print('ATTENZIONE: pochi record estratti; controlla il formato di seeds.rb.')
    except Exception as exc:
        print(f'ERRORE seeds.rb: {exc}', file=sys.stderr)
    if not args.solo_seeds:
        try:
            cats = get_cats()
            write_json(out / 'curiosita_gatti.json', records(cats, 'gatti', 'catfact.ninja'))
        except Exception as exc:
            print(f'ERRORE CatFact: {exc}', file=sys.stderr)
        try:
            dogs = get_dogs(dogs, max_calls=max(0, args.max_calls))
        except Exception as exc:
            print(f'ERRORE DogAPI: {exc}; salvo i dati gia recuperati da seeds.rb', file=sys.stderr)
    write_json(out / 'curiosita_cani.json', records(dogs, 'cani', 'kinduff seeds + dogapi.dog'))
    combined = records(dogs, 'cani', 'kinduff seeds + dogapi.dog') + records(cats, 'gatti', 'catfact.ninja')
    for n, item in enumerate(combined, 1):
        item['id'] = n
    write_json(out / 'curiosita_baubook.json', combined)

    # I miti non sono forniti dalle API. Importa il JSON di 209 miti creato in precedenza.
    myth_path = Path(args.miti) if args.miti else Path(__file__).resolve().parent / 'baubook_falsi_miti.json'
    if myth_path.exists():
        try:
            data = json.loads(myth_path.read_text(encoding='utf-8-sig'))
            myths = data['myths']
            if not isinstance(myths, list) or not all(isinstance(m, dict) and {'id','category','myth','truth'} <= m.keys() for m in myths):
                raise ValueError('Formato miti non valido')
            write_json(out / 'falsi_miti_baubook.json', myths, key='myths')
        except Exception as exc:
            print(f'ERRORE file miti: {exc}', file=sys.stderr)
    else:
        print(f'NOTA: miti non importati. Metti baubook_falsi_miti.json accanto allo script o usa --miti PERCORSO.')
    print('Fine. I facts sono originali in inglese, non validati scientificamente.')
    print('I 483 facts attuali di DogAPI non sono garantiti: endpoint casuale e seeds storico.')

if __name__ == '__main__':
    main()
