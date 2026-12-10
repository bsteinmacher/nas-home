class MusicDlException implements Exception {
  static const offlineMessage = 'Conexão com o NAS caiu.';

  final String message;
  final bool offline;

  const MusicDlException(this.message, {this.offline = false});

  const MusicDlException.offline() : message = offlineMessage, offline = true;

  @override
  String toString() => message;
}
