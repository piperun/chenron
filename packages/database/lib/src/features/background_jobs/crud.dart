import "package:database/database.dart";
import "package:database/src/core/id.dart";
import "package:database/src/core/time.dart";
import "package:drift/drift.dart";

/// Service values for the [BackgroundJobs.service] column.
class BackgroundJobService {
  static const archiveOrg = "archive_org";
  static const archiveIs = "archive_is";

  /// A metadata fetch attempt (success or failure). These entries are
  /// audit-log style — written after the fetch completes — so they never
  /// have status="queued" and are not picked up by the archive processor.
  static const metadataFetch = "metadata_fetch";

  /// True iff [service] is an archive-style queued job (eligible for the
  /// archive queue processor).
  static bool isArchive(String service) =>
      service == archiveOrg || service == archiveIs;
}

/// Status values for the [BackgroundJobs.status] column.
class BackgroundJobStatus {
  static const queued = "queued";
  static const inProgress = "in_progress";
  static const completed = "completed";
  static const failed = "failed";
}

extension BackgroundJobsCrudExtensions on AppDatabase {
  // ---------------------------------------------------------------------------
  // Archive-job specific (queued workflow)
  // ---------------------------------------------------------------------------

  /// Enqueue a new archive job. Returns the job ID.
  Future<String> enqueueArchiveJob({
    required String linkId,
    required String url,
    required String service,
  }) async {
    final id = generateId();
    await into(backgroundJobs).insert(
      BackgroundJobsCompanion.insert(
        id: id,
        linkId: Value(linkId),
        url: url,
        service: service,
      ),
    );
    return id;
  }

  /// Queues a link for archive.org and lets the app know. Does nothing if the
  /// link is archived already or waiting to be.
  Future<void> queueLinkForArchiving(String linkId) async {
    final link = await (select(links)..where((l) => l.id.equals(linkId)))
        .getSingleOrNull();
    if (link == null || link.archiveOrgUrl != null) return;
    if (await hasArchiveJob(
        linkId: linkId, service: BackgroundJobService.archiveOrg)) {
      return;
    }
    await enqueueArchiveJob(
      linkId: linkId,
      url: link.path,
      service: BackgroundJobService.archiveOrg,
    );
    onArchiveJobEnqueued?.call();
  }

  /// Get the next queued archive job (oldest first). Skips metadata-fetch
  /// entries — those are audit-log entries, not work to be processed.
  Future<BackgroundJob?> getNextQueuedArchiveJob() async {
    return (select(backgroundJobs)
          ..where((j) =>
              j.status.equals(BackgroundJobStatus.queued) &
              j.service.isIn(const [
                BackgroundJobService.archiveOrg,
                BackgroundJobService.archiveIs,
              ]))
          ..orderBy([(j) => OrderingTerm.asc(j.createdAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Count of queued + in_progress archive jobs (excludes metadata fetches).
  Future<int> getPendingArchiveJobCount() async {
    final count = countAll();
    final query = selectOnly(backgroundJobs)
      ..addColumns([count])
      ..where(backgroundJobs.status.isIn([
            BackgroundJobStatus.queued,
            BackgroundJobStatus.inProgress,
          ]) &
          backgroundJobs.service.isIn(const [
            BackgroundJobService.archiveOrg,
            BackgroundJobService.archiveIs,
          ]));
    final row = await query.getSingle();
    return row.read(count)!;
  }

  /// Retry a failed archive job by resetting its status to queued.
  Future<void> retryArchiveJob(String id) async {
    await updateBackgroundJobStatus(
      id: id,
      status: BackgroundJobStatus.queued,
    );
    onArchiveJobEnqueued?.call();
  }

  /// Check if a queued or in-progress archive job already exists for this
  /// link and service. Used to dedupe at enqueue time.
  Future<bool> hasArchiveJob({
    required String linkId,
    required String service,
  }) async {
    final query = select(backgroundJobs)
      ..where(
        (j) =>
            j.linkId.equals(linkId) &
            j.service.equals(service) &
            j.status.isIn(const [
              BackgroundJobStatus.queued,
              BackgroundJobStatus.inProgress,
            ]),
      );
    return (await query.getSingleOrNull()) != null;
  }

  // ---------------------------------------------------------------------------
  // Metadata fetch logging (audit-log workflow)
  // ---------------------------------------------------------------------------

  /// Record a metadata fetch attempt. Always written with a terminal
  /// status (completed or failed) since fetches happen synchronously —
  /// there is no queue to pull from.
  ///
  /// [linkId] is optional: the startup metadata refresh pass iterates
  /// the metadata cache (keyed by URL), so no specific link is associated.
  /// Rows aged out by the activity-log TTL (see `MainSetup`).
  Future<String> recordMetadataFetch({
    required String url,
    required bool succeeded,
    String? linkId,
    String? error,
  }) async {
    final id = generateId();
    await into(backgroundJobs).insert(
      BackgroundJobsCompanion.insert(
        id: id,
        linkId: Value(linkId),
        url: url,
        service: BackgroundJobService.metadataFetch,
        status: Value(succeeded
            ? BackgroundJobStatus.completed
            : BackgroundJobStatus.failed),
        error: Value(error),
      ),
    );
    return id;
  }

  // ---------------------------------------------------------------------------
  // Generic background-job queries (read-only / cleanup)
  // ---------------------------------------------------------------------------

  /// Get a single background job by ID.
  Future<BackgroundJob?> getBackgroundJob(String id) async {
    return (select(backgroundJobs)..where((j) => j.id.equals(id)))
        .getSingleOrNull();
  }

  /// Update job status, optionally setting resultUrl, error, and incrementing
  /// attempts. Works for any job kind.
  Future<void> updateBackgroundJobStatus({
    required String id,
    required String status,
    String? resultUrl,
    String? error,
    bool incrementAttempts = false,
  }) async {
    await transaction(() async {
      final updated =
          await (update(backgroundJobs)..where((j) => j.id.equals(id))).write(
        BackgroundJobsCompanion(
          status: Value(status),
          // Omitted fields are preserved: a status-only transition (e.g. a
          // retry flipping the job to in_progress) must not erase a
          // previously stored resultUrl or error.
          resultUrl:
              resultUrl == null ? const Value.absent() : Value(resultUrl),
          error: error == null ? const Value.absent() : Value(error),
          updatedAt: Value(dbNow()),
        ),
      );

      // Increment in a single atomic statement so concurrent callers cannot
      // lose a bump through read-modify-write. Skip when the row is absent.
      if (incrementAttempts && updated > 0) {
        await customUpdate(
          "UPDATE background_jobs SET attempts = attempts + 1 WHERE id = ?",
          variables: [Variable.withString(id)],
          updates: {backgroundJobs},
        );
      }
    });
  }

  /// Remove completed jobs (cleanup) — applies to both archive jobs and
  /// metadata-fetch entries.
  Future<void> clearCompletedBackgroundJobs() async {
    await (delete(backgroundJobs)
          ..where((j) => j.status.equals(BackgroundJobStatus.completed)))
        .go();
  }

  /// Get background jobs (archive + metadata fetches), newest first.
  ///
  /// This is what the activity log surfaces — and it loads the whole result
  /// into memory to filter client-side, so it is bounded to the most recent
  /// [limit] rows by default. The table holds live state, not durable
  /// history, so a cap is appropriate; pass `limit: null` for the full set.
  Future<List<BackgroundJob>> getAllBackgroundJobs({int? limit = 500}) async {
    final query = select(backgroundJobs)
      ..orderBy([(j) => OrderingTerm.desc(j.updatedAt)]);
    if (limit != null) {
      query.limit(limit);
    }
    return query.get();
  }

  /// Mark any `in_progress` row that hasn't been touched in the last
  /// [staleAfter] as failed. Used at startup to recover jobs orphaned by
  /// a crash or kill — without this they sit forever, displayed as
  /// "Archiving..." even though no work is happening.
  ///
  /// Returns the number of rows reclaimed.
  Future<int> recoverOrphanedBackgroundJobs({
    Duration staleAfter = const Duration(minutes: 30),
  }) async {
    final cutoff = dbNow().subtract(staleAfter);
    return (update(backgroundJobs)
          ..where((j) =>
              j.status.equals(BackgroundJobStatus.inProgress) &
              j.updatedAt.isSmallerThanValue(cutoff)))
        .write(BackgroundJobsCompanion(
      status: const Value(BackgroundJobStatus.failed),
      error: const Value("App killed mid-job (auto-recovered)"),
      updatedAt: Value(dbNow()),
    ));
  }

  /// Delete rows whose `updated_at` is older than [olderThan].
  ///
  /// Pass `null` to disable TTL (permanent retention). Returns the
  /// number of rows deleted.
  Future<int> purgeOldBackgroundJobs({required Duration? olderThan}) async {
    if (olderThan == null) return 0;
    final cutoff = dbNow().subtract(olderThan);
    return (delete(backgroundJobs)
          ..where((j) => j.updatedAt.isSmallerThanValue(cutoff)))
        .go();
  }
}
