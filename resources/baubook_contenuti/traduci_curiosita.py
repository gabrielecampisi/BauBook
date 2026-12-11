#!/usr/bin/env python3
"""Traduce offline con modelli Argos e CTranslate2 (pip: ctranslate2 sentencepiece)."""
import argparse
import hashlib
import json
import os
import tempfile
import subprocess
import zipfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LANGUAGES = ('it', 'en', 'de', 'es', 'fr')
MODELS = {'it': 'translate-en_it-1_0', 'de': 'translate-en_de-1_3',
          'es': 'translate-en_es-1_0', 'fr': 'translate-en_fr-1_9'}


def atomic_json(path, data):
    tmp = path.with_suffix('.json.tmp')
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    tmp.replace(path)


def model_path(cache, lang):
    archive = cache / f'{lang}.argosmodel'
    if not archive.exists():
        url = f'https://argos-net.com/v1/{MODELS[lang]}.argosmodel'
        print(f'Scarico modello {lang}: {url}', flush=True)
        tmp = archive.with_suffix('.part')
        subprocess.run(['curl', '--fail', '--location', '--silent', '--show-error', '--retry', '2', '--max-time', '600', url, '-o', str(tmp)], check=True)
        tmp.replace(archive)
    destination = cache / lang
    if not (destination / '.ready').exists():
        destination.mkdir(exist_ok=True)
        with zipfile.ZipFile(archive) as package:
            for member in package.infolist():
                if not (destination / member.filename).resolve().is_relative_to(destination.resolve()):
                    raise ValueError('Percorso non valido nel modello')
            package.extractall(destination)
        (destination / '.ready').touch()
    return next(destination.glob('*/sentencepiece.model')).parent


def translate(lang, records, cache, threads):
    import ctranslate2
    import sentencepiece
    signature = hashlib.sha256(json.dumps(records, ensure_ascii=False).encode()).hexdigest()[:16]
    checkpoint = cache / f'{lang}-{signature}.json'
    if checkpoint.exists():
        done = json.loads(checkpoint.read_text(encoding='utf-8'))
    else:
        done = {}
    model = model_path(cache, lang)
    sp = sentencepiece.SentencePieceProcessor(model_file=str(model / 'sentencepiece.model'))
    translator = ctranslate2.Translator(str(model / 'model'), device='cpu', compute_type='int8', intra_threads=threads)
    pending = [item for item in records if not done.get(item['id'])]
    for start in range(0, len(pending), 24):
        batch = pending[start:start+24]
        tokens = [sp.encode(item['fact'], out_type=str) for item in batch]
        if any(len(t) > 1024 for t in tokens):
            raise ValueError('Testo troppo lungo per il modello')
        results = translator.translate_batch(tokens, beam_size=3, max_input_length=1024, max_decoding_length=512,
                                             max_batch_size=24)
        for item, result in zip(batch, results, strict=True):
            value = sp.decode(result.hypotheses[0]).replace("▁", " ").strip()
            if not value:
                raise ValueError(f'Traduzione vuota: {lang} {item["id"]}')
            done[item['id']] = value
        atomic_json(checkpoint, done)
        if len(done) % 120 == 0 or len(done) == len(records):
            print(f'{lang}: {len(done)}/{len(records)}', flush=True)
    return lang, done


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, default=Path(tempfile.gettempdir()) / 'baubook-argos-models')
    parser.add_argument('--threads', type=int, default=2)
    args = parser.parse_args()
    args.cache.mkdir(exist_ok=True, parents=True)
    dataset = json.loads((ROOT / 'curiosita_baubook_originali.json').read_text(encoding='utf-8'))
    records = dataset['facts']
    if len(records) != dataset['count'] or not records or len({r['id'] for r in records}) != len(records):
        raise ValueError('Archivio originale non valido')
    with ProcessPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as executor:
        futures = [executor.submit(translate, lang, records, args.cache, args.threads) for lang in MODELS]
        translations = dict(future.result() for future in futures)
    for item in records:
        item['translations'] = {lang: item['fact'] if lang == 'en' else translations[lang][item['id']].replace('▁', ' ').strip() for lang in LANGUAGES}
        item['translation_status'] = 'machine_translated_unreviewed'
    data = {'count': len(records), 'languages': list(LANGUAGES), 'translation_engine': 'Argos Translate / CTranslate2',
            'model_versions': MODELS, 'facts': records}
    atomic_json(ROOT / 'curiosita_baubook_multilingue.json', data)
    print(f'Completate {len(records)} curiosità x {len(LANGUAGES)} lingue.', flush=True)


if __name__ == '__main__':
    main()
