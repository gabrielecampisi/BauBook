#!/usr/bin/env python3
"""Crea l'archivio originale, senza interpellare l'API casuale di DogAPI."""
import hashlib
import json
import re
import subprocess
import time
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CAT_URL = 'https://catfact.ninja/facts'
DOG_URL = 'https://github.com/kinduff/dogapi.dog'


def normalized(text):
    return ' '.join(unicodedata.normalize('NFKC', text).casefold().split())


def record(text, category, source, url):
    return {'id': category + '-' + hashlib.sha256(normalized(text).encode()).hexdigest()[:24],
            'category': category, 'fact': text.strip(), 'language': 'en',
            'source': source, 'source_url': url, 'review_status': 'unreviewed'}


def unique(items):
    return list({x['id']: x for x in reversed(items)}.values())[::-1]


def dogs():
    rows = []
    for line in (ROOT / 'seeds.txt').read_text(encoding='utf-8').splitlines():
        if line.lstrip().startswith('%('):
            match = re.fullmatch(r'\s*%\((.*)\),?\s*', line)
            if not match:
                raise ValueError(f'Voce non interpretabile: {line[:80]}')
            rows.append(record(match[1], 'cani', 'dogapi.dog (seeds storico)', DOG_URL))
    if not rows:
        raise ValueError('Archivio cani vuoto')
    print(f'Cani: {len(rows)} record sorgente, {len(unique(rows))} unici', flush=True)
    return unique(rows)


def cats():
    rows = []
    page = 1
    expected = None
    while True:
        url = f'{CAT_URL}?limit=100&page={page}'
        data = json.loads(subprocess.check_output(['curl', '--fail', '--silent', '--show-error', '--location',
                                                    '--retry', '2', '--max-time', '40', url]))
        if expected is None:
            expected = data['total']
        if data['total'] != expected or data['current_page'] != page or not data['data']:
            raise ValueError('Paginazione incoerente; archivio non sostituito')
        for item in data['data']:
            if not isinstance(item['fact'], str) or not item['fact'].strip():
                raise ValueError('Record gatto non valido')
            rows.append(record(item['fact'], 'gatti', 'catfact.ninja', CAT_URL))
        print(f'Gatti: pagina {page}/{data["last_page"]}, {len(rows)}/{expected}', flush=True)
        if page == data['last_page']:
            break
        page += 1
        time.sleep(.3)
    if len(rows) != expected:
        raise ValueError(f'Attesi {expected} record, ricevuti {len(rows)}')
    print(f'Gatti: {len(unique(rows))} unici', flush=True)
    return unique(rows)


def save(path, items):
    payload = {'count': len(items), 'facts': items}
    temporary = path.with_suffix('.json.tmp')
    temporary.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    temporary.replace(path)


def main():
    dog_rows, cat_rows = dogs(), cats()
    for name, rows in [('cani', dog_rows), ('gatti', cat_rows), ('baubook', dog_rows + cat_rows)]:
        save(ROOT / f'curiosita_{name}_originali.json', rows)
    print(f'Totale: {len(dog_rows)+len(cat_rows)} uniche. Da verificare prima della pubblicazione.')


if __name__ == '__main__':
    main()
