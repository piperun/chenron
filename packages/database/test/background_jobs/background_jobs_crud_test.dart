import "package:database/database.dart";
import "package:database/src/features/background_jobs/crud.dart";
import "package:database/src/features/link/create.dart";
import "package:drift/drift.dart" show Value;
import "package:flutter_test/flutter_test.dart";
import "package:chenron_mockups/chenron_mockups.dart";

void main() {
  setUpAll(() {
    installFakePathProvider();
    installTestLogger();
  });

  late AppDatabase database;

  setUp(() {
    database = AppDatabase(
      databaseName: "test_db",
      setupOnInit: true,
      debugMode: true,
    );
  });

  tearDown(() async {
    await database.delete(database.backgroundJobs).go();
    await database.delete(database.links).go();
    await database.close();
  });

  group("ArchiveQueueCrud", () {
    test("enqueueArchiveJob creates a queued job", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-123",
        url: "https://example.com",
        service: "archive_org",
      );

      expect(id, isNotEmpty);
      final job = await database.getBackgroundJob(id);
      expect(job, isNotNull);
      expect(job!.status, "queued");
      expect(job.linkId, "link-123");
      expect(job.url, "https://example.com");
      expect(job.service, "archive_org");
      expect(job.attempts, 0);
    });

    test("updating status preserves a stored error when error is omitted",
        () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );
      // A failed attempt records why it failed.
      await database.updateBackgroundJobStatus(
        id: id,
        status: "failed",
        error: "network timeout",
        incrementAttempts: true,
      );
      // Re-processing flips it to in_progress without restating the error.
      await database.updateBackgroundJobStatus(id: id, status: "in_progress");

      final job = await database.getBackgroundJob(id);
      expect(job!.status, "in_progress");
      // The prior error must survive a status-only transition.
      expect(job.error, "network timeout");
    });

    test("updating status preserves a stored resultUrl when omitted", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );
      await database.updateBackgroundJobStatus(
        id: id,
        status: "completed",
        resultUrl: "https://web.archive.org/snap/1",
      );
      // A later status touch (without resultUrl) must not wipe the snapshot.
      await database.updateBackgroundJobStatus(id: id, status: "queued");

      final job = await database.getBackgroundJob(id);
      expect(job!.resultUrl, "https://web.archive.org/snap/1");
    });

    test("incrementAttempts raises attempts by exactly one per call", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );
      await database.updateBackgroundJobStatus(
          id: id, status: "queued", incrementAttempts: true);
      await database.updateBackgroundJobStatus(
          id: id, status: "queued", incrementAttempts: true);

      final job = await database.getBackgroundJob(id);
      expect(job!.attempts, 2);
    });

    test("concurrent attempt increments do not lose updates", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );

      // Fire many increments concurrently; a read-modify-write would race and
      // lose increments, an atomic UPDATE keeps every one.
      await Future.wait(List.generate(
        20,
        (_) => database.updateBackgroundJobStatus(
            id: id, status: "queued", incrementAttempts: true),
      ));

      final job = await database.getBackgroundJob(id);
      expect(job!.attempts, 20);
    });

    test("getNextQueuedJob returns oldest queued job", () async {
      await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://first.com",
        service: "archive_org",
      );
      await Future.delayed(const Duration(milliseconds: 10));
      await database.enqueueArchiveJob(
        linkId: "link-2",
        url: "https://second.com",
        service: "archive_org",
      );

      final next = await database.getNextQueuedArchiveJob();
      expect(next, isNotNull);
      expect(next!.url, "https://first.com");
    });

    test("getNextQueuedJob skips in_progress and completed jobs", () async {
      final id1 = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://in-progress.com",
        service: "archive_org",
      );
      await database.updateBackgroundJobStatus(id: id1, status: "in_progress");

      final id2 = await database.enqueueArchiveJob(
        linkId: "link-2",
        url: "https://completed.com",
        service: "archive_org",
      );
      await database.updateBackgroundJobStatus(
        id: id2,
        status: "completed",
        resultUrl: "https://archive.org/web/...",
      );

      await database.enqueueArchiveJob(
        linkId: "link-3",
        url: "https://queued.com",
        service: "archive_org",
      );

      final next = await database.getNextQueuedArchiveJob();
      expect(next!.url, "https://queued.com");
    });

    test("getNextQueuedJob returns null when queue is empty", () async {
      final next = await database.getNextQueuedArchiveJob();
      expect(next, isNull);
    });

    test("updateArchiveJobStatus updates status and resultUrl", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );

      await database.updateBackgroundJobStatus(
        id: id,
        status: "completed",
        resultUrl: "https://web.archive.org/web/123/https://example.com",
      );

      final job = await database.getBackgroundJob(id);
      expect(job!.status, "completed");
      expect(
        job.resultUrl,
        "https://web.archive.org/web/123/https://example.com",
      );
    });

    test("updateArchiveJobStatus updates error and increments attempts",
        () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );

      await database.updateBackgroundJobStatus(
        id: id,
        status: "failed",
        error: "Timeout after 5 minutes",
        incrementAttempts: true,
      );

      final job = await database.getBackgroundJob(id);
      expect(job!.status, "failed");
      expect(job.error, "Timeout after 5 minutes");
      expect(job.attempts, 1);
    });

    test("re-queue a failed job resets status to queued", () async {
      final id = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );

      await database.updateBackgroundJobStatus(
        id: id,
        status: "failed",
        error: "Temporary error",
        incrementAttempts: true,
      );

      await database.updateBackgroundJobStatus(id: id, status: "queued");

      final job = await database.getBackgroundJob(id);
      expect(job!.status, "queued");
      expect(job.attempts, 1);
    });

    test("getPendingJobCount returns correct count", () async {
      await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://a.com",
        service: "archive_org",
      );
      await database.enqueueArchiveJob(
        linkId: "link-2",
        url: "https://b.com",
        service: "archive_org",
      );

      expect(await database.getPendingArchiveJobCount(), 2);
    });

    test("clearCompletedJobs removes only completed jobs", () async {
      final id1 = await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://done.com",
        service: "archive_org",
      );
      await database.updateBackgroundJobStatus(id: id1, status: "completed");

      await database.enqueueArchiveJob(
        linkId: "link-2",
        url: "https://pending.com",
        service: "archive_org",
      );

      await database.clearCompletedBackgroundJobs();

      expect(await database.getPendingArchiveJobCount(), 1);
      expect(await database.getBackgroundJob(id1), isNull);
    });

    test("hasArchiveJob prevents duplicate enqueue", () async {
      await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://example.com",
        service: "archive_org",
      );

      expect(
        await database.hasArchiveJob(linkId: "link-1", service: "archive_org"),
        isTrue,
      );
      expect(
        await database.hasArchiveJob(linkId: "link-1", service: "archive_is"),
        isFalse,
      );
    });
  });

  group("queueLinkForArchiving", () {
    late String linkId;
    late int notified;

    setUp(() async {
      linkId = (await database.createLink(link: "https://example.com")).linkId;
      notified = 0;
      database.onArchiveJobEnqueued = () => notified++;
    });

    test("queues the link and lets the app know", () async {
      await database.queueLinkForArchiving(linkId);

      final job = (await database.getAllBackgroundJobs()).single;
      expect(job.linkId, linkId);
      expect(job.url, "https://example.com");
      expect(job.service, BackgroundJobService.archiveOrg);
      expect(job.status, BackgroundJobStatus.queued);
      expect(notified, 1);
    });

    test("leaves out a link that is waiting already", () async {
      await database.queueLinkForArchiving(linkId);
      await database.queueLinkForArchiving(linkId);

      expect(await database.getAllBackgroundJobs(), hasLength(1));
      expect(notified, 1);
    });

    test("leaves out a link that is archived already", () async {
      await (database.update(database.links)
            ..where((l) => l.id.equals(linkId)))
          .write(const LinksCompanion(
              archiveOrgUrl: Value("https://web.archive.org/web/1/x")));
      await database.queueLinkForArchiving(linkId);

      expect(await database.getAllBackgroundJobs(), isEmpty);
      expect(notified, 0);
    });

    test("retrying a failed job lets the app know", () async {
      await database.queueLinkForArchiving(linkId);
      final job = (await database.getAllBackgroundJobs()).single;
      await database.updateBackgroundJobStatus(
          id: job.id, status: BackgroundJobStatus.failed);
      await database.retryArchiveJob(job.id);

      expect(notified, 2);
    });
  });

  group("recordMetadataFetch", () {
    test("writes a completed entry on success", () async {
      final id = await database.recordMetadataFetch(
        url: "https://example.com",
        succeeded: true,
        linkId: "link-1",
      );

      final job = await database.getBackgroundJob(id);
      expect(job, isNotNull);
      expect(job!.service, BackgroundJobService.metadataFetch);
      expect(job.status, BackgroundJobStatus.completed);
      expect(job.url, "https://example.com");
      expect(job.linkId, "link-1");
      expect(job.error, isNull);
    });

    test("writes a failed entry with error on failure", () async {
      final id = await database.recordMetadataFetch(
        url: "https://broken.com",
        succeeded: false,
        linkId: "link-2",
        error: "HTTP 503",
      );

      final job = await database.getBackgroundJob(id);
      expect(job!.status, BackgroundJobStatus.failed);
      expect(job.error, "HTTP 503");
    });

    test("permits null linkId for orphan fetches (background refresh)",
        () async {
      final id = await database.recordMetadataFetch(
        url: "https://orphan.com",
        succeeded: false,
        error: "Timeout",
      );

      final job = await database.getBackgroundJob(id);
      expect(job!.linkId, isNull);
      expect(job.url, "https://orphan.com");
    });

    test("metadata fetches are NOT picked up by the archive processor",
        () async {
      // Failed metadata entries shouldn't be queued — they are audit logs.
      // getNextQueuedArchiveJob filters by service, so it ignores them even
      // if a metadata entry somehow ends up with status="queued".
      await database.recordMetadataFetch(
        url: "https://meta.com",
        succeeded: false,
        error: "boom",
      );

      final next = await database.getNextQueuedArchiveJob();
      expect(next, isNull);
      expect(await database.getPendingArchiveJobCount(), 0);
    });

    test("getAllBackgroundJobs surfaces both archive jobs and metadata fetches",
        () async {
      await database.enqueueArchiveJob(
        linkId: "link-1",
        url: "https://archived.com",
        service: BackgroundJobService.archiveOrg,
      );
      await database.recordMetadataFetch(
        url: "https://fetched.com",
        succeeded: true,
        linkId: "link-1",
      );

      final all = await database.getAllBackgroundJobs();
      expect(all.length, 2);
      final services = all.map((j) => j.service).toSet();
      expect(services, containsAll([
        BackgroundJobService.archiveOrg,
        BackgroundJobService.metadataFetch,
      ]));
    });

    test("getAllBackgroundJobs caps the result at the requested limit",
        () async {
      for (var i = 0; i < 3; i++) {
        await database.enqueueArchiveJob(
          linkId: "link-$i",
          url: "https://e$i.com",
          service: "archive_org",
        );
      }

      // The activity log loads jobs into memory, so the query is bounded.
      expect(await database.getAllBackgroundJobs(limit: 2), hasLength(2));
      // A limit at/above the count, or null, returns everything.
      expect(await database.getAllBackgroundJobs(limit: 5), hasLength(3));
      expect(await database.getAllBackgroundJobs(limit: null), hasLength(3));
    });
  });
}
