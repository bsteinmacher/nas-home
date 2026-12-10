class NasRequestException implements Exception {
  final String message;
  final bool offline;
  final bool cancelled;

  const NasRequestException.offline()
    : message = 'Sem conexão com o NAS.',
      offline = true,
      cancelled = false;

  const NasRequestException.cancelled()
    : message = '',
      offline = false,
      cancelled = true;

  @override
  String toString() => message;
}
