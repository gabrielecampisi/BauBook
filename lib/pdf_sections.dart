import 'l10n.dart';

/// Stable identifiers used by the PDF options and backup format.
enum PdfSection {
  owner,
  emergencyQr,
  allergies,
  vet,
  vaccine,
  parasite,
  deworming,
  therapy,
  visit,
  surgery,
  fivfelv,
  weight,
  analysis;

  static const all = <PdfSection>{
    owner,
    emergencyQr,
    allergies,
    vet,
    vaccine,
    parasite,
    deworming,
    therapy,
    visit,
    surgery,
    fivfelv,
    weight,
    analysis,
  };

  static Set<PdfSection>? fromNames(Object? raw) {
    if (raw is! List) return null;
    final found = values.where((s) => raw.contains(s.name)).toSet();
    return raw.isNotEmpty && found.isEmpty ? null : Set.unmodifiable(found);
  }

  String get label => switch (this) {
    owner => l10n.msgProprietario,
    emergencyQr => l10n.msgQRDiRiconoscimento,
    allergies => l10n.msgAllergieEMalattieCroniche,
    vet => l10n.msgVeterinariEContatti,
    vaccine => l10n.msgVaccinazioni,
    parasite => l10n.msgAntiparassitari,
    deworming => l10n.msgSverminazione,
    therapy => l10n.msgTerapie,
    visit => l10n.msgVisiteVeterinarieEFarmaci,
    surgery => l10n.msgSterilizzazioneEInterventi,
    fivfelv => l10n.msgTestFIVFeLV,
    weight => l10n.msgPeso,
    analysis => l10n.msgAnalisi,
  };
}
