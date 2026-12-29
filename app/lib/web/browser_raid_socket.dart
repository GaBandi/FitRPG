import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart';

import '../features/raid/raid_link.dart';

/// WebSocket des Browsers.
class BrowserRaidSocket implements RaidSocket {
  BrowserRaidSocket(Uri address) : _socket = WebSocket('$address') {
    _socket
      ..onmessage = ((MessageEvent e) {
        if (e.data case final data? when data.isA<JSString>()) {
          _messages.add((data as JSString).toDart);
        }
      }).toJS
      ..onclose = ((CloseEvent e) {
        if (!_closed.isCompleted) _closed.complete(e.code);
      }).toJS;
  }

  final WebSocket _socket;
  final _messages = StreamController<String>();
  final _closed = Completer<int>();

  @override
  Stream<String> get messages => _messages.stream;
  @override
  Future<int> get closed => _closed.future;

  @override
  void send(String text) {
    if (_socket.readyState == WebSocket.OPEN) _socket.send(text.toJS);
  }

  @override
  void close() => _socket.close();
}
