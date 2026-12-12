# Archivio curiosità di BauBook

Archivio di preparazione editoriale e catalogo offline usato dalle curiosità e dai quiz di Muffin.

## Provenienza

- Cani: `seeds.txt`, archivio storico di DogAPI (`https://github.com/kinduff/dogapi.dog`). Il servizio attuale restituisce fino a cinque curiosità casuali e segnala `Cache-Control: no-store`: non viene interrogato in modo massivo. Il file storico non garantisce la presenza di tutti i 483 record dichiarati dal servizio attuale.
- Gatti: `https://catfact.ninja/facts`, estrazione paginata. L'estrattore verifica la completezza prima di salvare.
- Deduplicazione: testo Unicode normalizzato, spazi e maiuscole/minuscole; ID stabili basati su specie e SHA-256. L'originale inglese rimane intatto salvo spazi iniziali/finali.

## Rigenerazione

Dalla radice del progetto, con Python 3.11+ e `curl` disponibili:

```sh
python3 resources/baubook_contenuti/estrai_curiosita.py
python3 -m venv /tmp/baubook-facts-venv
/tmp/baubook-facts-venv/bin/pip install ctranslate2 sentencepiece
/tmp/baubook-facts-venv/bin/python resources/baubook_contenuti/traduci_curiosita.py --cache /tmp/baubook-argos-models
```

La traduzione scarica una volta i modelli Argos (EN→IT, ES, DE, FR); l'inferenza è locale e non invia i testi a servizi esterni. Le dipendenze Python e i modelli non entrano nell'app Flutter. Il file finale `curiosita_baubook_multilingue.json` contiene le cinque lingue (`it`, `en`, `de`, `es`, `fr`) per ogni ID e viene scritto soltanto al completamento. I checkpoint in cache consentono di riprendere un'esecuzione interrotta senza ritradurre i record già elaborati.

## Revisione prima della pubblicazione

I contenuti originali e le traduzioni automatiche non sono ancora revisionati. Non impiegare direttamente l'archivio come consulenza veterinaria o come raccolta di falsi miti verificati. Verificare diritti di ridistribuzione sui testi, attendibilità delle affermazioni (specialmente quelle sanitarie), attualità di dati storici/statistici, qualità delle traduzioni e idoneità editoriale. I campi `review_status` e `translation_status` rendono esplicito lo stato di revisione. I contenuti personali degli utenti non sono coinvolti in questa estrazione o traduzione.

## Falsi miti e Quiz di Muffin

- `falsi_miti.tsv`: 100 miti distinti con correzione in inglese, testi editoriali originali basati sulle fonti elencate in `fonti_falsi_miti.tsv`.
- `falsi_miti_it.tsv`: revisione redazionale italiana di tutti i miti e delle correzioni.
- `falsi_miti_baubook_multilingue.json`: archivio di 100 miti (31 cani, 42 gatti, 27 comuni) in cinque lingue.
- `quiz_miti_veri.tsv`: 100 formulazioni vere autonome, scritte in inglese e italiano.
- `quiz_miti_veri_multilingue.json`: formulazioni vere nelle cinque lingue.
- `quiz_muffin_multilingue.json`: due domande per ogni mito e curiosità; 1.716 domande, 858 vere e 858 false.

Rigenerazione dopo aver aggiornato gli archivi sorgente:

```sh
/tmp/baubook-facts-venv/bin/python resources/baubook_contenuti/traduci_falsi_miti.py --cache /tmp/baubook-argos-models
/tmp/baubook-facts-venv/bin/python resources/baubook_contenuti/traduci_quiz_miti.py --cache /tmp/baubook-argos-models
python3 resources/baubook_contenuti/genera_quiz_muffin.py
```

Ogni variante di una coppia condivide lo stesso `group_id`, categoria, fonte e spiegazione. `answer` è un booleano indipendente dalla lingua; il testo della domanda non contiene la parola «vero» o «falso» come risultato di valutazione, salvo la formulazione logica della variante negativa delle curiosità. L'app futura dovrà selezionare una sola variante per gruppo durante ciascuna sessione e mostrare spiegazione e fonte immediatamente dopo ogni risposta.

La negazione delle curiosità viene formulata senza inventare numeri o affermazioni alternative. La risposta attesa si basa sul testo originale e non costituisce una verifica scientifica. Tutte le domande sono marcate `publishable: false`: richiedono revisione fattuale e linguistica prima di essere rese disponibili all'utente. Per i falsi miti le fonti sono state consultate il 11 dicembre 2026; non è stata svolta una revisione da parte di un veterinario incaricato da BauBook. Le traduzioni DE/ES/FR sono automatiche e necessitano di verifica umana.

## Illustrazioni localizzate di Muffin

Le immagini originali sono in `visuals/muffin/`: `quiz_it.png`,
`quiz_en.png`, `curiosita_it.png`, `curiosita_en.png`. Le rispettive
versioni WebP ottimizzate (640 × 640, trasparenza preservata) sono in `assets/`
e incluse nella build tramite la directory asset dichiarata in `pubspec.yaml`.

Nelle future schermate usare `MuffinContentAssets.quiz` e
`MuffinContentAssets.curiosita` (da `lib/muffin_content_assets.dart`) come
parametro `asset` di `MuffinPerch` o percorso di `Image.asset`.
I getter seguono la lingua effettiva di BauBook: italiano → `_it`;
inglese, tedesco, spagnolo, francese e ogni altra lingua → `_en`.

## Primo sottoinsieme utilizzato dall'app

`prepara_contenuti_app.py` genera `assets/muffin_contenuti.json` dai TSV
redazionali. Contiene 752 curiosità (39 verificate e 713 non verificate) e tutti
i 100 falsi miti con una fonte tracciabile, per 852 schede in IT, EN, DE, ES e
FR. Il quiz usa i 139 concetti verificati (39 curiosità e 100 miti), con 278
varianti vero/falso. Le 713 curiosità non verificate compaiono solo nella Home e
non entrano nel quiz perché non hanno una variante falsa controllata: la fonte
nella scheda è sufficiente, senza un avviso aggiuntivo sul contenuto.
Le traduzioni IT, DE, ES e FR di queste 713 schede sono redazionali, ricavate
dall'originale inglese (non dalla traduzione automatica Argos).
I 67 miti e le 9 curiosità che toccano salute, alimentazione, prevenzione,
sicurezza o benessere restano visibili con il campo
`veterinary_review_required: true` e con l'avviso «Informazione da verificare
con il veterinario» nella Home e nel quiz.
Per aggiornare il catalogo eseguire:

    python3 resources/baubook_contenuti/prepara_contenuti_app.py

Il quiz usa al massimo una variante per concetto per partita; i contenuti
restanti dell'archivio originale sono conservati separatamente.

La revisione dei TSV manuali può essere applicata anche agli archivi di lavoro
(conservando gli originali e mantenendo la pubblicazione disattivata):

    python3 resources/baubook_contenuti/revisiona_archivi.py
    python3 resources/baubook_contenuti/genera_quiz_muffin.py
    python3 resources/baubook_contenuti/prepara_contenuti_app.py

Le 100 schede dei miti hanno una revisione redazionale nelle cinque lingue e
sono tutte incluse nell'app, perché hanno una fonte. Le 713 curiosità non ancora
revisionate entrano nella Home con lo stato `unverified_source_draft` e restano
fuori dal quiz.
Per riapplicare le traduzioni redazionali dai lotti TSV di
`traduzioni_revisione/` (colonne `id`, `it`, `de`, `es`, `fr`) e rigenerare il
catalogo:

    python3 resources/baubook_contenuti/applica_traduzioni.py
    python3 resources/baubook_contenuti/prepara_contenuti_app.py

## Verifica dei fatti

La cartella `verifica_fatti/` raccoglie la verifica delle curiosità non
revisionate, in nove lotti: due da 50 schede, sei da 100 e l'ultimo da 13, per
713 schede in tutto. Ogni lotto ha un file `verifica_lottoNN.tsv`
con le colonne `id`, `esito` (`corretto`, `impreciso`, `falso`,
`non_verificabile`), `nota` e `fonte`; i testi risultati falsi hanno una
versione corretta in `correzioni_lottoNN.tsv` (colonne `id`, `en`, `it`, `de`,
`es`, `fr`). Per applicare le correzioni all'archivio e rigenerare il catalogo:

    python3 resources/baubook_contenuti/applica_correzioni_verifica.py
    python3 resources/baubook_contenuti/prepara_contenuti_app.py

Esito della verifica completa delle 713 schede: 351 `corretto`, 264
`impreciso`, 54 `falso` (54 testi corretti nelle cinque lingue, con l'inglese
originale conservato in `original_fact`) e 44 `non_verificabile`, cioè senza
fonte attendibile trovata.

Le schede corrette restano non verificate: per passarle a `verified` serve anche
una variante falsa per il quiz in tutte e cinque le lingue.
I campi `verified`, `review_status`, `veterinary_review_required` e `reviewed_on`
rendono esplicito lo stato di ogni scheda. Gli avvisi non sostituiscono la
revisione specialistica: segnalano all'utente che l'informazione va confermata
con una fonte attendibile o con il proprio veterinario.
