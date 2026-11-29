import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/recent_activity_item.dart';

class RecentActivityService {
  static const String _storageKey = 'hub_recent_activity_list_v2';
  static const int _maxItems = 50;
  static const int _minKeepItems = 20; // Always keep the last 10 to 20 recents
  static const int _maxRetentionDays = 20; // Auto-prune entries older than 20 days
  static const Set<String> _legacyFakeIds = {'recent_1', 'recent_2', 'recent_3'};

  static Future<T> _synchronized<T>(Future<T> Function() fn) async {
    final prev = _opQueue;
    final completer = Completer<void>();
    _opQueue = completer.future;
    await prev;
    try {
      return await fn();
    } finally {
      completer.complete();
    }
  }

  static Future<void> _opQueue = Future.value();

  static Future<List<RecentActivityItem>> getActivities({bool runAutoPrune = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    List<RecentActivityItem> items = [];

    if (raw != null) {
      try {
        final List decoded = jsonDecode(raw);
        items = decoded.map((e) => RecentActivityItem.fromMap(e)).toList();
      } catch (_) {
        items = [];
      }
    } else {
      return [];
    }

    if (runAutoPrune) {
      return autoPruneAndClean(items: items, checkExistence: true);
    }
    return items;
  }

  /// Automatically prunes entries older than 20 days while strictly preserving
  /// the most recent 10 to 20 entries, ensuring long-term data consistency.
  static Future<List<RecentActivityItem>> autoPruneAndClean({
    List<RecentActivityItem>? items,
    bool checkExistence = false,
    bool alwaysSave = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final list = items ?? await getActivities(runAutoPrune: false);
    final now = DateTime.now();

    // Sort newest first
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final List<RecentActivityItem> cleanList = [];

    for (int i = 0; i < list.length; i++) {
      final item = list[i];

      // Remove legacy hardcoded dummy items
      if (_legacyFakeIds.contains(item.id)) continue;

      // Consistency check: if targetPath was deleted on disk, omit it
      if (checkExistence && item.targetPath != null) {
        if (item.type == 'folder') {
          if (!Directory(item.targetPath!).existsSync()) continue;
        } else if (item.type == 'document') {
          if (!File(item.targetPath!).existsSync()) continue;
        }
      }

      // Retention rule:
      // Always retain the first 10-20 most recent entries unconditionally
      if (cleanList.length < _minKeepItems) {
        cleanList.add(item);
      } else {
        // For entries beyond the top 20, prune if older than 20 days
        final ageDays = now.difference(item.timestamp).inDays;
        if (ageDays <= _maxRetentionDays) {
          cleanList.add(item);
        }
      }
    }

    final trimmed = cleanList.take(_maxItems).toList();
    if (alwaysSave || trimmed.length != list.length) {
      await _save(prefs, trimmed);
    }
    return trimmed;
  }

  static Future<void> recordActivity({
    required String title,
    required String subtitle,
    required String type,
    String? targetPath,
  }) {
    return _synchronized(() async {
      final list = await getActivities(runAutoPrune: false);

      // Remove duplicates: match by targetPath when available, else by title+type
      list.removeWhere((item) {
        if (targetPath != null && item.targetPath != null) {
          return item.targetPath!.toLowerCase() == targetPath.toLowerCase();
        }
        return item.type == type && item.title.toLowerCase() == title.toLowerCase();
      });

      // Insert at front
      list.insert(
        0,
        RecentActivityItem(
          id: 'act_${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          subtitle: subtitle,
          type: type,
          timestamp: DateTime.now(),
          targetPath: targetPath,
        ),
      );

      // Auto-prune with retention guarantees and always persist
      await autoPruneAndClean(items: list, alwaysSave: true);
    });
  }

  static Future<void> clearAll() {
    return _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    });
  }

  static Future<void> removeActivity({String? targetPath, String? title}) {
    return _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final list = await getActivities(runAutoPrune: false);
      list.removeWhere((item) {
        if (targetPath != null &&
            item.targetPath != null &&
            item.targetPath!.toLowerCase() == targetPath.toLowerCase()) {
          return true;
        }
        if (targetPath == null &&
            title != null &&
            item.title.toLowerCase() == title.toLowerCase()) {
          return true;
        }
        return false;
      });
      await _save(prefs, list);
    });
  }

  static Future<void> removeActivities({List<String>? titles, List<String>? paths}) {
    return _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final list = await getActivities(runAutoPrune: false);
      final titleSet = titles?.map((e) => e.toLowerCase()).toSet() ?? {};
      final pathSet = paths?.map((e) => e.toLowerCase()).toSet() ?? {};

      list.removeWhere((item) {
        if (item.targetPath != null && pathSet.contains(item.targetPath!.toLowerCase())) {
          return true;
        }
        if (item.targetPath == null && titleSet.contains(item.title.toLowerCase())) {
          return true;
        }
        return false;
      });
      await _save(prefs, list);
    });
  }

  static Future<void> _save(
    SharedPreferences prefs,
    List<RecentActivityItem> items,
  ) async {
    final encoded = jsonEncode(items.map((e) => e.toMap()).toList());
    await prefs.setString(_storageKey, encoded);
  }
}
