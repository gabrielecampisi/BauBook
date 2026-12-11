#!/usr/bin/env python3
"""Build the offline educational subset from reviewed, multilingual editorial TSVs."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LANGS = ('it', 'en', 'de', 'es', 'fr')
# Low-risk educational myths only; medical, dietary and safety claims remain
# outside the app pending specialist review.
SAFE_MYTHS = frozenset('''
dog-colors dog-guilt dog-age dog-learning dog-tail dog-hug dog-yawning
dog-grass-rain cat-black cat-water cat-affection cat-darkness cat-nocturnal
cat-belly cat-tail cat-gender both-friends both-love-food cat-hunting
cat-alone cat-scratch dog-dominance dog-garden dog-exercise dog-socialization
cat-companion cat-butter cat-litter-sharing cat-litter-location cat-fleece
cat-elderly-play cat-play-hands cat-laser dog-small-walks
dog-rescue dog-growl dog-grass dog-water-throw dog-lip-lick cat-lives
cat-purr cat-spray cat-hiding cat-bath cat-claw cat-shed-claw cat-claw-caps
cat-whiskers both-water
'''.split())

# Schede la cui formulazione tocca salute, riproduzione, alimentazione o
# benessere: restano pubblicabili perché descrittive e con fonte, ma la firma
# di un veterinario è ancora necessaria prima di considerarle definitive.
VET_REVIEW_CURIOSITIES = frozenset('''
cani-4aa066e33ed004b438c4f87c
cani-18d2e9d1322e7378efa8ae90
gatti-42712dc8e322bbeb503040cc
gatti-5e8364abfdc25a35c0eb4d59
gatti-7cea7da4597e6f427d049571
gatti-519ac723239a5c1e66663f6b
gatti-df19f8fe8c236bb02dbcc1a4
gatti-0d10ca56f5ceb8bc85ef10b7
gatti-a4477f92749986b5f20e729f
'''.split())

VET_REVIEW_MYTHS = frozenset('''
dog-age dog-dominance dog-grass dog-exercise dog-socialization
dog-small-walks cat-lives cat-purr cat-hiding cat-bath cat-claw
cat-shed-claw cat-claw-caps cat-whiskers cat-elderly-play both-water
'''.split())

REVIEW_DATE = '2026-12-11'


def load(name):
    return json.loads((ROOT / name).read_text(encoding='utf-8'))


def table(name):
    with (ROOT / name).open(encoding='utf-8', newline='') as f:
        result = list(csv.DictReader(f, delimiter='|'))
    assert all(None not in r and all(v and v.strip() for v in r.values()) for r in result)
    return result


def rows(name):
    result = table(name)
    assert len({r['id'] for r in result}) == len(result)
    return {r['id']: r for r in result}


def main():
    facts = rows('revisione_curiosita.tsv')
    duplicates = {r['duplicate_id']: r for r in table('duplicati_semantici.tsv')}
    corrections = rows('revisione_miti_de_es_fr.tsv')
    original = {r['id']: r for r in load('curiosita_baubook_multilingue.json')['facts']}
    myths = load('falsi_miti_baubook_multilingue.json')['myths']
    positive = rows('quiz_miti_veri.tsv')
    assert set(corrections) == set(positive) == {r['id'][5:] for r in myths}
    assert set(facts) <= set(original)
    assert set(duplicates) <= set(facts)
    assert {r['canonical_id'] for r in duplicates.values()} <= set(facts)
    reviewed_facts = {key: r for key, r in facts.items() if key not in duplicates}
    entries = []
    for key, r in reviewed_facts.items():
        vet = key in VET_REVIEW_CURIOSITIES
        entries.append(dict(id=key, kind='curiosity', category=original[key]['category'],
                            source=r['source'], url=r['url'], verified=True,
                            review_status='verified_pending_veterinary_review' if vet else 'verified',
                            veterinary_review_required=vet,
                            reviewed_on=REVIEW_DATE,
                            translations={lang: dict(fact=r[lang], true=r[lang],
                                                     false=r[f'{lang}_false']) for lang in LANGS}))
    # Curiosità non ancora revisionate: entrano nella Home con un avviso e
    # restano fuori dal quiz, perché non hanno una variante falsa verificata.
    unreviewed = [f for f in original.values()
                  if f['id'] not in reviewed_facts and f['id'] not in duplicates]
    for f in unreviewed:
        entries.append(dict(id=f['id'], kind='curiosity', category=f['category'],
                            source=f['source'], url=f['source_url'], verified=False,
                            review_status='unverified_source_draft',
                            veterinary_review_required=True,
                            translations={lang: dict(fact=f['translations'][lang],
                                                     true=f['translations'][lang])
                                          for lang in LANGS}))
    published_myths = 0
    flagged_myths = 0
    for m in myths:
        key = m['id'][5:]
        # Ogni mito con una fonte tracciabile entra nell'app. Quelli fuori dal
        # set non clinico mostrano l'avviso di verifica veterinaria.
        if not m.get('source') or not str(m.get('source_url', '')).startswith('https://'):
            continue
        r = corrections[key]
        vet = key in VET_REVIEW_MYTHS or key not in SAFE_MYTHS
        published_myths += 1
        flagged_myths += vet
        t = {}
        for lang in LANGS:
            if lang in ('it', 'en'):
                t[lang] = dict(fact=m['translations'][lang]['fact'],
                               true=positive[key][lang], false=m['translations'][lang]['myth'])
            else:
                t[lang] = dict(fact=r[f'{lang}_fact'], true=r[f'{lang}_true'], false=r[f'{lang}_myth'])
        entries.append(dict(id=m['id'], kind='myth', category=m['category'],
                            source=m['source'], url=m['source_url'], verified=True,
                            review_status='verified_pending_veterinary_review' if vet else 'verified',
                            veterinary_review_required=vet,
                            reviewed_on=REVIEW_DATE, translations=t))
    assert len(entries) == len(reviewed_facts) + len(unreviewed) + published_myths
    assert len({e['id'] for e in entries}) == len(entries)
    for e in entries:
        assert e['url'].startswith('https://') and e['source']
        assert e['review_status'] in (
            'verified', 'verified_pending_veterinary_review', 'unverified_source_draft')
        assert set(e['translations']) == set(LANGS)
        for t in e['translations'].values():
            assert t['fact']
        if e['verified']:
            assert e['review_status'] != 'unverified_source_draft'
            assert all(t['true'] and t['false'] and t['true'] != t['false']
                       for t in e['translations'].values())
        else:
            assert e['review_status'] == 'unverified_source_draft'
            assert e['veterinary_review_required']
    dest = ROOT.parent.parent / 'assets' / 'muffin_contenuti.json'
    dest.write_text(json.dumps(entries, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    quiz_concepts = len(reviewed_facts) + published_myths
    print(f'{len(entries)} schede, {quiz_concepts} concetti da quiz '
          f'({quiz_concepts*2} varianti), {len(LANGS)} lingue; '
          f'{len(reviewed_facts)} curiosità verificate, {len(unreviewed)} non verificate, '
          f'{len(duplicates)} duplicati esclusi e {published_myths} falsi miti '
          f'({flagged_myths} con avviso veterinario)')


if __name__ == '__main__':
    main()
