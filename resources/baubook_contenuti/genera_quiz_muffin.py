#!/usr/bin/env python3
"""Create paired true/false quiz drafts from the local editorial archives."""
import argparse
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LANGUAGES = ('it', 'en', 'de', 'es', 'fr')
NEGATED = {
    'it': 'La seguente affermazione è falsa: «{text}»',
    'en': 'The following statement is false: “{text}”',
    'de': 'Die folgende Aussage ist falsch: „{text}“',
    'es': 'La siguiente afirmación es falsa: «{text}»',
    'fr': 'L’affirmation suivante est fausse : « {text} »',
}
# A natural, explicit paired question for the example discussed with the user.
COLOR_TRUE = {
    'it': 'I cani non vedono soltanto in bianco e nero.',
    'en': 'Dogs do not see only in black and white.',
    'de': 'Hunde sehen nicht nur schwarz-weiß.',
    'es': 'Los perros no ven únicamente en blanco y negro.',
    'fr': 'Les chiens ne voient pas uniquement en noir et blanc.',
}
COLOR_FALSE = {
    'it': 'I cani vedono soltanto in bianco e nero.',
    'en': 'Dogs see only in black and white.',
    'de': 'Hunde sehen ausschließlich schwarz-weiß.',
    'es': 'Los perros ven únicamente en blanco y negro.',
    'fr': 'Les chiens voient uniquement en noir et blanc.',
}


def load(filename):
    return json.loads((ROOT / filename).read_text(encoding='utf-8'))


def save(filename, data):
    path = ROOT / filename
    tmp = path.with_suffix('.json.tmp')
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    tmp.replace(path)


def pair(record, kind, positive_myths):
    is_myth = kind == 'myth'
    status = record.get('review_status', 'unverified_source_draft')
    localized = {True: {}, False: {}}
    for lang in LANGUAGES:
        entry = record['translations'][lang]
        if is_myth:
            fact = entry['fact']
            statements = {True: positive_myths[record['id'].removeprefix('myth-')][lang], False: entry['myth']}
            if record['id'] == 'myth-dog-colors':
                statements = {True: COLOR_TRUE[lang], False: COLOR_FALSE[lang]}
        else:
            fact = entry.strip()
            statements = {True: fact, False: record.get('false_statements', {}).get(lang, NEGATED[lang].format(text=fact))}
        for expected, statement in statements.items():
            if not statement.strip() or not fact.strip():
                raise ValueError(f'Empty text in {record["id"]}, {lang}')
            localized[expected][lang] = {'statement': statement, 'explanation': fact}
    base = {
        'group_id': record['id'], 'category': record['category'],
        'topic': record.get('topic', 'curiosita'), 'source_type': kind,
        'source': record['source'], 'source_url': record['source_url'],
        'review_status': status, 'source_review_status': record['review_status'],
        'app_subset': record.get('app_subset', False),
        # Never expose unverified or machine-translated content as clinically validated.
        'publishable': False,
    }
    return [{**base, 'id': f'quiz-{record["id"]}-{"true" if expected else "false"}',
             'answer': expected, 'translations': localized[expected]}
            for expected in (True, False)]


def validate(questions):
    ids = {q['id'] for q in questions}
    assert len(ids) == len(questions)
    grouped = {}
    for q in questions:
        assert isinstance(q['answer'], bool)
        assert q['publishable'] is False
        assert set(q['translations']) == set(LANGUAGES)
        for content in q['translations'].values():
            assert content['statement'].strip() and content['explanation'].strip()
            assert '▁' not in content['statement'] + content['explanation']
        grouped.setdefault(q['group_id'], []).append(q)
    for group in grouped.values():
        assert len(group) == 2 and {q['answer'] for q in group} == {True, False}
        for lang in LANGUAGES:
            assert group[0]['translations'][lang]['statement'] != group[1]['translations'][lang]['statement']
            assert group[0]['translations'][lang]['explanation'] == group[1]['translations'][lang]['explanation']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    myths = load('falsi_miti_baubook_multilingue.json')['myths']
    facts = load('curiosita_baubook_multilingue.json')['facts']
    positive_myths = load('quiz_miti_veri_multilingue.json')
    assert set(positive_myths) == {r['id'].removeprefix('myth-') for r in myths}
    questions = [q for record in myths for q in pair(record, 'myth', positive_myths)]
    questions += [q for record in facts for q in pair(record, 'curiosity', positive_myths)]
    validate(questions)
    save('quiz_muffin_multilingue.json', {
        'schema_version': 1, 'count': len(questions), 'groups': len(myths) + len(facts),
        'languages': list(LANGUAGES),
        'by_source_type': dict(Counter(q['source_type'] for q in questions)),
        'editorial_note': 'Drafts require factual and linguistic review before publication. Do not display unreviewed statements as verified facts.',
        'questions': questions,
    })
    print(f'{len(questions)} domande, {len(myths)+len(facts)} coppie, {len(LANGUAGES)} lingue')


if __name__ == '__main__':
    main()
