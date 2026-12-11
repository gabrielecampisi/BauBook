// Stable legacy aliases. Never regenerate IDs when copy changes.
// Values entered by the user are not looked up unless explicitly allowed.
import 'app_localizations.dart';

String? lookupLegacyMessage(
  AppLocalizations l,
  String key,
  Map<String, String> args,
) => switch (key) {
  "\"{v}\" è già nell'elenco" => l.msgVEGiaNellElenco(args["v"] ?? "{v}"),
  "1 anno" => l.msg1Anno,
  "1 biscotto" => l.msg1Biscotto,
  "1. Cosa sono i provider AI?" => l.msg1CosaSonoIProviderAI,
  "2 biscotti" => l.msg2Biscotti,
  "2. Cos’è una chiave API?" => l.msg2CoseUnaChiaveAPI,
  "3. Come ottenerla e configurarla" => l.msg3ComeOttenerlaEConfigurarla,
  "4. Altro provider (compatibile OpenAI)" =>
    l.msg4AltroProviderCompatibileOpenAI,
  "5. Se non funziona" => l.msg5SeNonFunziona,
  "Aggiungi" => l.msgAggiungi,
  "Aggiungi a WhatsApp" => l.msgAggiungiAWhatsApp,
  "Aggiungi allegati" => l.msgAggiungiAllegati,
  "Aggiungi animale" => l.msgAggiungiAnimale,
  "Aggiungi foto" => l.msgAggiungiFoto,
  "Aggiungi i tuoi animali" => l.msgAggiungiITuoiAnimali,
  "Aggiungi il primo animale per iniziare" =>
    l.msgAggiungiIlPrimoAnimalePerIniziare,
  "Aggiungi il tuo primo animale per iniziare." =>
    l.msgAggiungiIlTuoPrimoAnimalePerIniziare,
  "Aggiungi la foto" => l.msgAggiungiLaFoto,
  "Aggiungi prima almeno un animale." => l.msgAggiungiPrimaAlmenoUnAnimale,
  "Aggiungi promemoria" => l.msgAggiungiPromemoria,
  "Aggiungi un altro animale" => l.msgAggiungiUnAltroAnimale,
  "Aggiungi un animale" => l.msgAggiungiUnAnimale,
  "Aggiungi {a}" => l.msgAggiungiA(args["a"] ?? "{a}"),
  "Aggiungiamo il tuo nuovo amico! Compila le informazioni che vuoi salvare nel suo libretto." =>
    l.msgAggiungiamoIlTuoNuovoAmicoCompilaLe,
  "Aggiunto al calendario" => l.msgAggiuntoAlCalendario,
  "Aggiunto il pacchetto di 30 sticker di Muffin per WhatsApp, con anteprima e download ZIP." =>
    l.msgAggiuntoIlPacchettoDi30StickerDi,
  "Aggiunto l’indirizzo del veterinario, anche nei backup e nel PDF." =>
    l.msgAggiuntoLindirizzoDelVeterinarioAncheNeiBackup,
  "Aiuto provider e chiavi API" => l.msgAiutoProviderEChiaviAPI,
  "Al" => l.msgAl,
  "Al (opzionale)" => l.msgAlOpzionale,
  "Alcune impostazioni non sono state ripristinate" =>
    l.msgAlcuneImpostazioniNonSonoStateRipristinate,
  "Alcuni promemoria sono oltre il limite del dispositivo. Riapri BauBook periodicamente per aggiornarli." =>
    l.msgAlcuniPromemoriaSonoOltreIlLimiteDel,
  "Allega PDF / file" => l.msgAllegaPDFFile,
  "Allegato" => l.msgAllegato,
  "Allegato {n} di {t}" => l.msgAllegatoNDiT(
    args["n"] ?? "{n}",
    args["t"] ?? "{t}",
  ),
  "Allegato, pagina dedicata" => l.msgAllegatoPaginaDedicata,
  "Allegato: {d}" => l.msgAllegatoD(args["d"] ?? "{d}"),
  "Allergie" => l.msgAllergie,
  "Allergie e malattie croniche" => l.msgAllergieEMalattieCroniche,
  "Allergie: alimenti, farmaci, altro" => l.msgAllergieAlimentiFarmaciAltro,
  "Altre azioni" => l.msgAltreAzioni,
  "Altro" => l.msgAltro,
  "Anagrafica" => l.msgAnagrafica,
  "Analisi" => l.msgAnalisi,
  "Andamento del peso (kg)" => l.msgAndamentoDelPesoKg,
  "Animale" => l.msgAnimale,
  "Animale e proprietario" => l.msgAnimaleEProprietario,
  "Annulla" => l.msgAnnulla,
  "Anteprima non disponibile" => l.msgAnteprimaNonDisponibile,
  "Antiparassitari" => l.msgAntiparassitari,
  "Antiparassitario" => l.msgAntiparassitario,
  "Antiparassitario a tutti" => l.msgAntiparassitarioATutti,
  "Applica a tutti" => l.msgApplicaATutti,
  "Applica a tutti gli animali" => l.msgApplicaATuttiGliAnimali,
  "Apri Impostazioni" => l.msgApriImpostazioni,
  "Apri WhatsApp e conferma l’aggiunta del pacchetto." =>
    l.msgApriWhatsAppEConfermaLaggiuntaDelPacchetto,
  "Apri pagina" => l.msgApriPagina,
  "Apri ricerca in Maps" => l.msgApriRicercaInMaps,
  "Assistente" => l.msgAssistente,
  "Assistente AI" => l.msgAssistenteAI,
  "Assistente AI (opzionale)" => l.msgAssistenteAIOpzionale,
  "Assistente AI con provider multipli e cambio automatico del modello." =>
    l.msgAssistenteAIConProviderMultipliECambio,
  "Attenzione: modificarli è un'operazione critica che potrebbe compromettere il funzionamento dell'agent. Cambiali solo se sai cosa stai facendo: i valori predefiniti sono i più sicuri." =>
    l.msgAttenzioneModificarliEUnOperazioneCriticaChe,
  "Attenzione: molti antiparassitari per cani contengono permetrina, tossica per i gatti. Usa solo prodotti specifici per gatti." =>
    l.msgAttenzioneMoltiAntiparassitariPerCaniContengonoPermetrina,
  "Attiva la copia automatica" => l.msgAttivaLaCopiaAutomatica,
  "Attiva l’Assistente AI" => l.msgAttivaLAssistenteAI,
  "Avanti" => l.msgAvanti,
  "Azioni rapide" => l.msgAzioniRapide,
  "Backup automatici e ripristino dei dati più sicuri." =>
    l.msgBackupAutomaticiERipristinoDeiDatiPiu,
  "Backup con password, copia automatica e chiavi API ripristinate." =>
    l.msgBackupConPasswordCopiaAutomaticaEChiavi,
  "Backup e ripristino" => l.msgBackupERipristino,
  "Backup locale" => l.msgBackupLocale,
  "Backup non riuscito: {e}" => l.msgBackupNonRiuscitoE(args["e"] ?? "{e}"),
  "Backup salvato sul dispositivo" => l.msgBackupSalvatoSulDispositivo,
  "Backup scaricato" => l.msgBackupScaricato,
  "Backup sul cloud" => l.msgBackupSulCloud,
  "Base del servizio o endpoint …/chat/completions" =>
    l.msgBaseDelServizioOEndpointChatCompletions,
  "BauBook non trasmette i dati personali anagrafici, i nomi e i recapiti di proprietari e veterinari, né foto o allegati. Le informazioni sanitarie necessarie vengono inviate con identificativi temporanei; il testo libero viene mascherato localmente. Evita comunque di scrivere dati personali, indirizzi, recapiti o informazioni riservate nei comandi." =>
    l.msgBauBookNonTrasmetteIDatiPersonaliAnagrafici,
  "BauBook utilizza servizi AI esterni, anche con piani gratuiti. Le richieste sono elaborate dal provider scelto: il trattamento, la conservazione dei dati e le eventuali modifiche alle condizioni del servizio sono al di fuori del controllo di BauBook." =>
    l.msgBauBookUtilizzaServiziAIEsterniAncheCon,
  "BauBook, il libretto sanitario per i tuoi animali" =>
    l.msgBauBookIlLibrettoSanitarioPerITuoi,
  "Benvenuto" => l.msgBenvenuto,
  "Benvenuto in BauBook" => l.msgBenvenutoInBauBook,
  "Calendario" => l.msgCalendario,
  "Cane" => l.msgCane,
  "Cartella dell'app" => l.msgCartellaDellApp,
  "Cartella privata dell'app" => l.msgCartellaPrivataDellApp,
  "Cartella scelta" => l.msgCartellaScelta,
  "Castrazione" => l.msgCastrazione,
  "Cellulare" => l.msgCellulare,
  "Cerca" => l.msgCerca,
  "Cerca Veterinari e Cliniche in zona" => l.msgCercaVeterinariEClinicheInZona,
  "Cerca anche su Google Maps" => l.msgCercaAncheSuGoogleMaps,
  "Cerca veterinari e cliniche su OpenStreetMap" =>
    l.msgCercaVeterinariEClinicheSuOpenStreetMap,
  "Cerca veterinari in Maps" => l.msgCercaVeterinariInMaps,
  "Chiama" => l.msgChiama,
  "Chiama cellulare" => l.msgChiamaCellulare,
  "Chiama fisso" => l.msgChiamaFisso,
  "Chiave API" => l.msgChiaveAPI,
  "Chiudi" => l.msgChiudi,
  "Ciao" => l.msgCiao,
  "Ciao!" => l.msgCiao_6119ce5b,
  "Ciao! Dimmi cosa registrare, ad esempio: \"Aggiungi una vaccinazione a Remì per oggi\" oppure \"Antiparassitario per tutti gli animali ieri\"." =>
    l.msgCiaoDimmiCosaRegistrareAdEsempioAggiungi,
  "Ciao! Sono Muffin! BauBook è nata dall'amore per gli animali e voglio che rimanga gratuita e senza pubblicità. Se ti va, puoi regalarmi un biscottino! Prometto di non mangiarli tutti insieme... forse!" =>
    l.msgCiaoSonoMuffinBauBookENataDall,
  "Ciao! 🐾" => l.msgCiao_9b78475a,
  "Ciao, sono Muffin! Ti do una zampa a iniziare?" =>
    l.msgCiaoSonoMuffinTiDoUnaZampa,
  "Codice QR" => l.msgCodiceQR,
  "Codice di emergenza e spese" => l.msgCodiceDiEmergenzaESpese,
  "Collare" => l.msgCollare,
  "Colore del mantello e segni particolari" =>
    l.msgColoreDelMantelloESegniParticolari,
  "Come ottenere una API key gratuita? Registrati su {u}" =>
    l.msgComeOttenereUnaAPIKeyGratuitaRegistrati(args["u"] ?? "{u}"),
  "Con più animali, il totale delle spese è raggruppato per tipologia." =>
    l.msgConPiuAnimaliIlTotaleDelleSpese,
  "Con una password il file viene cifrato (AES-GCM): senza di essa non si può ripristinare. Lascia vuoto per un backup normale." =>
    l.msgConUnaPasswordIlFileVieneCifrato,
  "Condividi" => l.msgCondividi,
  "Condividi ({n})" => l.msgCondividiN(args["n"] ?? "{n}"),
  "Condividi app" => l.msgCondividiApp,
  "Condividi il file su Drive, OneDrive, iCloud…" =>
    l.msgCondividiIlFileSuDriveOneDriveICloud,
  "Condividi l'app" => l.msgCondividiLApp,
  "Condividi link" => l.msgCondividiLink,
  "Condividi o salva il QR come PNG: puoi stamparlo o applicarlo al collare, così chi trova l'animale ha subito i contatti." =>
    l.msgCondividiOSalvaIlQRComePNG,
  "Condivisione dell'app: collegamento a Google Play e versione di test per iPhone." =>
    l.msgCondivisioneDellAppCollegamentoAGooglePlay,
  "Condivisione non disponibile: usa \"Salva\"" =>
    l.msgCondivisioneNonDisponibileUsaSalva,
  "Conferma" => l.msgConferma,
  "Conferma eliminazione" => l.msgConfermaEliminazione,
  "Configura assistente AI" => l.msgConfiguraAssistenteAI,
  "Configura i tuoi dati" => l.msgConfiguraITuoiDati,
  "Consiglia BauBook ai tuoi amici" => l.msgConsigliaBauBookAiTuoiAmici,
  "Consultare lo storico di ogni categoria: ultime registrazioni, date, scadenze, richiami, andamento dei pesi, terapie e relativi periodi, allergie e patologie registrate." =>
    l.msgConsultareLoStoricoDiOgniCategoriaUltime,
  "Contatti" => l.msgContatti,
  "Contatti Utili" => l.msgContattiUtili,
  "Continua" => l.msgContinua,
  "Controlla che la chiave sia completa e non revocata, che il modello esista e che il piano abbia richieste disponibili. Un errore 401 indica in genere un problema di autenticazione; 429 indica limiti o crediti esauriti. Non attivare pagamenti se desideri usare solo servizi gratuiti." =>
    l.msgControllaCheLaChiaveSiaCompletaE,
  "Controlla l'andamento del peso" => l.msgControllaLAndamentoDelPeso,
  "Copia automatica" => l.msgCopiaAutomatica,
  "Copia automatica configurabile: cartella, periodicità e numero di copie." =>
    l.msgCopiaAutomaticaConfigurabileCartellaPeriodicitaENumero,
  "Copia automatica creata" => l.msgCopiaAutomaticaCreata,
  "Corretta la consegna delle notifiche dei promemoria delle terapie." =>
    l.msgCorrettaLaConsegnaDelleNotificheDeiPromemoria,
  "Corretti il calcolo delle posologie e la gestione delle scadenze." =>
    l.msgCorrettiIlCalcoloDellePosologieELa,
  "Correzioni di errori e ottimizzazioni delle prestazioni." =>
    l.msgCorrezioniDiErroriEOttimizzazioniDellePrestazioni,
  "Cosa hai impostato:" => l.msgCosaHaiImpostato,
  "Cosa vede chi lo inquadra" => l.msgCosaVedeChiLoInquadra,
  "Cosa è stato prescritto o consigliato" =>
    l.msgCosaEStatoPrescrittoOConsigliato,
  "Costo in € (opzionale)" => l.msgCostoInOpzionale,
  "Costo: {v}" => l.msgCostoV(args["v"] ?? "{v}"),
  "Crea il libretto con anagrafica, vaccini, terapie e scadenze." =>
    l.msgCreaIlLibrettoConAnagraficaVacciniTerapie,
  "Crea la chiave gratis, resta salvata solo su questo dispositivo." =>
    l.msgCreaLaChiaveGratisRestaSalvataSolo,
  "DEA 1 negativo" => l.msgDEA1Negativo,
  "DEA 1 positivo" => l.msgDEA1Positivo,
  "Dal" => l.msgDal,
  "Data" => l.msgData,
  "Data applicazione microchip (opzionale)" =>
    l.msgDataApplicazioneMicrochipOpzionale,
  "Data di nascita" => l.msgDataDiNascita,
  "Date di vaccinazione e richiami" => l.msgDateDiVaccinazioneERichiami,
  "Dati aggiornati per tutti gli animali" =>
    l.msgDatiAggiornatiPerTuttiGliAnimali,
  "Dati essenziali dell'animale in un codice." =>
    l.msgDatiEssenzialiDellAnimaleInUnCodice,
  "Dati essenziali, leggibili senza app" =>
    l.msgDatiEssenzialiLeggibiliSenzaApp,
  "Dati proprietario" => l.msgDatiProprietario,
  "Dati proprietario e veterinario" => l.msgDatiProprietarioEVeterinario,
  "Dati sanitari" => l.msgDatiSanitari,
  "Dati veterinario" => l.msgDatiVeterinario,
  "Detta" => l.msgDetta,
  "Dettaglio" => l.msgDettaglio,
  "Dettatura non disponibile: controlla il permesso del microfono" =>
    l.msgDettaturaNonDisponibileControllaIlPermessoDel,
  "Disclaimer" => l.msgDisclaimer,
  "Disclaimer — Assistente AI" => l.msgDisclaimerAssistenteAI,
  "Disponibile quando la ricerca individua un'area." =>
    l.msgDisponibileQuandoLaRicercaIndividuaUnArea,
  "Documento condiviso" => l.msgDocumentoCondiviso,
  "Domani è previsto: {what} per {name}" => l.msgDomaniEPrevistoWhatPerName(
    args["what"] ?? "{what}",
    args["name"] ?? "{name}",
  ),
  "Dona" => l.msgDona,
  "Dopo il ripristino si torna subito alla Home e l'assistente propone le chiavi API se mancano." =>
    l.msgDopoIlRipristinoSiTornaSubitoAlla,
  "Dose dei farmaci calcolata dal peso." => l.msgDoseDeiFarmaciCalcolataDalPeso,
  "Dose: {d} · peso {w} kg" => l.msgDoseDPesoWKg(
    args["d"] ?? "{d}",
    args["w"] ?? "{w}",
  ),
  "Dove si trova" => l.msgDoveSiTrova,
  "Dove vengono salvate" => l.msgDoveVengonoSalvate,
  "Due biscottini" => l.msgDueBiscottini,
  "Ecco cosa posso fare con il libretto di BauBook:" =>
    l.msgEccoCosaPossoFareConIlLibretto,
  "Elenco personalizzato" => l.msgElencoPersonalizzato,
  "Elenco predefinito" => l.msgElencoPredefinito,
  "Elenco vuoto: torno ai modelli predefiniti" =>
    l.msgElencoVuotoTornoAiModelliPredefiniti,
  "Elimina" => l.msgElimina,
  "Elimina animale" => l.msgEliminaAnimale,
  "Elimina contatto" => l.msgEliminaContatto,
  "Elimina promemoria" => l.msgEliminaPromemoria,
  "Elimina {a}" => l.msgEliminaA(args["a"] ?? "{a}"),
  "Eliminare questo contatto?" => l.msgEliminareQuestoContatto,
  "Eliminare questo elemento?" => l.msgEliminareQuestoElemento,
  "Email" => l.msgEmail,
  "Errore {provider} — codice HTTP {code}" => l.msgErroreProviderCodiceHTTPCode(
    args["provider"] ?? "{provider}",
    args["code"] ?? "{code}",
  ),
  "Esame o documento" => l.msgEsameODocumento,
  "Esami e documenti" => l.msgEsamiEDocumenti,
  "Esami e referti" => l.msgEsamiEReferti,
  "Escludi questa analisi dal PDF" => l.msgEscludiQuestaAnalisiDalPDF,
  "Esclusa dal PDF" => l.msgEsclusaDalPDF,
  "Eseguito" => l.msgEseguito,
  "Esito" => l.msgEsito,
  "Esito (es. Positivo / Negativo)" => l.msgEsitoEsPositivoNegativo,
  "Esporta libretto PDF" => l.msgEsportaLibrettoPDF,
  "Esportazione non riuscita: {e}" => l.msgEsportazioneNonRiuscitaE(
    args["e"] ?? "{e}",
  ),
  "Evento non aggiunto al calendario" => l.msgEventoNonAggiuntoAlCalendario,
  "Fai felice Muffin" => l.msgFaiFeliceMuffin,
  "Fai un backup" => l.msgFaiUnBackup,
  "Fai una copia ora" => l.msgFaiUnaCopiaOra,
  "Fai una donazione" => l.msgFaiUnaDonazione,
  "Farmaci in corso" => l.msgFarmaciInCorso,
  "Farmaco" => l.msgFarmaco,
  "Fatto! Ho aggiornato il libretto ({n} {w}). ✅" =>
    l.msgFattoHoAggiornatoIlLibrettoNW(args["n"] ?? "{n}", args["w"] ?? "{w}"),
  "Fatto! Ho aggiunto {n} al libretto. ✅" => l.msgFattoHoAggiuntoNAlLibretto(
    args["n"] ?? "{n}",
  ),
  "Femmina" => l.msgFemmina,
  "Ferma dettatura" => l.msgFermaDettatura,
  "File › Sul mio iPhone › BauBook › baubook_auto" =>
    l.msgFileSulMioIPhoneBauBookBaubookAuto,
  "Fine" => l.msgFine,
  "Fine terapia" => l.msgFineTerapia,
  "Gatto" => l.msgGatto,
  "Gestisci i modelli…" => l.msgGestisciIModelli,
  "Gestisci il libretto sanitario dei tuoi animali: vaccini, terapie, scadenze e molto altro." =>
    l.msgGestisciIlLibrettoSanitarioDeiTuoiAnimali,
  "Gestisci le cure e i controlli del tuo animale" =>
    l.msgGestisciLeCureEIControlliDel,
  "Gruppo sanguigno" => l.msgGruppoSanguigno,
  "Guida ai provider AI e alle chiavi API" => l.msgGuidaAiProviderAIEAlleChiavi,
  "Hai completato la configurazione iniziale di BauBook!" =>
    l.msgHaiCompletatoLaConfigurazioneInizialeDiBauBook,
  "Hai completato la configurazione. Muffin ti aspetta nella home!" =>
    l.msgHaiCompletatoLaConfigurazioneMuffinTiAspetta,
  "Ho capito" => l.msgHoCapito,
  "I dati attuali dell'app saranno sostituiti con quelli del file." =>
    l.msgIDatiAttualiDellAppSarannoSostituiti,
  "I miei amici" => l.msgIMieiAmici,
  "I modelli sono i motori AI che l'assistente usa per capire ed eseguire i tuoi comandi. Per ogni provider puoi scegliere il modello preferito." =>
    l.msgIModelliSonoIMotoriAIChe,
  "I modelli vengono provati in quest'ordine: al primo che risponde ci si ferma. Se uno ha la quota esaurita (o non esiste più) si passa al successivo." =>
    l.msgIModelliVengonoProvatiInQuestOrdine,
  "I promemoria terminano automaticamente alla data di fine terapia." =>
    l.msgIPromemoriaTerminanoAutomaticamenteAllaDataDi,
  "I risultati dipendono dai dati OpenStreetMap; telefono e orari possono mancare o essere non aggiornati." =>
    l.msgIRisultatiDipendonoDaiDatiOpenStreetMapTelefono,
  "I risultati dipendono dai dati disponibili su OpenStreetMap." =>
    l.msgIRisultatiDipendonoDaiDatiDisponibiliSu,
  "I tuoi animali" => l.msgITuoiAnimali,
  "I tuoi dati" => l.msgITuoiDati,
  "I tuoi dati aiutano a personalizzare i libretti e a identificarti come proprietario." =>
    l.msgITuoiDatiAiutanoAPersonalizzareI,
  "ID modello" => l.msgIDModello,
  "ID modello da aggiungere" => l.msgIDModelloDaAggiungere,
  "Il QR di emergenza aiuta chi trova il tuo animale a contattarti!" =>
    l.msgIlQRDiEmergenzaAiutaChiTrova,
  "Il QR di emergenza mostra le etichette in italiano e inglese." =>
    l.msgIlQRDiEmergenzaMostraLeEtichette,
  "Il QR di emergenza non include i dati del veterinario." =>
    l.msgIlQRDiEmergenzaNonIncludeI,
  "Il backup include animali, vaccini, terapie, pesi, analisi, foto e allegati, più chiavi API (cifrate) e modelli AI. Dal foglio di condivisione scegli Google Drive, OneDrive, iCloud o un altro servizio cloud installato." =>
    l.msgIlBackupIncludeAnimaliVacciniTerapiePesi,
  "Il backup non contiene animali leggibili: file danneggiato o troppo vecchio." =>
    l.msgIlBackupNonContieneAnimaliLeggibiliFile,
  "Il backup non contiene nessun animale da ripristinare." =>
    l.msgIlBackupNonContieneNessunAnimaleDa,
  "Il backup è protetto da password." => l.msgIlBackupEProtettoDaPassword,
  "Il file non è leggibile: non sembra un backup di BauBook." =>
    l.msgIlFileNonELeggibileNonSembra,
  "Il file selezionato è vuoto." => l.msgIlFileSelezionatoEVuoto,
  "Il file è danneggiato o incompleto (JSON non valido). Se l'hai scaricato dal cloud, verifica che il download sia terminato." =>
    l.msgIlFileEDanneggiatoOIncompletoJSON,
  "Il file è vuoto." => l.msgIlFileEVuoto,
  "Il libretto digitale dei tuoi amici a 4 zampe" =>
    l.msgIlLibrettoDigitaleDeiTuoiAmiciA,
  "Il link per le donazioni punta al profilo PayPal corretto." =>
    l.msgIlLinkPerLeDonazioniPuntaAl,
  "Il numero mobile è quello usato per WhatsApp." =>
    l.msgIlNumeroMobileEQuelloUsatoPer,
  "Il primo della lista; altri da \"Gestisci i modelli\"" =>
    l.msgIlPrimoDellaListaAltriDaGestisci,
  "Il ripristino nel browser recupera i dati; foto e allegati vanno ripristinati dall'app installata. Il ripristino sostituisce i dati attuali." =>
    l.msgIlRipristinoNelBrowserRecuperaIDati,
  "Il ripristino sostituisce i dati attuali, incluse le chiavi API e i modelli AI. Le chiavi nel file sono cifrate: non si leggono aprendo il backup, ma chi ha l'app può decifrarle. Conserva il file in un posto sicuro." =>
    l.msgIlRipristinoSostituisceIDatiAttualiIncluse,
  "Il servizio di ricerca veterinari è temporaneamente indisponibile. La mappa resta consultabile." =>
    l.msgIlServizioDiRicercaVeterinariETemporaneamente,
  "Il telefono compare nel QR di emergenza e nel PDF solo se lo inserisci." =>
    l.msgIlTelefonoCompareNelQRDiEmergenza,
  "Il tuo primo amico a 4 zampe" => l.msgIlTuoPrimoAmicoA4Zampe,
  "Il tuo veterinario" => l.msgIlTuoVeterinario,
  "Immagine dalla galleria" => l.msgImmagineDallaGalleria,
  "Impossibile allegare il file" => l.msgImpossibileAllegareIlFile,
  "Impossibile aprire PayPal" => l.msgImpossibileAprirePayPal,
  "Impossibile aprire il contatto" => l.msgImpossibileAprireIlContatto,
  "Impossibile aprire il link" => l.msgImpossibileAprireIlLink,
  "Impossibile aprire la navigazione" => l.msgImpossibileAprireLaNavigazione,
  "Impossibile avviare la chiamata" => l.msgImpossibileAvviareLaChiamata,
  "Impossibile completare il salvataggio. Riprova." =>
    l.msgImpossibileCompletareIlSalvataggioRiprova,
  "Impossibile completare la richiesta. Riprova." =>
    l.msgImpossibileCompletareLaRichiestaRiprova,
  "Impossibile creare il QR di emergenza." =>
    l.msgImpossibileCreareIlQRDiEmergenza,
  "Impossibile leggere il file selezionato: {e}" =>
    l.msgImpossibileLeggereIlFileSelezionatoE(args["e"] ?? "{e}"),
  "Impossibile modificare questa immagine" =>
    l.msgImpossibileModificareQuestaImmagine,
  "Impossibile ottenere la posizione. Riprova o cerca per località o CAP." =>
    l.msgImpossibileOttenereLaPosizioneRiprovaOCerca,
  "Impossibile salvare l'immagine" => l.msgImpossibileSalvareLImmagine,
  "Imposta il veterinario" => l.msgImpostaIlVeterinario,
  "Imposta l'URL del provider OpenAI compatibile nel dialog del provider AI." =>
    l.msgImpostaLURLDelProviderOpenAICompatibile,
  "Imposta veterinario per tutti" => l.msgImpostaVeterinarioPerTutti,
  "Impostazioni" => l.msgImpostazioni,
  "Impostazioni e sottopagine adattive su smartphone, tablet e browser." =>
    l.msgImpostazioniESottopagineAdattiveSuSmartphoneTablet,
  "Indica almeno un modello da usare (es. gpt-4o-mini)." =>
    l.msgIndicaAlmenoUnModelloDaUsareEs,
  "Indietro" => l.msgIndietro,
  "Indirizzo non disponibile" => l.msgIndirizzoNonDisponibile,
  "Indirizzo veterinario" => l.msgIndirizzoVeterinario,
  "Informazioni sul backup" => l.msgInformazioniSulBackup,
  "Ingrandisci la mappa per cercare le strutture visibili." =>
    l.msgIngrandisciLaMappaPerCercareLeStrutture,
  "Iniezione" => l.msgIniezione,
  "Inizia" => l.msgInizia,
  "Inizia a usare BauBook" => l.msgIniziaAUsareBauBook,
  "Inizio terapia" => l.msgInizioTerapia,
  "Input vocale" => l.msgInputVocale,
  "Inquadra il codice con un altro telefono per scaricare BauBook." =>
    l.msgInquadraIlCodiceConUnAltroTelefono,
  "Inquadra il codice del microchip" => l.msgInquadraIlCodiceDelMicrochip,
  "Inserimento {a}" => l.msgInserimentoA(args["a"] ?? "{a}"),
  "Inserisci i dati del tuo amico a 4 zampe. Potrai modificarli in qualsiasi momento." =>
    l.msgInserisciIDatiDelTuoAmicoA,
  "Inserisci i dati del tuo animale. Potrai aggiungerne altri in qualsiasi momento!" =>
    l.msgInserisciIDatiDelTuoAnimalePotrai,
  "Inserisci i dati del tuo veterinario di fiducia. È facoltativo e potrai aggiungerli o modificarli in qualsiasi momento." =>
    l.msgInserisciIDatiDelTuoVeterinarioDi,
  "Inserisci i tuoi dati" => l.msgInserisciITuoiDati,
  "Inserisci il costo nelle voci di vaccini, visite, terapie e interventi." =>
    l.msgInserisciIlCostoNelleVociDiVaccini,
  "Inserisci il farmaco" => l.msgInserisciIlFarmaco,
  "Inserisci l'URL endpoint del provider." =>
    l.msgInserisciLURLEndpointDelProvider,
  "Inserisci la chiave API del provider." =>
    l.msgInserisciLaChiaveAPIDelProvider,
  "Inserisci la data di nascita" => l.msgInserisciLaDataDiNascita,
  "Inserisci un costo valido" => l.msgInserisciUnCostoValido,
  "Inserisci un peso valido" => l.msgInserisciUnPesoValido,
  "Interfaccia in italiano, inglese, francese, spagnolo e tedesco." =>
    l.msgInterfacciaInItalianoIngleseFranceseSpagnoloE,
  "Intervento" => l.msgIntervento,
  "Iscrizione anagrafe" => l.msgIscrizioneAnagrafe,
  "Iscrizione anagrafe canina (opzionale)" =>
    l.msgIscrizioneAnagrafeCaninaOpzionale,
  "Iscrizione anagrafe felina" => l.msgIscrizioneAnagrafeFelina,
  "Iscrizione anagrafe felina (opzionale)" =>
    l.msgIscrizioneAnagrafeFelinaOpzionale,
  "L'assistente legge lo storico, risponde alle domande e propone modifiche da confermare." =>
    l.msgLAssistenteLeggeLoStoricoRispondeAlle,
  "L'assistente non ha risposto in tempo. Riprova tra poco." =>
    l.msgLAssistenteNonHaRispostoInTempo,
  "L'assistente risponde a «Cosa posso fare?» con l'elenco completo delle richieste." =>
    l.msgLAssistenteRispondeACosaPossoFare,
  "La data di fine precede quella di inizio" =>
    l.msgLaDataDiFinePrecedeQuellaDi,
  "La localizzazione del dispositivo è disattivata. Attivala oppure cerca per località o CAP." =>
    l.msgLaLocalizzazioneDelDispositivoEDisattivataAttivala,
  "La ricerca supplementare si apre in Google Maps. I risultati non vengono importati automaticamente in BauBook." =>
    l.msgLaRicercaSupplementareSiApreInGoogle,
  "La salute di {name}: dati di base, cure in corso, vaccinazioni, visite, peso ed esami." =>
    l.msgLaSaluteDiNameDatiDiBase(args["name"] ?? "{name}"),
  "Le copie nella cartella privata non si vedono dal file manager e si cancellano disinstallando: scegli una cartella per tenerle fuori dall'app." =>
    l.msgLeCopieNellaCartellaPrivataNonSi,
  "Le mie spese" => l.msgLeMieSpese,
  "Le modifiche richiedono sempre la tua conferma. Non posso modificare i dati anagrafici, telefonare, gestire allegati o sostituire il veterinario." =>
    l.msgLeModificheRichiedonoSempreLaTuaConferma,
  "Le pagine degli allegati PDF entrano nel libretto." =>
    l.msgLePagineDegliAllegatiPDFEntranoNel,
  "Le risposte AI possono contenere errori e non sostituiscono il parere del veterinario. Controlla sempre le modifiche proposte prima di confermarle. Il fornitore può imporre limiti, modificare il piano gratuito o applicare costi se hai attivato servizi a pagamento." =>
    l.msgLeRisposteAIPossonoContenereErroriE,
  "Le sezioni modificate saranno aggiornate per tutti gli animali." =>
    l.msgLeSezioniModificateSarannoAggiornatePerTutti,
  "Libretto sanitario personale" => l.msgLibrettoSanitarioPersonale,
  "Lingua" => l.msgLingua,
  "Località non trovata. Controlla il nome o il CAP." =>
    l.msgLocalitaNonTrovataControllaIlNomeO,
  "Località o CAP" => l.msgLocalitaOCAP,
  "Malattie croniche ed esigenze particolari" =>
    l.msgMalattieCronicheEdEsigenzeParticolari,
  "Mantello" => l.msgMantello,
  "Mantello e segni particolari" => l.msgMantelloESegniParticolari,
  "Maschio" => l.msgMaschio,
  "Meticcio" => l.msgMeticcio,
  "Metti al sicuro i dati dei tuoi animali con un backup!" =>
    l.msgMettiAlSicuroIDatiDeiTuoi,
  "Microchip applicato il {d}" => l.msgMicrochipApplicatoIlD(
    args["d"] ?? "{d}",
  ),
  "Migliorata la gestione dei promemoria e delle notifiche." =>
    l.msgMigliorataLaGestioneDeiPromemoriaEDelle,
  "Migliorata la gestione di immagini, allegati e PDF." =>
    l.msgMigliorataLaGestioneDiImmaginiAllegatiE,
  "Migliorate la privacy e la precisione dell'Assistente AI." =>
    l.msgMigliorateLaPrivacyELaPrecisioneDell,
  "Modelli AI" => l.msgModelliAI,
  "Modelli AI modificabili per provider." =>
    l.msgModelliAIModificabiliPerProvider,
  "Modelli predefiniti ripristinati" => l.msgModelliPredefinitiRipristinati,
  "Modello *" => l.msgModello,
  "Modifica" => l.msgModifica,
  "Modifica (ruota / ritaglia)" => l.msgModificaRuotaRitaglia,
  "Modifica animale" => l.msgModificaAnimale,
  "Modifica contatto" => l.msgModificaContatto,
  "Modifica dati" => l.msgModificaDati,
  "Modifica immagine" => l.msgModificaImmagine,
  "Modifica immagine (ruota / ritaglia)" => l.msgModificaImmagineRuotaRitaglia,
  "Modifica modello" => l.msgModificaModello,
  "Modifica {a}" => l.msgModificaA(args["a"] ?? "{a}"),
  "Motivo / farmaco" => l.msgMotivoFarmaco,
  "Motivo della visita" => l.msgMotivoDellaVisita,
  "Muffin ti ricorda!" => l.msgMuffinTiRicorda,
  "Nata il" => l.msgNataIl,
  "Nato il" => l.msgNatoIl,
  "Nato il {d}" => l.msgNatoIlD(args["d"] ?? "{d}"),
  "Navigazione" => l.msgNavigazione,
  "Nel browser il backup scarica un file con animali, vaccini, terapie, pesi, analisi, chiavi API cifrate e modelli AI. Foto e allegati restano sul dispositivo dove sono stati aggiunti." =>
    l.msgNelBrowserIlBackupScaricaUnFile,
  "Nel browser la copia automatica non è disponibile" =>
    l.msgNelBrowserLaCopiaAutomaticaNonE,
  "Nel browser le copie non partono da sole e non si salvano in una cartella: scarica una copia quando vuoi e conservala sul computer o nel cloud." =>
    l.msgNelBrowserLeCopieNonPartonoDa,
  "Nel browser puoi scaricare una copia quando vuoi" =>
    l.msgNelBrowserPuoiScaricareUnaCopiaQuando,
  "Nel browser puoi simulare l’importazione o scaricare il file ZIP. Per installare gli sticker usa BauBook su Android o iOS." =>
    l.msgNelBrowserPuoiSimulareLimportazioneOScaricare,
  "Nella cartella scelta le copie restano anche se disinstalli l'app." =>
    l.msgNellaCartellaSceltaLeCopieRestanoAnche,
  "Nella scheda animale il mobile non viene duplicato quando coincide con il fisso." =>
    l.msgNellaSchedaAnimaleIlMobileNonViene,
  "Nessun animale ancora" => l.msgNessunAnimaleAncora,
  "Nessun contatto salvato." => l.msgNessunContattoSalvato,
  "Nessun dato obbligatorio." => l.msgNessunDatoObbligatorio,
  "Nessun dato obbligatorio. Il numero mobile è quello usato per WhatsApp." =>
    l.msgNessunDatoObbligatorioIlNumeroMobileE,
  "Nessun dato registrato" => l.msgNessunDatoRegistrato,
  "Nessun elemento" => l.msgNessunElemento,
  "Nessun modello configurato per {p}: aggiungilo da \"Modelli AI\"." =>
    l.msgNessunModelloConfiguratoPerPAggiungiloDa(args["p"] ?? "{p}"),
  "Nessun modello impostato per {provider}: aggiungilo da \"Modelli AI\" (icona memoria nella home)." =>
    l.msgNessunModelloImpostatoPerProviderAggiungiloDa(
      args["provider"] ?? "{provider}",
    ),
  "Nessun modello impostato per {p}: aggiungilo da \"Modelli AI\"." =>
    l.msgNessunModelloImpostatoPerPAggiungiloDa(args["p"] ?? "{p}"),
  "Nessun modello: aggiungine uno per usare questo provider." =>
    l.msgNessunModelloAggiungineUnoPerUsareQuesto,
  "Nessun veterinario trovato." => l.msgNessunVeterinarioTrovato,
  "Nessuna copia automatica finora" => l.msgNessunaCopiaAutomaticaFinora,
  "Nessuna scadenza in programma" => l.msgNessunaScadenzaInProgramma,
  "Nessuna spesa registrata" => l.msgNessunaSpesaRegistrata,
  "Nome" => l.msgNome,
  "Nome dell'animale" => l.msgNomeDellAnimale,
  "Non include la voce né i suoi allegati nel libretto PDF." =>
    l.msgNonIncludeLaVoceNeISuoi,
  "Non noto" => l.msgNonNoto,
  "Non perdere foto e dati: tocca per salvarli ora." =>
    l.msgNonPerdereFotoEDatiToccaPer,
  "Non riesco a scrivere nella cartella scelta." =>
    l.msgNonRiescoAScrivereNellaCartellaScelta,
  "Non trovi il tuo veterinario su OpenStreetMap?" =>
    l.msgNonTroviIlTuoVeterinarioSuOpenStreetMap,
  "Non è stato possibile aggiungere gli sticker." =>
    l.msgNonEStatoPossibileAggiungereGliSticker,
  "Non è stato possibile caricare gli sticker." =>
    l.msgNonEStatoPossibileCaricareGliSticker,
  "Non è stato possibile programmare tutti i promemoria. Riapri BauBook per riprovare." =>
    l.msgNonEStatoPossibileProgrammareTuttiI,
  "Non è stato possibile scaricare gli sticker." =>
    l.msgNonEStatoPossibileScaricareGliSticker,
  "Note" => l.msgNote,
  "Notifiche disattivate: abilita le notifiche di BauBook nelle impostazioni del dispositivo." =>
    l.msgNotificheDisattivateAbilitaLeNotificheDiBauBook,
  "Novità" => l.msgNovita,
  "Numero di microchip" => l.msgNumeroDiMicrochip,
  "Numero di versione in home con changelog." =>
    l.msgNumeroDiVersioneInHomeConChangelog,
  "Numero microchip" => l.msgNumeroMicrochip,
  "Numero non valido per WhatsApp" => l.msgNumeroNonValidoPerWhatsApp,
  "Nuovo" => l.msgNuovo,
  "Nuovo contatto" => l.msgNuovoContatto,
  "Nuovo stile grafico della Home esteso a tutte le pagine e ai popup." =>
    l.msgNuovoStileGraficoDellaHomeEstesoA,
  "Nuovo {a}" => l.msgNuovoA(args["a"] ?? "{a}"),
  "Obbligatorio" => l.msgObbligatorio,
  "Oggi" => l.msgOggi,
  "Oggi è previsto: {what} per {name}" => l.msgOggiEPrevistoWhatPerName(
    args["what"] ?? "{what}",
    args["name"] ?? "{name}",
  ),
  "Ogni 2 settimane" => l.msgOgni2Settimane,
  "Ogni giorno" => l.msgOgniGiorno,
  "Ogni mese" => l.msgOgniMese,
  "Ogni quanto" => l.msgOgniQuanto,
  "Ogni settimana" => l.msgOgniSettimana,
  "Ogni {n} giorni" => l.msgOgniNGiorni(args["n"] ?? "{n}"),
  "Ora puoi iniziare a gestire la salute, le scadenze e tutto ciò che riguarda i tuoi amici a 4 zampe." =>
    l.msgOraPuoiIniziareAGestireLaSalute,
  "Orari" => l.msgOrari,
  "Orario" => l.msgOrario,
  "Pacchetto sticker salvato." => l.msgPacchettoStickerSalvato,
  "Pagina {n} di {t}" => l.msgPaginaNDiT(
    args["n"] ?? "{n}",
    args["t"] ?? "{t}",
  ),
  "Passaggio {n} / {t}" => l.msgPassaggioNT(
    args["n"] ?? "{n}",
    args["t"] ?? "{t}",
  ),
  "Password" => l.msgPassword,
  "Password (opzionale)" => l.msgPasswordOpzionale,
  "Password del backup" => l.msgPasswordDelBackup,
  "Password errata o file danneggiato." => l.msgPasswordErrataOFileDanneggiato,
  "Pasticca" => l.msgPasticca,
  "Patologie" => l.msgPatologie,
  "Patologie croniche" => l.msgPatologieCroniche,
  "Per ricevere le terapie all'ora esatta consenti \"Sveglie e promemoria\" a BauBook nelle impostazioni del dispositivo." =>
    l.msgPerRicevereLeTerapieAllOraEsatta,
  "Per usare l’assistente AI serve una chiave API: puoi configurarla ora oppure più tardi dalle impostazioni." =>
    l.msgPerUsareLassistenteAIServeUnaChiave,
  "Permesso di posizione negato. Consentilo nelle impostazioni del dispositivo oppure cerca per località o CAP." =>
    l.msgPermessoDiPosizioneNegatoConsentiloNelleImpostazioni,
  "Peso" => l.msgPeso,
  "Peso (kg)" => l.msgPesoKg,
  "Peso {w} kg: inserisci mg/kg." => l.msgPesoWKgInserisciMgKg(
    args["w"] ?? "{w}",
  ),
  "Porta Muffin nelle tue conversazioni!" =>
    l.msgPortaMuffinNelleTueConversazioni,
  "Posizione non ottenuta in tempo. Riprova o cerca per località o CAP." =>
    l.msgPosizioneNonOttenutaInTempoRiprovaO,
  "Posologia" => l.msgPosologia,
  "Posologia (es. 1 compressa ogni 12 ore)" =>
    l.msgPosologiaEs1CompressaOgni12Ore,
  "Posologia: {v}" => l.msgPosologiaV(args["v"] ?? "{v}"),
  "Posso registrare vaccinazioni, antiparassitari, sverminazioni, pesi, analisi, terapie, visite e interventi; consultare storico e scadenze; correggere o eliminare voci. Scrivi «Cosa posso fare?» per l'elenco completo." =>
    l.msgPossoRegistrareVaccinazioniAntiparassitariSverminazioniPesiAnalisi,
  "Primo animale" => l.msgPrimoAnimale,
  "Prodotto" => l.msgProdotto,
  "Prodotto antiparassitario" => l.msgProdottoAntiparassitario,
  "Promemoria" => l.msgPromemoria,
  "Promemoria ricorrenti: il richiamo successivo si programma da solo." =>
    l.msgPromemoriaRicorrentiIlRichiamoSuccessivoSiProgramma,
  "Promemoria terapia" => l.msgPromemoriaTerapia,
  "Proporre la modifica o l'eliminazione di una voce esistente (data, titolo, peso, scadenza, fine, posologia, note)." =>
    l.msgProporreLaModificaOLEliminazioneDi,
  "Proprietario" => l.msgProprietario,
  "Proprietario (opzionale)" => l.msgProprietarioOpzionale,
  "Proprietario e veterinario" => l.msgProprietarioEVeterinario,
  "Proprietario e veterinario di fiducia" =>
    l.msgProprietarioEVeterinarioDiFiducia,
  "Prossima dose: {d}" => l.msgProssimaDoseD(args["d"] ?? "{d}"),
  "Prossima scadenza" => l.msgProssimaScadenza,
  "Prossima scadenza (opzionale)" => l.msgProssimaScadenzaOpzionale,
  "Prossima vaccinazione" => l.msgProssimaVaccinazione,
  "Prossima: {d}" => l.msgProssimaD(args["d"] ?? "{d}"),
  "Prossime attività" => l.msgProssimeAttivita,
  "Prossimo richiamo" => l.msgProssimoRichiamo,
  "Proteggi il backup" => l.msgProteggiIlBackup,
  "Provider" => l.msgProvider,
  "Provider AI" => l.msgProviderAI,
  "Provider AI personalizzato mantenuto: verifica URL e chiave nelle impostazioni" =>
    l.msgProviderAIPersonalizzatoMantenutoVerificaURLE,
  "Pulsante Agent e barra inferiore più compatti, anche nella scheda animale." =>
    l.msgPulsanteAgentEBarraInferiorePiuCompatti,
  "Pulsante di esportazione PDF più visibile nella scheda dell’animale." =>
    l.msgPulsanteDiEsportazionePDFPiuVisibileNella,
  "Pulsante per sostenere l'app con una donazione." =>
    l.msgPulsantePerSostenereLAppConUna,
  "Puoi scrivere «Cosa posso fare?» in qualsiasi momento per rivedere questo elenco." =>
    l.msgPuoiScrivereCosaPossoFareInQualsiasi,
  "QR di emergenza" => l.msgQRDiEmergenza,
  "QR di emergenza di {name}" => l.msgQRDiEmergenzaDiName(
    args["name"] ?? "{name}",
  ),
  "QR di riconoscimento" => l.msgQRDiRiconoscimento,
  "QR salvato" => l.msgQRSalvato,
  "QR scaricato" => l.msgQRScaricato,
  "Quale IA vuoi usare?" => l.msgQualeIAVuoiUsare,
  "Qualsiasi servizio compatibile con l'API OpenAI: URL e chiave restano solo su questo dispositivo." =>
    l.msgQualsiasiServizioCompatibileConLAPIOpenAI,
  "Quante copie conservare" => l.msgQuanteCopieConservare,
  "Questo backup è cifrato: inserisci la password scelta al momento del salvataggio." =>
    l.msgQuestoBackupECifratoInserisciLaPassword,
  "Questo file non è un backup di BauBook." => l.msgQuestoFileNonEUnBackupDi,
  "Questo mese" => l.msgQuestoMese,
  "Qui puoi inserire i tuoi dati. È facoltativo, ma può essere utile, ad esempio nel QR code!" =>
    l.msgQuiPuoiInserireITuoiDatiE,
  "Qui puoi personalizzare BauBook come preferisci!" =>
    l.msgQuiPuoiPersonalizzareBauBookComePreferisci,
  "Qui puoi registrare e consultare le analisi del tuo animale!" =>
    l.msgQuiPuoiRegistrareEConsultareLeAnalisi,
  "Qui puoi tenere traccia dei progressi del tuo animale!" =>
    l.msgQuiPuoiTenereTracciaDeiProgressiDel,
  "Qui trovi altre funzionalità e le impostazioni per sfruttare al meglio BauBook" =>
    l.msgQuiTroviAltreFunzionalitaELeImpostazioni,
  "Qui trovi i contatti utili per il tuo animale!" =>
    l.msgQuiTroviIContattiUtiliPerIl,
  "Qui trovi tutto ciò che riguarda la salute del tuo animale!" =>
    l.msgQuiTroviTuttoCioCheRiguardaLa,
  "Raggio di ricerca" => l.msgRaggioDiRicerca,
  "Razza" => l.msgRazza,
  "Razza non indicata" => l.msgRazzaNonIndicata,
  "Regala un biscotto a Muffin" => l.msgRegalaUnBiscottoAMuffin,
  "Registra qualcosa per tutti gli animali" =>
    l.msgRegistraQualcosaPerTuttiGliAnimali,
  "Registrare antiparassitari (tipo, data e scadenza) e sverminazioni con richiamo." =>
    l.msgRegistrareAntiparassitariTipoDataEScadenzaE,
  "Registrare per un solo animale, per più animali o per tutti, usando anche date relative come oggi, ieri e domani." =>
    l.msgRegistrarePerUnSoloAnimalePerPiu,
  "Registrare pesi, analisi, terapie (farmaco, posologia, inizio e fine), visite, farmaci, appuntamenti, sterilizzazioni, interventi chirurgici e test FIV/FeLV." =>
    l.msgRegistrarePesiAnalisiTerapieFarmacoPosologiaInizio,
  "Registrare vaccinazioni, richiami e date di scadenza." =>
    l.msgRegistrareVaccinazioniRichiamiEDateDiScadenza,
  "Registrati su {u}" => l.msgRegistratiSuU(args["u"] ?? "{u}"),
  "Restano riservati, salvati sul dispositivo e non vengono inviati ai servizi AI." =>
    l.msgRestanoRiservatiSalvatiSulDispositivoENon,
  "Riapri BauBook per aggiornare i promemoria: così non ti perdi nessuna scadenza." =>
    l.msgRiapriBauBookPerAggiornareIPromemoriaCosi,
  "Ricerca Veterinari" => l.msgRicercaVeterinari,
  "Ricerca Veterinari e Cliniche in zona" =>
    l.msgRicercaVeterinariEClinicheInZona,
  "Ricerca di veterinari e cliniche su OpenStreetMap, con chiamata rapida, navigazione e assegnazione a tutti gli animali." =>
    l.msgRicercaDiVeterinariEClinicheSuOpenStreetMap,
  "Ricerca non disponibile. Verifica la connessione e riprova." =>
    l.msgRicercaNonDisponibileVerificaLaConnessioneE,
  "Ricerca non disponibile. Verifica la località e la connessione, poi riprova." =>
    l.msgRicercaNonDisponibileVerificaLaLocalitaE,
  "Ricerca veterinari in corso…" => l.msgRicercaVeterinariInCorso,
  "Richiamo (opzionale)" => l.msgRichiamoOpzionale,
  "Riconoscimento vocale non disponibile o permesso negato" =>
    l.msgRiconoscimentoVocaleNonDisponibileOPermessoNegato,
  "Riepilogo" => l.msgRiepilogo,
  "Rimuovi allegato" => l.msgRimuoviAllegato,
  "Ripeti ogni quanti giorni" => l.msgRipetiOgniQuantiGiorni,
  "Ripeti tra" => l.msgRipetiTra,
  "Ripristina" => l.msgRipristina,
  "Ripristina backup" => l.msgRipristinaBackup,
  "Ripristina predefiniti" => l.msgRipristinaPredefiniti,
  "Ripristina un backup esistente" => l.msgRipristinaUnBackupEsistente,
  "Ripristinare il backup?" => l.msgRipristinareIlBackup,
  "Ripristino completato" => l.msgRipristinoCompletato,
  "Ripristino non riuscito: {e}" => l.msgRipristinoNonRiuscitoE(
    args["e"] ?? "{e}",
  ),
  "Rispondere a domande come «Quando scade l'ultima vaccinazione?» o «Mostrami le terapie in corso»." =>
    l.msgRispondereADomandeComeQuandoScadeL,
  "Ruolo (es. Toelettatore)" => l.msgRuoloEsToelettatore,
  "Ruota a destra" => l.msgRuotaADestra,
  "Ruota a sinistra" => l.msgRuotaASinistra,
  "Salta" => l.msgSalta,
  "Salta wizard" => l.msgSaltaWizard,
  "Salute" => l.msgSalute,
  "Salva" => l.msgSalva,
  "Salva PNG" => l.msgSalvaPNG,
  "Salva backup" => l.msgSalvaBackup,
  "Salva i dati sul tuo cloud" => l.msgSalvaIDatiSulTuoCloud,
  "Salva il QR" => l.msgSalvaIlQR,
  "Salva il file .json sul computer" => l.msgSalvaIlFileJsonSulComputer,
  "Salva il file in una cartella del dispositivo" =>
    l.msgSalvaIlFileInUnaCartellaDel,
  "Salva modifiche" => l.msgSalvaModifiche,
  "Salva o ripristina dati e foto." => l.msgSalvaORipristinaDatiEFoto,
  "Salva una copia dei tuoi dati e ripristinala quando vuoi." =>
    l.msgSalvaUnaCopiaDeiTuoiDatiE,
  "Salva veterinari, toelettatori, pensioni e altri numeri importanti: li avrai sempre a portata di mano." =>
    l.msgSalvaVeterinariToelettatoriPensioniEAltriNumeri,
  "Salvataggi più rapidi con indicatore di attesa e protezione dai duplicati." =>
    l.msgSalvataggiPiuRapidiConIndicatoreDiAttesa,
  "Salvataggi più rapidi e affidabili, con protezione dai duplicati." =>
    l.msgSalvataggiPiuRapidiEAffidabiliConProtezione,
  "Salvataggio in corso…" => l.msgSalvataggioInCorso,
  "Salvataggio non riuscito" => l.msgSalvataggioNonRiuscito,
  "Salvataggio non riuscito: {e}" => l.msgSalvataggioNonRiuscitoE(
    args["e"] ?? "{e}",
  ),
  "Sblocca" => l.msgSblocca,
  "Scadenza" => l.msgScadenza,
  "Scadenze di vaccini e antiparassitari" =>
    l.msgScadenzeDiVacciniEAntiparassitari,
  "Scaduto da {n} giorni: {what} per {name}" =>
    l.msgScadutoDaNGiorniWhatPerName(
      args["n"] ?? "{n}",
      args["what"] ?? "{what}",
      args["name"] ?? "{name}",
    ),
  "Scaduto ieri: {what} per {name}" => l.msgScadutoIeriWhatPerName(
    args["what"] ?? "{what}",
    args["name"] ?? "{name}",
  ),
  "Scansiona QR code" => l.msgScansionaQRCode,
  "Scansiona barcode" => l.msgScansionaBarcode,
  "Scansiona con fotocamera" => l.msgScansionaConFotocamera,
  "Scansiona microchip" => l.msgScansionaMicrochip,
  "Scarica PNG" => l.msgScaricaPNG,
  "Scarica gli sticker" => l.msgScaricaGliSticker,
  "Scarica il backup" => l.msgScaricaIlBackup,
  "Scarica il file e caricalo su Drive, OneDrive o iCloud." =>
    l.msgScaricaIlFileECaricaloSuDrive,
  "Scarica una copia ora" => l.msgScaricaUnaCopiaOra,
  "Scegli cartella" => l.msgScegliCartella,
  "Scegli come iniziare:" => l.msgScegliComeIniziare,
  "Scegli i modelli AI che preferisci" => l.msgScegliIModelliAIChePreferisci,
  "Scegli i modelli AI che preferisci!" =>
    l.msgScegliIModelliAIChePreferisci_6df431f2,
  "Scegli il file dal cloud o dalla memoria del dispositivo" =>
    l.msgScegliIlFileDalCloudODalla,
  "Scegli il tuo biscotto per Muffin" => l.msgScegliIlTuoBiscottoPerMuffin,
  "Scegli il tuo regalo:" => l.msgScegliIlTuoRegalo,
  "Scegli l'animale di cui vuoi consultare il libretto." =>
    l.msgScegliLAnimaleDiCuiVuoiConsultare,
  "Scegli un provider qui sotto, accedi o registrati sul suo sito, apri la sezione API Keys e crea una nuova chiave (Create API Key o Generate Key). Copiala subito: alcuni servizi la mostrano una sola volta. Torna in BauBook, seleziona lo stesso provider, incolla la chiave e salva. Se richiesto, seleziona un modello gratuito compatibile con le chiamate funzione." =>
    l.msgScegliUnProviderQuiSottoAccediO,
  "Scelta della lingua anche nella prima pagina della configurazione." =>
    l.msgSceltaDellaLinguaAncheNellaPrimaPagina,
  "Scelta della lingua nelle Impostazioni, con «Sistema» predefinito." =>
    l.msgSceltaDellaLinguaNelleImpostazioniConSistema,
  "Scheda animale: Chiama e WhatsApp come icone accanto al numero, PDF sotto la foto." =>
    l.msgSchedaAnimaleChiamaEWhatsAppComeIcone,
  "Scheda sanitaria" => l.msgSchedaSanitaria,
  "Scrivi un comando…" => l.msgScriviUnComando,
  "Se il tuo servizio non è in elenco, scegli Altro provider OpenAI. Inserisci l’URL HTTPS dell’API, il nome esatto del modello e la chiave del tuo account. Verifica che il modello supporti le chiamate funzione (tool calling). Non usare URL o chiavi di servizi sconosciuti." =>
    l.msgSeIlTuoServizioNonEIn,
  "Se vi piace l'app, considerate una piccola donazione per supportare gli sviluppi." =>
    l.msgSeViPiaceLAppConsiderateUna,
  "Seleziona" => l.msgSeleziona,
  "Senza nome" => l.msgSenzaNome,
  "Serve un peso dell'animale per calcolare la dose." =>
    l.msgServeUnPesoDellAnimalePerCalcolare,
  "Sesso" => l.msgSesso,
  "Sesso, mantello, allergie e patologie" =>
    l.msgSessoMantelloAllergieEPatologie,
  "Sesso, sterilizzato sì/no" => l.msgSessoSterilizzatoSiNo,
  "Shampoo" => l.msgShampoo,
  "Simulazione WhatsApp" => l.msgSimulazioneWhatsApp,
  "Simulazione completata. Nessuno sticker è stato installato." =>
    l.msgSimulazioneCompletataNessunoStickerEStatoInstallato,
  "Sistema" => l.msgSistema,
  "Solo note" => l.msgSoloNote,
  "Somministrata oggi" => l.msgSomministrataOggi,
  "Somministrato" => l.msgSomministrato,
  "Sono Muffin!" => l.msgSonoMuffin,
  "Sono facoltativi e modificabili in qualsiasi momento." =>
    l.msgSonoFacoltativiEModificabiliInQualsiasiMomento,
  "Sono servizi esterni che elaborano i comandi e restituiscono una risposta. BauBook non gestisce i loro server. Alcuni offrono modelli con un piano gratuito o crediti limitati: controlla disponibilità, limiti, privacy e condizioni nel tuo account. “Gratuito” non significa illimitato." =>
    l.msgSonoServiziEsterniCheElaboranoIComandi,
  "Sostieni BauBook" => l.msgSostieniBauBook,
  "Sostieni lo sviluppo di BauBook" => l.msgSostieniLoSviluppoDiBauBook,
  "Sostituire i dati veterinari di tutti gli animali?" =>
    l.msgSostituireIDatiVeterinariDiTuttiGli,
  "Specie" => l.msgSpecie,
  "Specie e razza" => l.msgSpecieERazza,
  "Spese" => l.msgSpese,
  "Spese per tipologia" => l.msgSpesePerTipologia,
  "Spese recenti" => l.msgSpeseRecenti,
  "Sposta e ingrandisci" => l.msgSpostaEIngrandisci,
  "Sposta o ingrandisci la mappa: i risultati si aggiornano automaticamente." =>
    l.msgSpostaOIngrandisciLaMappaIRisultati,
  "Spot-On" => l.msgSpotOn,
  "Spray" => l.msgSpray,
  "Sterilizzazione" => l.msgSterilizzazione,
  "Sterilizzazione e interstiti" => l.msgSterilizzazioneEInterstiti,
  "Sterilizzazione e interventi" => l.msgSterilizzazioneEInterventi,
  "Sterilizzazione e interventi chirurgici" =>
    l.msgSterilizzazioneEInterventiChirurgici,
  "Sticker aggiunti a WhatsApp!" => l.msgStickerAggiuntiAWhatsApp,
  "Sticker di Muffin" => l.msgStickerDiMuffin,
  "Su iPhone le copie finiscono nella cartella dell'app, che trovi in File > Sul mio iPhone > BauBook > baubook_auto. Restano finché non disinstalli l'app." =>
    l.msgSuIPhoneLeCopieFinisconoNellaCartella,
  "Sverminazione" => l.msgSverminazione,
  "Sverminazione con richiamo predefinito." =>
    l.msgSverminazioneConRichiamoPredefinito,
  "Tatuaggio" => l.msgTatuaggio,
  "Tatuaggio (opzionale)" => l.msgTatuaggioOpzionale,
  "Telefono" => l.msgTelefono,
  "Telefono (fisso)" => l.msgTelefonoFisso,
  "Telefono (mobile)" => l.msgTelefonoMobile,
  "Telefono del proprietario" => l.msgTelefonoDelProprietario,
  "Telefono proprietario" => l.msgTelefonoProprietario,
  "Telefono veterinario" => l.msgTelefonoVeterinario,
  "Telefono veterinario (fisso)" => l.msgTelefonoVeterinarioFisso,
  "Telefono veterinario (mobile/WhatsApp)" =>
    l.msgTelefonoVeterinarioMobileWhatsApp,
  "Terapia" => l.msgTerapia,
  "Terapia conclusa: i promemoria sono disattivati." =>
    l.msgTerapiaConclusaIPromemoriaSonoDisattivati,
  "Terapie" => l.msgTerapie,
  "Terapie con farmaco, periodo e posologia" =>
    l.msgTerapieConFarmacoPeriodoEPosologia,
  "Terapie concluse" => l.msgTerapieConcluse,
  "Terapie in corso" => l.msgTerapieInCorso,
  "Test FIV/FeLV" => l.msgTestFIVFeLV,
  "Test FIV/FeLV con data ed esito" => l.msgTestFIVFeLVConDataEdEsito,
  "Ti aiuterò a configurare BauBook passo dopo passo, per gestire al meglio i tuoi amici a 4 zampe!" =>
    l.msgTiAiuteroAConfigurareBauBookPassoDopo,
  "Tieni sotto controllo le spese del tuo animale!" =>
    l.msgTieniSottoControlloLeSpeseDelTuo,
  "Tipo" => l.msgTipo,
  "Tipo di analisi" => l.msgTipoDiAnalisi,
  "Tipo di animale" => l.msgTipoDiAnimale,
  "Tipo di animale, nome, razza, microchip e date ufficiali" =>
    l.msgTipoDiAnimaleNomeRazzaMicrochipE,
  "Tipo di sverminazione (es. Vermifugo)" =>
    l.msgTipoDiSverminazioneEsVermifugo,
  "Tipo, data e prossimo richiamo" => l.msgTipoDataEProssimoRichiamo,
  "Tipo: {v}" => l.msgTipoV(args["v"] ?? "{v}"),
  "Tipologia" => l.msgTipologia,
  "Tipologia (es. Sterilizzazione)" => l.msgTipologiaEsSterilizzazione,
  "Tocca + per aggiungere la prima voce in {section}." =>
    l.msgToccaPerAggiungereLaPrimaVoceIn(args["section"] ?? "{section}"),
  "Tocca per scegliere dalla galleria" => l.msgToccaPerScegliereDallaGalleria,
  "Tocca un giorno per vedere i dettagli" =>
    l.msgToccaUnGiornoPerVedereIDettagli,
  "Token gratuiti {provider} terminati su tutti i modelli ({models}). Riprova quando il limite si azzera o cambia provider nelle impostazioni." =>
    l.msgTokenGratuitiProviderTerminatiSuTuttiI(
      args["provider"] ?? "{provider}",
      args["models"] ?? "{models}",
    ),
  "Totale" => l.msgTotale,
  "Totale speso" => l.msgTotaleSpeso,
  "Totali per anno e dettaglio." => l.msgTotaliPerAnnoEDettaglio,
  "Tra {n} giorni è previsto: {what} per {name}" =>
    l.msgTraNGiorniEPrevistoWhatPer(
      args["n"] ?? "{n}",
      args["what"] ?? "{what}",
      args["name"] ?? "{name}",
    ),
  "Traduzioni migliorate nei moduli sanitari, nei messaggi e nel PDF." =>
    l.msgTraduzioniMigliorateNeiModuliSanitariNeiMessaggi,
  "Trascina la foto per spostarla, pizzica per ingrandire." =>
    l.msgTrascinaLaFotoPerSpostarlaPizzicaPer,
  "Troppi dati per creare il QR di emergenza." =>
    l.msgTroppiDatiPerCreareIlQRDi,
  "Tutti gli animali, spese raggruppate per tipologia" =>
    l.msgTuttiGliAnimaliSpeseRaggruppatePerTipologia,
  "Tutti i dati restano salvati solo sul tuo dispositivo: nessuna informazione viene condivisa o inviata a server esterni." =>
    l.msgTuttiIDatiRestanoSalvatiSoloSul,
  "Tutto in regola" => l.msgTuttoInRegola,
  "Tutto pronto!" => l.msgTuttoPronto,
  "URL endpoint *" => l.msgURLEndpoint,
  "URL non valido: serve http:// o https:// con un host." =>
    l.msgURLNonValidoServeHttpOHttps,
  "Ultima: {d}" => l.msgUltimaD(args["d"] ?? "{d}"),
  "Ultimi 12 mesi" => l.msgUltimi12Mesi,
  "Ultimo antiparassitario" => l.msgUltimoAntiparassitario,
  "Ultimo antiparassitario e prossime scadenze" =>
    l.msgUltimoAntiparassitarioEProssimeScadenze,
  "Ultimo peso" => l.msgUltimoPeso,
  "Un biscottino" => l.msgUnBiscottino,
  "Un biscottino per me?" => l.msgUnBiscottinoPerMe,
  "Una scatola di biscotti" => l.msgUnaScatolaDiBiscotti,
  "Usa" => l.msgUsa,
  "Usa la mia posizione" => l.msgUsaLaMiaPosizione,
  "Vaccinazione" => l.msgVaccinazione,
  "Vaccinazioni" => l.msgVaccinazioni,
  "Vaccini" => l.msgVaccini,
  "Vaccino" => l.msgVaccino,
  "Variazione" => l.msgVariazione,
  "Versione provvisoria di test" => l.msgVersioneProvvisoriaDiTest,
  "Versioni e cambiamenti di BauBook" => l.msgVersioniECambiamentiDiBauBook,
  "Veterinari e cliniche veterinarie" => l.msgVeterinariEClinicheVeterinarie,
  "Veterinari e contatti" => l.msgVeterinariEContatti,
  "Veterinari, toelettatori, pensioni e numeri di emergenza." =>
    l.msgVeterinariToelettatoriPensioniENumeriDiEmergenza,
  "Veterinario" => l.msgVeterinario,
  "Veterinario (opzionale)" => l.msgVeterinarioOpzionale,
  "Veterinario aggiornato" => l.msgVeterinarioAggiornato,
  "Veterinario di fiducia e clinica" => l.msgVeterinarioDiFiduciaEClinica,
  "Visita / farmaco" => l.msgVisitaFarmaco,
  "Visita programmata" => l.msgVisitaProgrammata,
  "Visita programmata: sarà nel calendario con promemoria 7 giorni prima." =>
    l.msgVisitaProgrammataSaraNelCalendarioConPromemoria,
  "Visita veterinaria" => l.msgVisitaVeterinaria,
  "Visite e farmaci" => l.msgVisiteEFarmaci,
  "Visite veterinarie" => l.msgVisiteVeterinarie,
  "Visite veterinarie e farmaci" => l.msgVisiteVeterinarieEFarmaci,
  "Vuoi aggiungere i dati del tuo veterinario? Così potrai contattarlo rapidamente!" =>
    l.msgVuoiAggiungereIDatiDelTuoVeterinario,
  "Vuoi aggiungere il pacchetto di Muffin a WhatsApp?" =>
    l.msgVuoiAggiungereIlPacchettoDiMuffinA,
  "Vuoi attivare l’Assistente di BauBook? Ti aiuterà con consigli e informazioni utili sui tuoi animali." =>
    l.msgVuoiAttivareLAssistenteDiBauBookTiAiutera,
  "WhatsApp non è installato o non supporta gli sticker." =>
    l.msgWhatsAppNonEInstallatoONonSupporta,
  "allegati non disponibili" => l.msgAllegatiNonDisponibili,
  "allegato non disponibile" => l.msgAllegatoNonDisponibile,
  "animale" => l.msgAnimale_95a0c816,
  "animali" => l.msgAnimali,
  "anni" => l.msgAnni,
  "anno" => l.msgAnno,
  "cane" => l.msgCane_df392201,
  "cani" => l.msgCani,
  "chiave API" => l.msgChiaveAPI_279df770,
  "chiavi API" => l.msgChiaviAPI,
  "da somministrare oggi" => l.msgDaSomministrareOggi,
  "data {v}" => l.msgDataV(args["v"] ?? "{v}"),
  "domani" => l.msgDomani,
  "e" => l.msgE,
  "entro 7 giorni" => l.msgEntro7Giorni,
  "es. gpt-4o-mini" => l.msgEsGpt4oMini,
  "fine {v}" => l.msgFineV(args["v"] ?? "{v}"),
  "fino al" => l.msgFinoAl,
  "fino al {v}" => l.msgFinoAlV(args["v"] ?? "{v}"),
  "gatti" => l.msgGatti,
  "gatto" => l.msgGatto_aef5629b,
  "i record" => l.msgIRecord,
  "ieri" => l.msgIeri,
  "il record" => l.msgIlRecord,
  "in scadenza oggi" => l.msgInScadenzaOggi,
  "libretti salvati sul dispositivo" => l.msgLibrettiSalvatiSulDispositivo,
  "libretto salvato sul dispositivo" => l.msgLibrettoSalvatoSulDispositivo,
  "mese" => l.msgMese,
  "mesi" => l.msgMesi,
  "mg per kg" => l.msgMgPerKg,
  "mg per ml" => l.msgMgPerMl,
  "modifica" => l.msgModifica_05903089,
  "modifiche" => l.msgModifiche,
  "non sterilizzato" => l.msgNonSterilizzato,
  "note aggiornate" => l.msgNoteAggiornate,
  "oggi" => l.msgOggi_7efe2090,
  "posologia \"{v}\"" => l.msgPosologiaV_46eb3c39(args["v"] ?? "{v}"),
  "posologia: {v}" => l.msgPosologiaV_ba80aff4(args["v"] ?? "{v}"),
  "programmata" => l.msgProgrammata,
  "prossima {v}" => l.msgProssimaV(args["v"] ?? "{v}"),
  "prossima: {v}" => l.msgProssimaV_e0b178d9(args["v"] ?? "{v}"),
  "ripristinate" => l.msgRipristinate,
  "scade domani" => l.msgScadeDomani,
  "scadenza" => l.msgScadenza_043ffcde,
  "scadenze" => l.msgScadenze,
  "scaduta" => l.msgScaduta,
  "scadute" => l.msgScadute,
  "scaduto da {n} g" => l.msgScadutoDaNG(args["n"] ?? "{n}"),
  "scaduto da {n} giorni" => l.msgScadutoDaNGiorni(args["n"] ?? "{n}"),
  "sterilizzata" => l.msgSterilizzata,
  "sterilizzato" => l.msgSterilizzato,
  "tatuaggio" => l.msgTatuaggio_f0fb81fd,
  "terapia" => l.msgTerapia_04841ef2,
  "titolo \"{v}\"" => l.msgTitoloV(args["v"] ?? "{v}"),
  "tra 7 giorni" => l.msgTra7Giorni,
  "tra {n} g" => l.msgTraNG(args["n"] ?? "{n}"),
  "tra {n} giorni" => l.msgTraNGiorni(args["n"] ?? "{n}"),
  "valore {v}" => l.msgValoreV(args["v"] ?? "{v}"),
  "veterinario" => l.msgVeterinario_506f84b5,
  "voce non leggibile saltata" => l.msgVoceNonLeggibileSaltata,
  "voci non leggibili saltate" => l.msgVociNonLeggibiliSaltate,
  "{b} in scadenza oggi" => l.msgBInScadenzaOggi(args["b"] ?? "{b}"),
  "{b} scade domani" => l.msgBScadeDomani(args["b"] ?? "{b}"),
  "{b}: domani" => l.msgBDomani(args["b"] ?? "{b}"),
  "{b}: oggi" => l.msgBOggi(args["b"] ?? "{b}"),
  "{b}: tra 7 giorni" => l.msgBTra7Giorni(args["b"] ?? "{b}"),
  "{days} giorni somministrati" => l.msgDaysGiorniSomministrati(
    args["days"] ?? "{days}",
  ),
  "{names} — Elimina {type}{title} del {date}" =>
    l.msgNamesEliminaTypeTitleDelDate(
      args["names"] ?? "{names}",
      args["type"] ?? "{type}",
      args["title"] ?? "{title}",
      args["date"] ?? "{date}",
    ),
  "{names} — Modifica {type}{title}: {changes}" =>
    l.msgNamesModificaTypeTitleChanges(
      args["names"] ?? "{names}",
      args["type"] ?? "{type}",
      args["title"] ?? "{title}",
      args["changes"] ?? "{changes}",
    ),
  "{n} animali aggiunti: {names}" => l.msgNAnimaliAggiuntiNames(
    args["n"] ?? "{n}",
    args["names"] ?? "{names}",
  ),
  "{n} copie" => l.msgNCopie(args["n"] ?? "{n}"),
  "{n} giorni somministrati" => l.msgNGiorniSomministrati(args["n"] ?? "{n}"),
  "{n} · {t}" => l.msgNT(args["n"] ?? "{n}", args["t"] ?? "{t}"),
  "{n}/{m} giorni" => l.msgNMGiorni(args["n"] ?? "{n}", args["m"] ?? "{m}"),
  "{n}: terapia" => l.msgNTerapia(args["n"] ?? "{n}"),
  "{n}: {t}" => l.msgNT_35763ab9(args["n"] ?? "{n}", args["t"] ?? "{t}"),
  "{t} — da somministrare oggi" => l.msgTDaSomministrareOggi(
    args["t"] ?? "{t}",
  ),
  "È un codice segreto che identifica il tuo account presso il provider e permette a BauBook di effettuare le richieste. Non è la password del tuo account. Non condividerla; puoi revocarla e crearne una nuova sul sito del provider. Viene salvata sul dispositivo e inviata al provider per autenticare le richieste." =>
    l.msgEUnCodiceSegretoCheIdentificaIl,
  _ => null,
};
