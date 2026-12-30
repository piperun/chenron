import "dart:async";
import "dart:convert";
import "dart:io";

import "package:chenron/features/browser_extension/service/extension_api.dart";
import "package:chenron/features/browser_extension/service/extension_server.dart";
import "package:chenron/features/settings/service/config_service.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:core/patterns/include_options.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:signals/signals.dart";

class _MockAppDatabaseLifecycle extends AppDatabaseLifecycle {
  final AppDatabase _injected;

  _MockAppDatabaseLifecycle(this._injected);

  @override
  AppDatabase get appDatabase => _injected;
}

class _MockConfigDatabaseLifecycle extends ConfigDatabaseLifecycle {
  final ConfigDatabase _injected;

  _MockConfigDatabaseLifecycle(this._injected);

  @override
  ConfigDatabase get configDatabase => _injected;
}

typedef _Answer = ({
  int status,
  Map<String, dynamic> body,
  HttpHeaders headers
});

void main() {
  const code = "the-code";
  const extensionOrigin = "chrome-extension://abcdefghijklmnop";

  late MockDatabaseHelper mockDb;
  late AppDatabase db;
  late ConfigDatabase configDb;
  late ExtensionServer server;
  late HttpClient client;
  late String recipes;
  late String work;

  setUpAll(installTestLogger);

  setUp(() async {
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    db = mockDb.database;
    configDb = ConfigDatabase(
      queryExecutor: NativeDatabase.memory(),
      setupOnInit: true,
    );
    await configDb.setup();
    await GetIt.I.reset();
    GetIt.I
      ..registerSingleton<Signal<AppDatabaseLifecycle>>(
        signal(_MockAppDatabaseLifecycle(db)),
      )
      ..registerSingleton<Signal<ConfigDatabaseLifecycle>>(
        signal(_MockConfigDatabaseLifecycle(configDb)),
      )
      ..registerLazySingleton<ConfigService>(ConfigService.new);

    Future<String> createFolder(String title) async => (await db.createFolder(
          folderInfo: FolderDraft(title: title, description: ""),
        ))
            .folderId;
    recipes = await createFolder("Recipes");
    work = await createFolder("Work stuff");

    client = HttpClient();
    server = ExtensionServer(ExtensionApi(), port: 0);
    await server.start(code: code);
  });

  tearDown(() async {
    client.close(force: true);
    await server.stop();
    await mockDb.dispose();
    await configDb.close();
    await GetIt.I.reset();
  });

  Future<_Answer> send(
    String path,
    Object? body, {
    String method = "POST",
    String? authorization = "Bearer $code",
    String? origin = extensionOrigin,
    String? host,
  }) async {
    final request =
        await client.open(method, "127.0.0.1", server.port!, "/v1/$path");
    request.headers.contentType = ContentType.json;
    if (authorization != null) {
      request.headers.set(HttpHeaders.authorizationHeader, authorization);
    }
    if (origin != null) request.headers.set("origin", origin);
    if (host != null) request.headers.set(HttpHeaders.hostHeader, host);
    if (method != "GET") {
      request.write(body is String ? body : jsonEncode(body));
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (
      status: response.statusCode,
      body: jsonDecode(text) as Map<String, dynamic>,
      headers: response.headers,
    );
  }

  Future<List<String>> urls() async =>
      (await db.select(db.links).get()).map((link) => link.path).toList();

  Future<LinkResult> savedLink(String url) async {
    final link = await (db.select(db.links)..where((l) => l.path.equals(url)))
        .getSingle();
    return (await db.getLink(
      linkId: link.id,
      includeOptions: const IncludeOptions({AppDataInclude.tags}),
    ))!;
  }

  Future<Set<String>> foldersOf(String url) async {
    final link = await savedLink(url);
    return {
      for (final folder in await db.getParentFolders(itemId: link.data.id))
        folder.title,
    };
  }

  Set<String> titles(Object? folders) => {
        for (final folder in folders! as List<dynamic>)
          (folder as Map<String, dynamic>)["title"] as String,
      };

  group("who may ask", () {
    const save = {"url": "https://example.com/a"};

    test("nobody without the right code", () async {
      for (final authorization in [
        null,
        "",
        "Bearer ",
        "Bearer wrong",
        "Bearer $code-and-more",
        code,
      ]) {
        final answer = await send("links", save, authorization: authorization);
        expect(answer.status, 401, reason: "$authorization");
      }
      expect(await urls(), isEmpty);
    });

    test("no web page, even with the code", () async {
      for (final origin in [
        "https://example.com",
        "http://127.0.0.1:${server.port}",
        "null",
        "file://",
      ]) {
        expect((await send("links", save, origin: origin)).status, 403,
            reason: origin);
      }
      expect(await urls(), isEmpty);
    });

    test("no site that points its own name here", () async {
      for (final host in ["evil.example", "localhost:${server.port}"]) {
        expect((await send("links", save, host: host)).status, 403,
            reason: host);
      }
      expect(await urls(), isEmpty);
    });

    test("browsers get no permission to let a page in", () async {
      final preflight = await send(
        "links",
        null,
        method: "OPTIONS",
        authorization: null,
        origin: "https://example.com",
      );
      expect(preflight.status, 403);
      for (final answer in [preflight, await send("links", save)]) {
        expect(answer.headers.value("access-control-allow-origin"), isNull);
      }
    });

    test("Firefox and requests without an origin", () async {
      expect((await send("page", save, origin: "moz-extension://1a2b")).status,
          200);
      expect((await send("page", save, origin: null)).status, 200);
    });

    test("only with a new code once there is one", () async {
      await server.start(code: "new-code");
      expect((await send("page", save)).status, 401);
      expect(
          (await send("page", save, authorization: "Bearer new-code")).status,
          200);
    });
  });

  test("a second server can't take the port", () async {
    final second = ExtensionServer(ExtensionApi(), port: server.port!);
    await expectLater(second.start(code: "x"), throwsA(isA<SocketException>()));
    expect((await send("page", {"url": "https://example.com"})).status, 200);
  });

  test("answers malformed requests", () async {
    expect((await send("links", "{")).status, 400);
    expect((await send("links", "[]")).status, 400);
    expect((await send("links", <String, Object>{})).status, 400);
    expect((await send("links", {"url": 1})).status, 400);
    expect(
        (await send("links", {"url": "https://example.com", "tags": "a"}))
            .status,
        400);
    expect((await send("links", "x" * 70000)).status, 413);
    expect((await send("nothing", <String, Object>{})).status, 404);
    expect((await send("links", null, method: "GET")).status, 405);
    expect(await urls(), isEmpty);
  });

  test("a refusal arrives and leaves the connection usable", () async {
    final socket = await Socket.connect("127.0.0.1", server.port!);
    addTearDown(socket.destroy);
    final statuses = StreamIterator(utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .where((line) => line.startsWith("HTTP/1.1 ")));

    Future<String> post(String body, {String as = code}) async {
      socket.write("POST /v1/page HTTP/1.1\r\n"
          "Host: 127.0.0.1:${server.port}\r\n"
          "Authorization: Bearer $as\r\n"
          "Content-Length: ${body.length}\r\n\r\n");
      await socket.flush();
      // Separately, so that the server can answer before it has the body.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      socket.write(body);
      return await statuses.moveNext() ? statuses.current : "closed";
    }

    const page = '{"url": "https://example.com"}';
    expect(await post(page, as: "wrong"), contains("401"));
    expect(await post("x" * 1000000), contains("413"));
    expect(await post(page), contains("200"));
  });

  group("a page", () {
    test("comes with suggestions for its site and folder", () async {
      await db.createLink(link: "https://unrelated.example/1", tags: [
        Metadata(value: "popular", type: MetadataTypeEnum.tag),
      ]);
      await db.createLink(link: "https://unrelated.example/2", tags: [
        Metadata(value: "popular", type: MetadataTypeEnum.tag),
      ]);
      await send("links", {
        "url": "https://example.com/bread",
        "tags": ["baking"],
        "folderIds": [recipes],
      });

      final answer = await send("page", {"url": "https://example.com/soup"});

      expect(answer.status, 200);
      expect(answer.body["saved"], isNull);
      expect(answer.body["tags"], ["baking", "popular"]);
      expect((answer.body["folders"] as List<dynamic>).first,
          {"id": recipes, "title": "Recipes"});
      expect(answer.body["defaultFolderId"], await db.getDefaultFolderId());

      final elsewhere = await send("page", {
        "url": "https://other.example",
        "folderIds": [recipes],
      });
      expect(elsewhere.body["tags"], ["baking", "popular"]);
    });

    test("tells how it is saved already", () async {
      const url = "https://example.com/bread";
      await send("links", {
        "url": url,
        "tags": ["baking"],
        "folderIds": [recipes],
      });

      final saved = (await send("page", {"url": url})).body["saved"]
          as Map<String, dynamic>;

      expect(saved["tags"], ["baking"]);
      expect(titles(saved["folders"]), {"Recipes"});
    });

    test("that can't be saved is refused", () async {
      for (final url in [
        "chrome://extensions",
        "about:blank",
        "file:///home/me/notes.txt",
        "ftp://example.com/file",
        "https://example.com/${"x" * 2048}",
        "",
      ]) {
        for (final path in ["page", "links"]) {
          final answer = await send(path, {"url": url});
          expect(answer.status, 422, reason: "$path $url");
          expect(answer.body["error"], "Chenron can't save this address.");
        }
      }
      expect(await urls(), isEmpty);
    });
  });

  group("saving", () {
    const url = "https://example.com/bread";

    test("files the page under its tags and folders", () async {
      final answer = await send("links", {
        "url": url,
        "tags": ["Baking", " baking ", "slow"],
        "folderIds": [recipes, work],
      });

      expect(answer.status, 200);
      expect(titles(answer.body["folders"]), {"Recipes", "Work stuff"});
      expect((await savedLink(url)).tags.map((tag) => tag.name),
          unorderedEquals(["baking", "slow"]));
      expect(await foldersOf(url), {"Recipes", "Work stuff"});
    });

    test("without a folder uses the default one", () async {
      final id = await db.getDefaultFolderId();
      final folder = (await db.getFoldersByIds([id!])).single;

      final answer = await send("links", {"url": url});

      expect(titles(answer.body["folders"]), {folder.title});
      expect(await foldersOf(url), {folder.title});
    });

    test("a page again only adds to it", () async {
      await send("links", {
        "url": url,
        "tags": ["baking"],
        "folderIds": [recipes],
      });

      await send("links", {
        "url": url,
        "tags": ["slow"],
      });
      expect(await foldersOf(url), {"Recipes"},
          reason: "it has a folder, so not in the default one too");

      await send("links", {
        "url": url,
        "folderIds": [work],
      });

      expect(await urls(), [url]);
      expect((await savedLink(url)).tags.map((tag) => tag.name),
          unorderedEquals(["baking", "slow"]));
      expect(await foldersOf(url), {"Recipes", "Work stuff"});
    });

    test("checks new tags, but takes existing ones as they are", () async {
      await db.addTag("C++");
      final wrong = await send("links", {
        "url": url,
        "tags": ["no spaces"],
      });
      expect(wrong.status, 422);
      expect(wrong.body["error"], contains("no spaces"));
      expect(await urls(), isEmpty);

      final right = await send("links", {
        "url": url,
        "tags": ["C++"],
      });
      expect(right.status, 200);
      expect((await savedLink(url)).tags.single.name, "C++");
    });

    test("into a deleted folder saves nothing", () async {
      final answer = await send("links", {
        "url": url,
        "folderIds": [recipes, "gone"],
      });

      expect(answer.status, 422);
      expect(answer.body["error"], "One of these folders no longer exists.");
      expect(await urls(), isEmpty);
    });

    test("archives new links if that is the setting", () async {
      final config = await configDb.getUserConfig();
      Future<void> archive({required bool isOn}) => configDb.updateUserConfig(
            id: config!.data.id,
            defaultArchiveOrg: isOn,
            archiveOrgS3AccessKey: "key",
            archiveOrgS3SecretKey: "secret",
          );
      Future<int> jobs() async =>
          (await db.select(db.backgroundJobs).get()).length;

      await archive(isOn: false);
      await send("links", {"url": url});
      expect(await jobs(), 0);

      await archive(isOn: true);
      await send("links", {"url": url});
      expect(await jobs(), 0, reason: "it was saved before");
      await send("links", {"url": "https://example.com/soup"});
      expect(await jobs(), 1);
    });
  });
}
