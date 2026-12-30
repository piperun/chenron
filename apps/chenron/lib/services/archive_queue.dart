import "package:app_logger/app_logger.dart";
import "package:chenron/features/settings/state/archive_settings.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:web_archiver/web_archiver.dart";

/// Sends the queued links to archive.org, one after the other.
class ArchiveQueue {
  final AppDatabase _appDb;
  final ConfigDatabase _configDb;
  final ArchiveOrgClientFactory _clientFactory;
  final Duration _delayBetweenJobs;

  bool _isRunning = false;
  bool _runAgain = false;

  ArchiveQueue({
    required AppDatabase appDb,
    required ConfigDatabase configDb,
    ArchiveOrgClientFactory clientFactory = defaultArchiveOrgClientFactory,
    Duration delayBetweenJobs = const Duration(seconds: 2),
  })  : _appDb = appDb,
        _configDb = configDb,
        _clientFactory = clientFactory,
        _delayBetweenJobs = delayBetweenJobs;

  /// Runs until the queue is empty. Links stay queued while there are no keys.
  ///
  /// The keys are read on every run, so new ones work without a restart.
  Future<void> process() async {
    _runAgain = true;
    if (_isRunning) return;
    _isRunning = true;
    try {
      while (_runAgain) {
        _runAgain = false;
        await _drain();
      }
    } catch (e, s) {
      loggerGlobal.warning("ArchiveQueue", "Processing failed: $e", e, s);
    } finally {
      _isRunning = false;
    }
  }

  Future<void> _drain() async {
    final config = await _configDb.getUserConfig();
    if (config == null) return;
    final settings = ArchiveSettings.fromUserConfig(config.data);
    if (!settings.hasArchiveOrgKeys) return;
    await ArchiveQueueProcessor(
      database: _appDb,
      archiveOrgClientFactory: _clientFactory,
      accessKey: settings.archiveOrgS3AccessKey!,
      secretKey: settings.archiveOrgS3SecretKey!,
      delayBetweenJobs: _delayBetweenJobs,
    ).processAll();
  }
}
