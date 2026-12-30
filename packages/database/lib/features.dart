/// Database feature operations (CRUD for all entities).
library;

// Document operations
export "src/features/document/create.dart";
export "src/features/document/read.dart";
export "src/features/document/update.dart";
export "src/features/document/remove.dart";

// Folder operations
export "src/features/folder/create.dart";
export "src/features/folder/read.dart";
export "src/features/folder/update.dart";
export "src/features/folder/remove.dart";
export "src/features/folder/insert.dart";
export "src/features/folder/item_pagination.dart";
export "src/features/folder/item_membership.dart";
export "src/features/folder/counts.dart";

// Viewer operations
export "src/features/viewer/query.dart";

// Link operations
export "src/features/link/create.dart";
export "src/features/link/read.dart";
export "src/features/link/update.dart";
export "src/features/link/remove.dart";
export "src/features/link/archive.dart";

// Tag operations
export "src/features/tag/create.dart";
export "src/features/tag/read.dart";
export "src/features/tag/update.dart";
export "src/features/tag/remove.dart";

// Tag and folder suggestions
export "src/features/suggestion/read.dart";

// User Config operations
export "src/features/user_config/create.dart";
export "src/features/user_config/read.dart";
export "src/features/user_config/update.dart";

// Backup Settings operations
export "src/features/backup_settings/read.dart";
export "src/features/backup_settings/update.dart";

// User Theme operations
export "src/features/user_theme/create.dart";
export "src/features/user_theme/remove.dart";

// Web metadata cache
export "src/features/web_metadata/crud.dart";

// Background jobs (archive queue + metadata fetch logging)
export "src/features/background_jobs/crud.dart";
export "src/features/background_jobs/processor.dart";

// Statistics
export "src/features/statistics/track.dart";
export "src/features/statistics/activity.dart";
export "src/features/statistics/recent_access.dart";
export "src/features/statistics/derived.dart";

// Core utilities that users might need
export "src/core/id.dart" show GlobalIdGenerator;
export "src/core/convert.dart";
export "src/core/payload.dart";
