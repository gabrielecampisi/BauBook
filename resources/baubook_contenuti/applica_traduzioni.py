#!/usr/bin/env python3
"""Sostituisce le traduzioni automatiche non verificate con versioni riviste.

Le traduzioni inglesi restano invariate; IT, DE, ES e FR vengono lette dai
file TSV in `traduzioni_revisione/` (uno per lotto, con colonne
`id | it | de | es | fr`) e scritte in `curiosita_baubook_multilingue.json`.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LANGS = ('it', 'de', 'es', 'fr')
BATCHES = sorted((ROOT / 'traduzioni_revisione').glob('*.tsv'))


def load_translations():
    result = {}
    for batch in BATCHES:
        for number, line in enumerate(batch.read_text(encoding='utf-8').splitlines(), 1):
            if not line.strip():
                continue
            cells = line.split('\t')
            if len(cells) != 5:
                raise ValueError(f'{batch.name}:{number}: attese 5 colonne, trovate {len(cells)}')
            key, *texts = cells
            if not key or any(not text.strip() for text in texts):
                raise ValueError(f'{batch.name}:{number}: riga incompleta')
            if key in result:
                raise ValueError(f'{batch.name}:{number}: ID duplicato {key}')
            result[key] = dict(zip(LANGS, texts))
    return result


def main():
    path = ROOT / 'curiosita_baubook_multilingue.json'
    archive = json.loads(path.read_text(encoding='utf-8'))
    facts = archive['facts']
    by_id = {f['id']: f for f in facts}
    translations = load_translations()
    missing = set(translations) - set(by_id)
    if missing:
        raise ValueError(f'ID sconosciuti: {sorted(missing)[:5]}')
    for key, texts in translations.items():
        fact = by_id[key]
        for lang in LANGS:
            if not texts[lang].strip():
                raise ValueError(f'{key}: traduzione {lang} vuota')
            fact['translations'][lang] = texts[lang].strip()
        fact['translation_status'] = 'revised_from_english'
    unreviewed = [f['id'] for f in facts if f.get('translation_status') == 'machine_translated_unreviewed']
    archive['translations_revised_count'] = len(translations)
    path.write_text(json.dumps(archive, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(translations)} curiosità riviste su {len(facts)}; {len(unreviewed)} ancora automatiche')


if __name__ == '__main__':
    main()
