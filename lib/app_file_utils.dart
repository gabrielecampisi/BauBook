/// Prefisso dei percorsi virtuali usati nel browser per i file dell'app.
const webFilePrefix = 'webfile:';

bool isWebFilePath(String path) => path.startsWith(webFilePrefix);

/// Nome visualizzato di un file dell'app, senza cartelle né prefisso web.
String appFileDisplayName(String path) {
  final clean = isWebFilePath(path)
      ? path.substring(webFilePrefix.length)
      : path;
  return clean.split(RegExp(r'[\\/]')).last;
}
