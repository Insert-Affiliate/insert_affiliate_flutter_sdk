import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:insert_affiliate_flutter_sdk/insert_affiliate_flutter_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

const clickId = '11111111-2222-4333-8444-555555555555';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> matchRequests;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    matchRequests = [];
  });

  void putOnClipboard(String? text) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' && text != null ? {'text': text} : null,
    );
  }

  // Runs on the test machine, where the iOS start-up branch doesn't, so the
  // method that branch calls is called directly.
  Future<void> sendClipboardId({bool matchFound = true}) {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/appDeepLinkEvents')) {
        matchRequests.add(request);
        return http.Response(jsonEncode({'matchFound': matchFound, 'matched_affiliate_shortCode': 'JACK10'}), 201);
      }
      return http.Response('{}', 200);
    });
    return http.runWithClient(() async {
      final sdk = InsertAffiliateFlutterSDK(companyCode: 'acme', insertLinksClipboardOnly: true);
      await sdk.sendClipboardIdToBackend();
    }, () => client);
  }

  test('sends only the clipboard ID and stores the matched affiliate', () async {
    putOnClipboard(' $clickId ');

    await sendClipboardId();

    expect(matchRequests.map((request) => jsonDecode(request.body)), [{'clipboardID': clickId}]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('referring_link'), startsWith('JACK10'));
    expect(prefs.getBool('system_info_sent'), isTrue);
  });

  for (final text in [null, 'a shopping list']) {
    test('sends nothing when the clipboard holds ${text ?? 'nothing'}, and does not ask again', () async {
      putOnClipboard(text);

      await sendClipboardId();

      expect(matchRequests, isEmpty);
      expect((await SharedPreferences.getInstance()).getBool('system_info_sent'), isTrue);
    });
  }
}
