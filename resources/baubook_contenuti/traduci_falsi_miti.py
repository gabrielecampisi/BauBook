#!/usr/bin/env python3
"""Genera l'archivio offline di falsi miti in cinque lingue."""
import argparse
import csv
import os
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from traduci_curiosita import LANGUAGES, MODELS, atomic_json, translate

ROOT = Path(__file__).resolve().parent


def read_tsv(filename):
    with (ROOT / filename).open(encoding='utf-8', newline='') as file:
        return list(csv.DictReader(file, delimiter='|'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, default=Path(tempfile.gettempdir()) / 'baubook-argos-models')
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    rows = read_tsv('falsi_miti.tsv')
    sources = {row['id']: row for row in read_tsv('fonti_falsi_miti.tsv')}
    italian = {row['id']: row for row in read_tsv('falsi_miti_it.tsv')}
    assert set(italian) == {row['id'] for row in rows}
    assert rows and len({row['id'] for row in rows}) == len(rows)
    assert all(row['source'] in sources and row['category'] in ('cani', 'gatti', 'entrambi') and
               row['myth'].strip() and row['fact'].strip() for row in rows)
    texts = [{'id': row['id'] + ':' + field, 'fact': row[field]} for row in rows for field in ('myth', 'fact')]
    with ProcessPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as executor:
        pending = [executor.submit(translate, lang, texts, args.cache, 2) for lang in MODELS if lang != 'it']
        translated = dict(future.result() for future in pending)
    records = []
    for row in rows:
        translations = {}
        for lang in LANGUAGES:
            translations[lang] = {
                field: (row[field] if lang == 'en' else italian[row['id']][field] if lang == 'it' else translated[lang][row['id'] + ':' + field])
                .replace('▁', ' ').strip()
                for field in ('myth', 'fact')
            }
            assert all(translations[lang].values())
        source = sources[row['source']]
        records.append({
            'id': 'myth-' + row['id'], 'type': 'myth', 'category': row['category'], 'topic': row['topic'],
            'source': source['publisher'], 'source_url': source['url'],
            'source_checked_date': '2026-12-11',
            'review_status': 'source_checked_editorial_review_pending',
            'translation_status': 'mixed_editorial_and_machine_translation',
            'translation_status_by_language': {
                'en': 'original_editorial_draft', 'it': 'editorial_translation_draft',
                'de': 'machine_translated_unreviewed', 'es': 'machine_translated_unreviewed', 'fr': 'machine_translated_unreviewed',
            },
            'translations': translations,
        })
    atomic_json(ROOT / 'falsi_miti_baubook_multilingue.json',
                {'count': len(records), 'languages': list(LANGUAGES), 'translation_engine': 'Argos Translate / CTranslate2',
                 'model_versions': MODELS, 'myths': records})
    print(f'Completati {len(records)} falsi miti x {len(LANGUAGES)} lingue.', flush=True)


if __name__ == '__main__':
    main()
