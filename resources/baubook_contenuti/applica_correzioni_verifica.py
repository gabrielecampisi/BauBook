#!/usr/bin/env python3
"""Applica le correzioni dei testi risultati falsi durante la verifica.

Le schede corrette restano non verificate finché non arriva una variante
falsa per il quiz, ma il testo non sostiene più un fatto errato. Il testo
inglese originale resta in `original_fact`.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FOLDER = ROOT / 'verifica_fatti'
LANGS = ('it', 'de', 'es', 'fr')
COLUMNS = ('en',) + LANGS


def read_tsv(path, width):
    rows = []
    for number, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
        if not line.strip():
            continue
        cells = line.split('\t')
        if len(cells) != width:
            raise ValueError(f'{path.name}:{number}: attese {width} colonne, trovate {len(cells)}')
        if any(not cell.strip() for cell in cells):
            raise ValueError(f'{path.name}:{number}: cella vuota')
        rows.append(cells)
    return rows


def main():
    verdicts = {}
    for path in sorted(FOLDER.glob('verifica_lotto*.tsv')):
        for key, esito, nota, fonte in read_tsv(path, 4):
            verdicts[key] = (esito, nota, fonte)

    corrections = []
    for path in sorted(FOLDER.glob('correzioni_lotto*.tsv')):
        corrections.extend(read_tsv(path, 1 + len(COLUMNS)))

    archive_path = ROOT / 'curiosita_baubook_multilingue.json'
    archive = json.loads(archive_path.read_text(encoding='utf-8'))
    by_id = {f['id']: f for f in archive['facts']}

    for key, *texts in corrections:
        fact = by_id[key]
        esito, nota, fonte = verdicts[key]
        if esito != 'falso':
            raise ValueError(f'{key}: correzione su una scheda con esito {esito}')
        if 'original_fact' not in fact:
            fact['original_fact'] = fact['fact']
        fact['fact'] = texts[0].strip()
        fact['translations'] = dict((lang, text.strip())
                                    for lang, text in zip(COLUMNS, texts))
        fact['translation_status'] = 'revised_from_english'
        fact['correction_status'] = 'corrected_after_fact_check'
        fact['correction_note'] = nota
        fact['correction_source'] = fonte

    archive['corrections_count'] = len(corrections)
    archive_path.write_text(json.dumps(archive, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(corrections)} schede corrette nelle cinque lingue')


if __name__ == '__main__':
    main()
