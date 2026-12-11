#!/usr/bin/env python3
"""Translate the independently phrased, self-contained true myth statements."""
import argparse
import os
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from traduci_curiosita import LANGUAGES, MODELS, atomic_json, translate
from traduci_falsi_miti import read_tsv

ROOT = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, default=Path(tempfile.gettempdir()) / 'baubook-argos-models')
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    rows = read_tsv('quiz_miti_veri.tsv')
    texts = [{'id': row['id'], 'fact': row['en']} for row in rows]
    with ProcessPoolExecutor(max_workers=min(3, os.cpu_count() or 1)) as executor:
        futures = [executor.submit(translate, lang, texts, args.cache, 2) for lang in MODELS if lang != 'it']
        translated = dict(future.result() for future in futures)
    data = {row['id']: {lang: (row[lang] if lang in ('it', 'en') else translated[lang][row['id']])
                              .replace('▁', ' ').strip() for lang in LANGUAGES} for row in rows}
    assert all(all(v for v in row.values()) for row in data.values())
    atomic_json(ROOT / 'quiz_miti_veri_multilingue.json', data)
    print(f'Tradotte {len(data)} formulazioni vere autonome.')


if __name__ == '__main__':
    main()
