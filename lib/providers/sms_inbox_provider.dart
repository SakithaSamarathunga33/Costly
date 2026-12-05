import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sms_item.dart';
import '../services/sms_inbox_service.dart';
import '../utils/friendly_error.dart';
import '../utils/sms_parser.dart';

/// One message from the phone's SMS inbox, as the native reader returns it.
class RawSms {
  const RawSms(this.sender, this.body, this.date);
  final String sender;
  final String body;
  final DateTime date;
}

typedef SmsReader = Future<List<RawSms>> Function(DateTime since);

/// Only the GitHub APK asks for READ_SMS; the Play build has no such
/// permission (see the `github` / `play` flavours in build.gradle.kts).
bool get smsReadingSupported =>
    defaultTargetPlatform == TargetPlatform.android && appFlavor == 'github';

const _channel = MethodChannel('costly/sms');

/// The native side drops every sender not in [kSmsSenderPrefixes], so other
/// messages (people, OTPs from apps, promotions) never reach Dart.
Future<List<RawSms>> _readFromPhone(DateTime since) async {
  final rows =
      await _channel.invokeListMethod<Map<Object?, Object?>>('readSince', {
            'since': since.millisecondsSinceEpoch,
            'prefixes': kSmsSenderPrefixes,
          }) ??
          const [];
  return [
    for (final r in rows)
      if (r['date'] case final num date)
        RawSms('${r['sender']}', '${r['body']}',
            DateTime.fromMillisecondsSinceEpoch(date.toInt())),
  ];
}

Future<bool> _askPermission() async =>
    await _channel.invokeMethod<bool>('requestPermission') ?? false;

/// The opt-in "From SMS" inbox: reads bank alerts when the app opens, keeps
/// what they parse to, and lets the user add or ignore each one. Nothing is
/// ever added to the books without the user's tap.
class SmsInboxProvider extends ChangeNotifier {
  SmsInboxProvider({
    bool? supported,
    SmsReader? reader,
    Future<bool> Function()? requestPermission,
    SmsInboxService? service,
  })  : supported = supported ?? smsReadingSupported,
        _read = reader ?? _readFromPhone,
        _requestPermission = requestPermission ?? _askPermission,
        _service = service ?? SmsInboxService();

  static const _enabledKey = 'sms_enabled';
  static const _scannedKey = 'sms_scanned_until';
  static const firstLookBack = Duration(days: 30);

  final bool supported;
  final SmsReader _read;
  final Future<bool> Function() _requestPermission;
  final SmsInboxService _service;

  bool _enabled = false;
  bool get enabled => supported && _enabled;

  /// True while Android's permission prompt is open; the switch waits.
  bool _requesting = false;
  bool get requesting => _requesting;

  List<SmsItem> _items = const [];
  List<SmsItem> get pending =>
      _items.where((i) => i.status == SmsStatus.pending).toList();

  String? _error;
  String? get error => _error;

  bool _scanning = false;

  /// Bumped by [clear] and [disable], so a scan that started before them does
  /// not write its results afterwards.
  int _generation = 0;
  AppLifecycleListener? _lifecycle;

  /// Loads the inbox and scans now and each time the app comes back to the
  /// front, so new alerts show up without a background service.
  Future<void> start() async {
    if (!supported) return;
    _lifecycle ??= AppLifecycleListener(onResume: scan);
    try {
      await load();
    } on Exception catch (e) {
      _fail(e);
      return;
    }
    await scan();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;
    await _reload();
  }

  /// Asks for the SMS permission and, when granted, turns reading on and
  /// scans. False when the user refuses or the build cannot read SMS.
  Future<bool> enable() async {
    if (!supported || _requesting) return false;
    _requesting = true;
    notifyListeners();
    try {
      if (!await _requestPermission()) return false;
    } finally {
      _requesting = false;
      notifyListeners();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    _enabled = true;
    _error = null;
    notifyListeners();
    await scan();
    return true;
  }

  Future<void> disable() async {
    _generation++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    _enabled = false;
    notifyListeners();
  }

  /// Reads bank SMS that arrived since the last scan (30 days back the
  /// first time) and files new ones as pending.
  Future<void> scan() async {
    if (!enabled || _scanning) return;
    _scanning = true;
    final generation = _generation;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final last = prefs.getInt(_scannedKey);
      final since = last != null
          ? DateTime.fromMillisecondsSinceEpoch(last)
          : now.subtract(firstLookBack);
      final messages = await _read(since);
      if (generation != _generation || !enabled) return;
      final found = <SmsItem>[];
      var newest = since;
      for (final m in messages) {
        // A future-dated SMS (a phone clock change) must not push the mark
        // ahead and hide the alerts that arrive before that time.
        if (m.date.isAfter(newest) && !m.date.isAfter(now)) newest = m.date;
        final t = parseBankSms(m.sender, m.body, m.date);
        if (t != null) {
          found.add(SmsItem.fromParsed(m.sender, m.body, m.date, t));
        }
      }
      await _service.addNew(found);
      await prefs.setInt(_scannedKey, newest.millisecondsSinceEpoch);
      _error = null;
      await _reload();
    } on PlatformException catch (e) {
      // Permission revoked in Settings: switch off rather than fail on
      // every resume; the user can turn it back on.
      if (e.code == 'denied') {
        await disable();
        _error = 'SMS access was turned off in Android settings';
        notifyListeners();
      } else {
        _fail(e);
      }
    } on Exception catch (e) {
      _fail(e);
    } finally {
      _scanning = false;
    }
  }

  void _fail(Exception e) {
    _error = friendlyError(e, "Couldn't read your bank SMS");
    notifyListeners();
  }

  Future<void> markAdded(String id) => _setStatus(id, SmsStatus.added);
  Future<void> ignore(String id) => _setStatus(id, SmsStatus.ignored);
  Future<void> restore(String id) => _setStatus(id, SmsStatus.pending);

  Future<void> _setStatus(String id, SmsStatus status) async {
    await _service.setStatus(id, status);
    await _reload();
  }

  static String _walletKey(SmsItem i) =>
      'sms_wallet_${i.bank}_${i.account ?? ''}';

  /// The wallet last used for this item's bank account, if any.
  Future<String?> walletFor(SmsItem item) async =>
      (await SharedPreferences.getInstance()).getString(_walletKey(item));

  Future<void> rememberWallet(SmsItem item, String? walletId) async {
    final prefs = await SharedPreferences.getInstance();
    if (walletId == null) {
      await prefs.remove(_walletKey(item));
    } else {
      await prefs.setString(_walletKey(item), walletId);
    }
  }

  Future<void> _reload() async {
    final all = await _service.getAll();
    all.sort((a, b) => b.date.compareTo(a.date));
    _items = all;
    notifyListeners();
  }

  /// After an erase or restore the store has been replaced; forget it.
  void clear() {
    _generation++;
    _items = const [];
    _error = null;
    notifyListeners();
  }
}
