import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../data/services/log_service.dart';

import 'server_discovery_types.dart';

class ServerDiscoveryService {
  static const _discoveryPort = 7359;
  static const _embyMessage = 'who is EmbyServer?';
  static const _listenDuration = Duration(milliseconds: 2500);
  static const _rebroadcastInterval = Duration(milliseconds: 800);

  Stream<DiscoveredServer> discoverLocalServers() async* {
    final controller = StreamController<DiscoveredServer>();
    final seen = <String>{};
    RawDatagramSocket? socket;
    Timer? rebroadcastTimer;
    Timer? stopTimer;

    void emit(DiscoveredServer server) {
      if (controller.isClosed || !seen.add(server.id)) return;
      controller.add(server);
    }

    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      final broadcastAddresses = await _getBroadcastAddresses();
      final embyData = utf8.encode(_embyMessage);

      void sendBroadcasts() {
        for (final addr in broadcastAddresses) {
          try {
            socket!.send(embyData, addr, _discoveryPort);
          } catch (_) {}
        }
      }

      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket!.receive();
        if (datagram == null) return;
        final server = _parseResponse(utf8.decode(datagram.data));
        if (server == null) return;
        emit(server);
      });

      sendBroadcasts();
      rebroadcastTimer = Timer.periodic(_rebroadcastInterval, (_) {
        sendBroadcasts();
      });
      stopTimer = Timer(_listenDuration, () {
        if (!controller.isClosed) controller.close();
      });

      yield* controller.stream;
    } catch (error) {
      // Swallowing this leaves an empty list that reads exactly like a
      // network with no servers on it.
      if (GetIt.instance.isRegistered<LogService>()) {
        GetIt.instance<LogService>().network(
          'Local server discovery failed',
          level: LogLevel.error,
          error: error,
        );
      }
    } finally {
      rebroadcastTimer?.cancel();
      stopTimer?.cancel();
      socket?.close();
      if (!controller.isClosed) await controller.close();
    }
  }

  DiscoveredServer? _parseResponse(String response) {
    try {
      final data = jsonDecode(response) as Map<String, dynamic>;
      final address = data['Address'] as String?;
      final id = data['Id']?.toString();
      if (address == null || id == null) return null;

      return DiscoveredServer(
        id: id,
        name: data['Name'] as String? ?? id,
        address: address,
        serverType: ServerType.emby,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<InternetAddress>> _getBroadcastAddresses() async {
    final addresses = <InternetAddress>[InternetAddress('255.255.255.255')];
    try {
      final interfaces = await NetworkInterface.list();
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (addr.type == InternetAddressType.IPv4) {
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              final broadcast = '${parts[0]}.${parts[1]}.${parts[2]}.255';
              final broadcastAddr = InternetAddress(broadcast);
              if (!addresses.any((a) => a.address == broadcastAddr.address)) {
                addresses.add(broadcastAddr);
              }
            }
          }
        }
      }
    } catch (_) {}
    return addresses;
  }
}
