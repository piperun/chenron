import "package:chenron/services/archive_queue.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late MockDatabaseHelper mockDb;
  late ConfigDatabase configDb;
  late ArchiveQueue queue;
  late List<(String, String)> usedKeys;

  setUpAll(installTestLogger);

  setUp(() async {
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    configDb = ConfigDatabase(
      queryExecutor: NativeDatabase.memory(),
      setupOnInit: true,
    );
    await configDb.setup();
    usedKeys = [];
    queue = ArchiveQueue(
      appDb: mockDb.database,
      configDb: configDb,
      delayBetweenJobs: Duration.zero,
      clientFactory: (accessKey, secretKey) {
        usedKeys.add((accessKey, secretKey));
        return _FakeClient();
      },
    );
  });

  tearDown(() async {
    await mockDb.dispose();
    await configDb.close();
  });

  Future<void> setKeys(String accessKey, String secretKey) async =>
      configDb.updateUserConfig(
        id: (await configDb.getUserConfig())!.data.id,
        archiveOrgS3AccessKey: accessKey,
        archiveOrgS3SecretKey: secretKey,
      );

  Future<void> queueLink(String url) async {
    final link = await mockDb.database.createLink(link: url);
    await mockDb.database.queueLinkForArchiving(link.linkId);
  }

  Future<List<String>> statuses() async =>
      (await mockDb.database.getAllBackgroundJobs())
          .map((job) => job.status)
          .toList();

  test("sends nothing without both keys", () async {
    await queueLink("https://example.com");
    await queue.process();
    await setKeys("access", "");
    await queue.process();

    expect(usedKeys, isEmpty);
    expect(await statuses(), [BackgroundJobStatus.queued]);
  });

  test("uses keys that were added after it was created", () async {
    await queueLink("https://example.com");
    await queue.process();
    await setKeys("access", "secret");
    await queue.process();

    expect(usedKeys, [("access", "secret")]);
    expect(await statuses(), [BackgroundJobStatus.completed]);
  });

  test("overlapping runs send every link once", () async {
    await setKeys("access", "secret");
    await queueLink("https://a.example.com");
    final first = queue.process();
    await queueLink("https://b.example.com");
    await queue.process();
    await first;

    expect(usedKeys, hasLength(2));
    expect(await statuses(), everyElement(BackgroundJobStatus.completed));
  });
}

class _FakeClient extends MockArchiveOrgClient {
  _FakeClient() : super(delayMs: 0);

  @override
  Future<String> archiveAndWait(String targetUrl, {options}) async =>
      "https://web.archive.org/web/1/$targetUrl";
}
