import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mcp_server/mcp_server.dart';

import 'serve_bundle.dart';

/// mixer_server — the dough mixer of a bakery.
///
/// Someone hits the emergency stop because a hand or a sleeve is in the bowl;
/// a moment later someone else twists the button back out. If that restarts
/// the machine, the button has made things worse. So the mixer's controller
/// itself stays stopped when the button is released. It runs again only
/// after a reset and then a start, each a separate act; it refuses a reset
/// while the button is still pressed, and every refusal says which step is
/// missing. The screen asks and shows the controller's own answers. The
/// controller is `../mixer/mixer`, a C stand-in — there is no hardware. The
/// press and release buttons stand in for the emergency-stop button,
/// labelled so.
void main(List<String> args) async {
  // Relative paths below are the server folder's, wherever the server is started from.
  Directory.current = File.fromUri(Platform.script).parent.parent;
  const config = McpServerConfig(
    name: 'Estop Reset',
    version: '1.0.0',
    capabilities: ServerCapabilities(
      tools: ToolsCapability(listChanged: true),
      resources: ResourcesCapability(listChanged: true, subscribe: true),
    ),
  );
  final server = McpServer.createServer(config);
  final mixer = MixerServer(server)..register();
  registerBundleUi(server, '../estop_reset.mbd');
  final transport = McpServer.createStdioTransport().get();
  server.connect(transport);
  await mixer.start('../mixer/mixer');
  // A stdio server lives as long as its client: when the client closes
  // the connection, the process ends with it.
  await transport.onClose;
  exit(0);
}

class MixerServer {
  MixerServer(this.server);

  final Server server;

  static const _uri = 'bakery://floor/mixer-2';

  late Process _proc;
  String? _state;

  /// Times the mixer was seen running straight after an emergency-stop report, with no stopped report between.
  var _unreset = 0;
  final _log = <String>[];

  Future<void> start(String path) async {
    _proc = await Process.start(path, const []);
    _proc.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      final m = jsonDecode(line) as Map;
      if (m.containsKey('event')) {
        _log.add('controller: ${m['event']}');
      } else {
        final was = _state;
        _state = m['state'] as String;
        if (_state == 'running' && (was ?? '').startsWith('estop')) _unreset++;
      }
      server.notifyResourceUpdated(_uri);
    });
  }

  String get _status => switch (_state) {
        null => 'waiting for the controller',
        'stopped' => 'mixer stopped · ready',
        'running' => 'MIXER RUNNING',
        'estop_held' => 'EMERGENCY STOP · button pressed',
        _ => 'EMERGENCY STOP · reset needed',
      };

  Map<String, Object> state() => {
        'status': _status,
        'alert': (_state ?? '').startsWith('estop'),
        'unreset': 'restarts without a reset: $_unreset',
        'log': [for (final l in _log.length > 8 ? _log.sublist(_log.length - 8) : _log) {'line': l}],
        'source': 'C stand-in mixer controller, motor and emergency-stop button, no hardware',
      };

  void register() {
    server.addResource(
      uri: _uri,
      name: 'Mixer 2',
      description: 'The mixer, its emergency stop and the controller log',
      mimeType: 'application/json',
      handler: (uri, params) async => ReadResourceResult(contents: [
        ResourceContentInfo(uri: _uri, mimeType: 'application/json', text: jsonEncode(state())),
      ]),
    );
    void tool(String name, String description, String line) {
      server.addTool(
        name: name,
        description: description,
        inputSchema: const {'type': 'object', 'properties': {}},
        handler: (args) async {
          if (line.isNotEmpty) _proc.stdin.writeln(line);
          return CallToolResult(content: [TextContent(text: jsonEncode(state()))]);
        },
      );
    }

    tool('mx.state', 'The mixer, as the resource shows it', '');
    tool('mx.start', 'Ask the controller to start the mixer', 'start');
    tool('mx.stop', 'Ask the controller to stop the mixer', 'stop');
    tool('mx.reset', 'Ask the controller to reset after an emergency stop', 'reset');
    tool('mx.press', 'Stand-in: the emergency-stop button is pressed', 'press');
    tool('mx.release', 'Stand-in: the emergency-stop button is twisted back out', 'release');
  }
}
