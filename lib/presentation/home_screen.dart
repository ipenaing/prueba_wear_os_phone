import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_smart_watch/flutter_smart_watch.dart';
import 'package:prueba_wear_os_phone/infrastructure/update_qr_task.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _counter = 0;
  final FlutterWearOsConnectivity _flutterWearOsConnectivity = FlutterSmartWatch().wearOS;
  List<WearOsDevice> _connectedDevices = [];
  bool _isPinAvailable = false;
  String _pin = '1234';

  @override
  void initState() {
    super.initState();
    _flutterWearOsConnectivity.configureWearableAPI();
    unawaited(_refreshDevices());
/*     _flutterWearOsConnectivity.messageReceived().listen((message) {
      print('Message received: ${message.path} with data: ${message.data}');
      if (message.path == '/counter2') {
        String dataString = String.fromCharCodes(message.data);
        print('Data string: $dataString');
        final int? counterValue = int.tryParse(dataString);
        if (counterValue != null) {
          setState(() {
            _counter = counterValue;
          });
        }
        unawaited(syncCounter(_counter+1));
        unawaited(syncQRData());
      }
    }); */


/*     _flutterWearOsConnectivity.messageReceived(
      pathURI: Uri(
        scheme: 'wear',
        host: '*',
        path: '/startSyncQR',
      ),
    ).listen((message) {
      print('Start sync message received: ${message.path} with data: ${message.data}');
      // Handle the message to start syncing data
      unawaited(startPeriodicSync());
    });
    _flutterWearOsConnectivity.messageReceived(
      pathURI: Uri(
        scheme: 'wear',
        host: '*',
        path: '/startAskQR',
      ),
    ).listen((message) {
      print('Start ask QR message received: ${message.path} with data: ${message.data}');
      // Handle the message to start asking for QR code
      if (_isPinAvailable) {
        _flutterWearOsConnectivity.messageReceived(
          pathURI: Uri(
            scheme: 'wear',
            host: '*',
            path: '/pin',
          ),
        ).listen((pinMessage) {
          print('PIN message received: ${pinMessage.path} with data: ${pinMessage.data}');
          String pin = String.fromCharCodes(pinMessage.data);
          print('Received PIN: $pin');
          // Here you can handle the received PIN as needed
          unawaited(sendPinIsCorrect(pin));
        });
      }
      unawaited(sendPinAvailability(_isPinAvailable));
    }); */
  }

  Future<void> sendPinAvailability(bool available) async {
    print('Sending PIN availability: $available');
    await _flutterWearOsConnectivity.sendMessage(
      Uint8List.fromList([available ? 1 : 0]),
      deviceId: _connectedDevices.first.id,
      path: '/pinAvailable',
      priority: MessagePriority.high
    );
  }

  Future<void> createRandomPin() async {
    setState(() {
      _pin = Random().nextInt(10000).toString().padLeft(4, '0');
    });
  }

  Future<void> sendPinIsCorrect(String pin) async {
    bool isCorrect = pin == _pin;
    print('Sending PIN is correct: $isCorrect for PIN: $pin');
    await _flutterWearOsConnectivity.sendMessage(
      Uint8List.fromList([isCorrect ? 1 : 0]),
      deviceId: _connectedDevices.first.id,
      path: '/pinIsCorrect',
      priority: MessagePriority.high,
    );
  }

  Future<void> startPeriodicSync() async {
    print('Starting periodic sync');
    Timer.periodic(const Duration(seconds: 2), (timer) async {
      if (!mounted || _counter >= 10) {
        timer.cancel();
        setState(() {
          _counter = 0;
        });
      } else {
        setState(() {
          _counter++;
        });
        await syncQRData();
      }
    });
  }

  Future<void> _refreshDevices() async {
    final devices = await _flutterWearOsConnectivity.getConnectedDevices();
    setState(() {
      _connectedDevices = devices;
    });
  }

  Future<void> syncCounter(int value) async {
    print('Syncing counter to connected device');
    DataItem? dataItem = await _flutterWearOsConnectivity.syncData(
      path: '/counter',
      data: {'counter': value},
      isUrgent: true,
    );
    print('Data item synced: ${dataItem?.mapData}');
  }

  Future<void> syncQRData() async {
    print('Syncing QR data to connected device');
    final ByteData bytes = await rootBundle.load('assets/qr/qr${_counter % 3 + 1}.jpg');
    final Uint8List list = bytes.buffer.asUint8List();
    DataItem? dataItem = await _flutterWearOsConnectivity.syncData(
      path: '/qr',
      data: {
        'message': 'QR Image',
        'imagePath': 'assets/qr/qr${_counter % 3 + 1}.jpg',
        'counter': ++_counter,
        'qr': list,
      },
      isUrgent: true,
    );
    print('Data item synced: ${dataItem?.mapData}');
  }

  void _incrementCounter() {
    setState(() {
      // This call to setState tells the Flutter framework that something has
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
      // called again, and so nothing would appear to happen.
      _counter++;
    });
    unawaited(syncCounter(_counter));
    unawaited(syncQRData());
  }

  Future<void> _requestPermissions() async {
  // Android 13+, you need to allow notification permission to display foreground service notification.
  //
  // iOS: If you need notification, ask for permission.
  final NotificationPermission notificationPermission =
      await FlutterForegroundTask.checkNotificationPermission();
  if (notificationPermission != NotificationPermission.granted) {
    await FlutterForegroundTask.requestNotificationPermission();
  }

  if (Platform.isAndroid) {
    // Android 12+, there are restrictions on starting a foreground service.
    //
    // To restart the service on device reboot or unexpected problem, you need to allow below permission.
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      // This function requires `android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission.
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    // Use this utility only if you provide services that require long-term survival,
    // such as exact alarm service, healthcare service, or Bluetooth communication.
    //
    // This utility requires the "android.permission.SCHEDULE_EXACT_ALARM" permission.
    // Using this permission may make app distribution difficult due to Google policy.
/*     if (!await FlutterForegroundTask.canScheduleExactAlarms) {
      // When you call this function, will be gone to the settings page. 
      // So you need to explain to the user why set it.
      await FlutterForegroundTask.openAlarmsAndRemindersSettings();
    } */
  }
}

  Future<void> startIsolate() async {
    print('Starting foreground service');
    final saved = await FlutterForegroundTask.saveData(key: 'idDevice', value: _connectedDevices.isNotEmpty ? _connectedDevices.first.id : '');
    print('Saved device ID: ${_connectedDevices.isNotEmpty ? _connectedDevices.first.id : ''}, connected devices: ${_connectedDevices.length}, save result: $saved');
    final isPinAvailableSaved = await FlutterForegroundTask.saveData(key: 'isPinAvailable', value: _isPinAvailable);
    print('Saved isPinAvailable: $_isPinAvailable, save result: $isPinAvailableSaved');
    final pinSaved = await FlutterForegroundTask.saveData(key: 'pin', value: _pin);
    print('Saved PIN: $_pin, save result: $pinSaved');
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'my_foreground_channel_id',
        channelName: 'Foreground Notification',
        channelDescription: 'This notification appears when the foreground service is running.',
        channelImportance: NotificationChannelImportance.HIGH,
        priority: NotificationPriority.HIGH,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.once(),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    print('Foreground service initialized');
    if ((await FlutterForegroundTask.isRunningService)) {
      print('Foreground service is already running');
      await FlutterForegroundTask.stopService();
    }
    await FlutterForegroundTask.startService(
      notificationTitle: 'Foreground Service is running',
      notificationText: 'Tap to return to the app',
      callback: startForegroundService,
    );
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          // Column is also a layout widget. It takes a list of children and
          // arranges them vertically. By default, it sizes itself to fit its
          // children horizontally, and tries to be as tall as its parent.
          //
          // Column has various properties to control how it sizes itself and
          // how it positions its children. Here we use mainAxisAlignment to
          // center the children vertically; the main axis here is the vertical
          // axis because Columns are vertical (the cross axis would be
          // horizontal).
          //
          // TRY THIS: Invoke "debug painting" (choose the "Toggle Debug Paint"
          // action in the IDE, or press "p" in the console), to see the
          // wireframe for each widget.
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            FilledButton(
              onPressed: () async {
                await _requestPermissions();
                await startIsolate();
              },
              child: const Text('Start Isolate'),
            ),
            const Text(
              'Number of connected Wear OS devices:',
            ),
            Text(
              '${_connectedDevices.length}',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Is PIN available: '),
                Switch(
                  value: _isPinAvailable,
                  onChanged: (value) async {
                    setState(() {
                      _isPinAvailable = value;
                    });
                    value ? await createRandomPin() : null;
                    if (await FlutterForegroundTask.isRunningService) {
                      // If the service is running, we can send the updated PIN to the isolate
                      FlutterForegroundTask.sendDataToTask(
                        {
                          'isPinAvailable': _isPinAvailable,
                          'pin': _pin,
                        }
                      );
                    }
                  },
                ),
              ],
            ),
            _isPinAvailable ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('PIN: '),
                Text(
                  _pin,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ) : Container(),
            const Text(
              'You have pushed the button this many times:',
            ),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Image.asset('assets/qr/qr${_counter % 3 + 1}.jpg'),
          ],
        ),
      ),
    );
  }
}

@pragma('vm:entry-point')
void startForegroundService() {
  final FlutterWearOsConnectivity _flutterWearOsConnectivity = FlutterSmartWatch().wearOS;
  WidgetsFlutterBinding.ensureInitialized();
  print('Starting foreground service task handler');
  FlutterForegroundTask.setTaskHandler(UpdateQrTask());
}
