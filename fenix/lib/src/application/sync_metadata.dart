/// Query-level synchronization metadata. Unlike per-document metadata,
/// this remains available when a Firestore query returns zero documents.
class SyncedCollection<T> {
  const SyncedCollection({
    required this.values,
    required this.isFromCache,
    required this.hasPendingWrites,
  });

  final List<T> values;
  final bool isFromCache;
  final bool hasPendingWrites;
}
