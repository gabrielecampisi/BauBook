import 'l10n.dart';
import 'utils.dart';

/// Versione mostrata in home. Tenerla allineata a `version:` in pubspec.yaml.
const appVersion = '1.0.6';

class Release {
  final String version;
  final String date;
  final List<String> changes;
  const Release(this.version, this.date, this.changes);
}

/// Cronologia delle versioni, dalla più recente. Le voci usano i cataloghi ARB generati.
List<Release> get changelog => <Release>[
  Release('1.0.6', fmtDate(DateTime(2026, 12, 13)), [
    l10n.msgPlusUnSoloAcquistoNessunAbbonamento,
    l10n.msgStatisticheSpeseConFiltriAndamentoMensile,
    l10n.msgReportSanitariAvanzatiConScadenzeEdEsportazione,
    l10n.msgDiarioEAlimentazionePerOgniAnimale,
    l10n.msgSchedaPetSitterCondivisibileInTestoOPdf,
    l10n.msgTemiSfondoColoriEHomePersonalizzabili,
    l10n.msgWidgetConScadenzeTerapieEAzioniRapide,
    l10n.msgFunzioniGratuiteRestanoGratuitePlusSuAndroid,
  ]),
  Release('1.0.5', fmtDate(DateTime(2026, 12, 10)), [
    l10n.msgIlQRDiEmergenzaMostraLeEtichette,
    l10n.msgRicercaDiVeterinariEClinicheSuOpenStreetMap,
    l10n.msgAggiuntoLindirizzoDelVeterinarioAncheNeiBackup,
    l10n.msgPulsanteDiEsportazionePDFPiuVisibileNella,
    l10n.msgAggiuntoIlPacchettoDi30StickerDi,
    l10n.msgImpostazioniESottopagineAdattiveSuSmartphoneTablet,
    l10n.msgSchedaAnimaleChiamaEWhatsAppComeIcone,
    l10n.msgPulsanteAgentEBarraInferiorePiuCompatti,
    l10n.msgSceltaDellaLinguaNelleImpostazioniConSistema,
    l10n.msgSceltaDellaLinguaAncheNellaPrimaPagina,
    l10n.msgTraduzioniMigliorateNeiModuliSanitariNeiMessaggi,
    l10n.msgCondivisioneDellAppCollegamentoAGooglePlay,
  ]),
  Release('1.0.4', fmtDate(DateTime(2026, 12, 9)), [
    l10n.msgSalvataggiPiuRapidiEAffidabiliConProtezione,
    l10n.msgMigliorataLaGestioneDeiPromemoriaEDelle,
    l10n.msgBackupAutomaticiERipristinoDeiDatiPiu,
    l10n.msgMigliorateLaPrivacyELaPrecisioneDell,
    l10n.msgCorrettiIlCalcoloDellePosologieELa,
    l10n.msgMigliorataLaGestioneDiImmaginiAllegatiE,
    l10n.msgCorrezioniDiErroriEOttimizzazioniDellePrestazioni,
  ]),
  Release('1.0.3', fmtDate(DateTime(2026, 12, 9)), [
    l10n.msgNuovoStileGraficoDellaHomeEstesoA,
    l10n.msgIlQRDiEmergenzaNonIncludeI,
    l10n.msgConPiuAnimaliIlTotaleDelleSpese,
    l10n.msgDopoIlRipristinoSiTornaSubitoAlla,
    l10n.msgLAssistenteRispondeACosaPossoFare,
    l10n.msgNellaSchedaAnimaleIlMobileNonViene,
  ]),
  Release('1.0.2', fmtDate(DateTime(2026, 12, 3)), [
    l10n.msgCopiaAutomaticaConfigurabileCartellaPeriodicitaENumero,
    l10n.msgIlLinkPerLeDonazioniPuntaAl,
  ]),
  Release('1.0.1', fmtDate(DateTime(2026, 12, 3)), [
    l10n.msgLePagineDegliAllegatiPDFEntranoNel,
  ]),
  Release('1.0.0', fmtDate(DateTime(2026, 12, 3)), [
    l10n.msgInterfacciaInItalianoIngleseFranceseSpagnoloE,
    l10n.msgAssistenteAIConProviderMultipliECambio,
    l10n.msgLAssistenteLeggeLoStoricoRispondeAlle,
    l10n.msgBackupConPasswordCopiaAutomaticaEChiavi,
    l10n.msgPromemoriaRicorrentiIlRichiamoSuccessivoSiProgramma,
    l10n.msgDoseDeiFarmaciCalcolataDalPeso,
    l10n.msgSverminazioneConRichiamoPredefinito,
    l10n.msgModelliAIModificabiliPerProvider,
    l10n.msgNumeroDiVersioneInHomeConChangelog,
    l10n.msgPulsantePerSostenereLAppConUna,
  ]),
];
