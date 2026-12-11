#!/usr/bin/env python3
"""Apply reviewed texts to the draft archives; preserve source files and gate publication."""
import json
from pathlib import Path
from prepara_contenuti_app import ROOT, LANGS, SAFE_MYTHS, load, rows


def save(name, data):
    p = ROOT / name
    tmp = p.with_suffix('.json.tmp')
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    tmp.replace(p)


def main():
    edits = rows('revisione_miti_de_es_fr.tsv')
    positives = rows('quiz_miti_veri.tsv')
    myths = load('falsi_miti_baubook_multilingue.json')
    positive = {}
    for m in myths['myths']:
        key = m['id'][5:]
        assert key in edits
        row = edits[key]
        positive[key] = {}
        for lang in LANGS:
            if lang in ('it', 'en'):
                positive[key][lang] = positives[key][lang]
            else:
                m['translations'][lang] = dict(myth=row[f'{lang}_myth'], fact=row[f'{lang}_fact'])
                positive[key][lang] = row[f'{lang}_true']
        m['review_status'] = 'source_checked_editorial_draft'
        m['translation_status'] = 'editorial_reviewed_all_languages'
        m['translation_status_by_language'] = dict.fromkeys(LANGS, 'editorial_reviewed')
        m['app_subset'] = key in SAFE_MYTHS
        m['publishable'] = False  # the complete archive is not a publication feed
    myths['translation_engine'] = 'editorial_review_of_all_five_languages'
    save('falsi_miti_baubook_multilingue.json', myths)
    save('quiz_miti_veri_multilingue.json', positive)
    facts = load('curiosita_baubook_multilingue.json')
    reviewed = rows('revisione_curiosita.tsv')
    for f in facts['facts']:
        r = reviewed.get(f['id'])
        f['publishable'] = False
        f['app_subset'] = r is not None
        if r is None:
            f['review_status'] = 'unverified_source_draft'
            continue
        f.setdefault('original_fact', f['fact'])
        f.setdefault('original_source', f['source'])
        f.setdefault('original_source_url', f['source_url'])
        f.setdefault('original_translations', f['translations'])
        f['source'] = r['source']
        f['source_url'] = r['url']
        f['fact'] = r['en']
        f['translations'] = {lang: r[lang] for lang in LANGS}
        f['false_statements'] = {lang: r[f'{lang}_false'] for lang in LANGS}
        f['review_status'] = 'source_checked_editorial_draft'
        f['translation_status'] = 'editorial_reviewed_all_languages'
    facts['editorial_review_count'] = len(reviewed)
    save('curiosita_baubook_multilingue.json', facts)
    print(f"{len(myths['myths'])} miti revisionati nelle cinque lingue; {len(reviewed)} curiosità revisionate; {len(facts['facts'])-len(reviewed)} non verificate")


if __name__ == '__main__':
    main()
