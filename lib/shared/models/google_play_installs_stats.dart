/// Счётчик установок Google Play (`get_google_play_installs_stats` / `app_settings`).
class GooglePlayInstallsStats {
  const GooglePlayInstallsStats({
    this.count,
    this.syncedAt,
  });

  final int? count;
  final DateTime? syncedAt;

  static const empty = GooglePlayInstallsStats();

  factory GooglePlayInstallsStats.fromJson(Map<String, dynamic> json) {
    final countRaw = json['count'];
    int? count;
    if (countRaw is num) {
      count = countRaw.toInt();
    } else if (countRaw != null) {
      count = int.tryParse(countRaw.toString());
    }

    DateTime? syncedAt;
    final syncedRaw = json['synced_at'];
    if (syncedRaw != null) {
      syncedAt = DateTime.tryParse(syncedRaw.toString())?.toUtc();
    }

    return GooglePlayInstallsStats(count: count, syncedAt: syncedAt);
  }
}