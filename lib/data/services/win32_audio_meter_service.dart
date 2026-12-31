import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

// ── Win32 winmm.dll Structs ──────────────────────────────────────────────────

final class _WaveFormatEx extends Struct {
  @Uint16()
  external int wFormatTag;
  @Uint16()
  external int nChannels;
  @Uint32()
  external int nSamplesPerSec;
  @Uint32()
  external int nAvgBytesPerSec;
  @Uint16()
  external int nBlockAlign;
  @Uint16()
  external int wBitsPerSample;
  @Uint16()
  external int cbSize;
}

/// Exact 48-byte Windows x64 WAVEHDR layout.
final class _WaveHdr extends Struct {
  external Pointer<Uint8> lpData;
  @Uint32()
  external int dwBufferLength;
  @Uint32()
  external int dwBytesRecorded;
  @IntPtr()
  external int dwUser;
  @Uint32()
  external int dwFlags;
  @Uint32()
  external int dwLoops;
  external Pointer<Void> lpNext;
  @IntPtr()
  external int reserved;
}

final class _WaveInCapsW extends Struct {
  @Uint16()
  external int wMid;
  @Uint16()
  external int wPid;
  @Uint32()
  external int vDriverVersion;
  @Array<Uint16>(32)
  external Array<Uint16> szPname;
  @Uint32()
  external int dwFormats;
  @Uint16()
  external int wChannels;
  @Uint16()
  external int wReserved1;
}

// ── Win32 winmm.dll Typedefs ─────────────────────────────────────────────────

typedef _WaveInGetNumDevsNative = Uint32 Function();
typedef _WaveInGetNumDevsDart = int Function();

typedef _WaveInGetDevCapsWNative = Uint32 Function(
  IntPtr uDeviceID,
  Pointer<_WaveInCapsW> pwic,
  Uint32 cbwic,
);
typedef _WaveInGetDevCapsWDart = int Function(
  int uDeviceID,
  Pointer<_WaveInCapsW> pwic,
  int cbwic,
);

typedef _WaveInOpenNative = Uint32 Function(
  Pointer<IntPtr> phwi,
  Uint32 uDeviceID,
  Pointer<_WaveFormatEx> pwfx,
  IntPtr dwCallback,
  IntPtr dwInstance,
  Uint32 fdwOpen,
);
typedef _WaveInOpenDart = int Function(
  Pointer<IntPtr> phwi,
  int uDeviceID,
  Pointer<_WaveFormatEx> pwfx,
  int dwCallback,
  int dwInstance,
  int fdwOpen,
);

typedef _WaveInHeaderOpNative = Uint32 Function(
  IntPtr hwi,
  Pointer<_WaveHdr> pwh,
  Uint32 cbwh,
);
typedef _WaveInHeaderOpDart = int Function(
  int hwi,
  Pointer<_WaveHdr> pwh,
  int cbwh,
);

typedef _WaveInHandleOpNative = Uint32 Function(IntPtr hwi);
typedef _WaveInHandleOpDart = int Function(int hwi);

/// Snapshot of real-time live audio telemetry sampled from Windows audio hardware.
class LiveAudioLevels {
  const LiveAudioLevels({
    required this.micLevel,
    required this.micDb,
    required this.micActive,
    required this.sysLevel,
    required this.sysDb,
    required this.sysActive,
    this.micBands = const [0, 0, 0, 0, 0, 0],
    this.sysBands = const [0, 0, 0, 0, 0, 0],
  });

  static const LiveAudioLevels silent = LiveAudioLevels(
    micLevel: 0.0,
    micDb: -60,
    micActive: false,
    sysLevel: 0.0,
    sysDb: -60,
    sysActive: false,
  );

  /// Normalized visual meter level in `[0.0, 1.0]` derived from live PCM RMS/peak.
  final double micLevel;

  /// Real-time dBFS reading in `[-60, 0]`.
  final int micDb;

  /// Whether the microphone stream is open and actively receiving PCM buffers.
  final bool micActive;

  /// Normalized visual meter level in `[0.0, 1.0]` for system audio (Stereo Mix / loopback).
  final double sysLevel;

  /// Real-time dBFS reading in `[-60, 0]` for system audio.
  final int sysDb;

  /// Whether the system audio capture stream is open and actively receiving PCM buffers.
  final bool sysActive;

  /// 6 mini-spectrum/waveform bar heights in `[0.0, 1.0]` for responsive visualizer UI.
  final List<double> micBands;
  final List<double> sysBands;
}

/// Real-time Windows audio input meter powered by `winmm.dll` (`waveInOpen`
/// with `CALLBACK_NULL` polling in a dedicated background [Isolate]).
///
/// Zero third-party C++ DLLs, zero cross-thread native callbacks, and zero UI
/// thread blocking: computes genuine live PCM RMS, dBFS, and 6-band energy from
/// the laptop's microphone and Stereo Mix / loopback device every ~50 ms.
class Win32AudioMeterService {
  Win32AudioMeterService({this.enableNativeMeter = true});

  final bool enableNativeMeter;

  Isolate? _isolate;
  ReceivePort? _receivePort;
  StreamSubscription<dynamic>? _portSub;
  SendPort? _controlPort;
  final StreamController<LiveAudioLevels> _levelsController =
      StreamController<LiveAudioLevels>.broadcast();

  LiveAudioLevels _latest = LiveAudioLevels.silent;
  bool _running = false;
  String? _currentMicName;
  String? _currentSysName;

  Stream<LiveAudioLevels> get levelsStream => _levelsController.stream;
  LiveAudioLevels get latest => _latest;
  bool get isRunning => _running;

  /// Starts (or restarts with updated devices) real-time hardware audio metering
  /// in a background isolate.
  Future<void> start({
    String? micDeviceName,
    String? sysDeviceName,
  }) async {
    if (!enableNativeMeter || !Platform.isWindows) return;

    if (_running &&
        _currentMicName == micDeviceName &&
        _currentSysName == sysDeviceName) {
      return;
    }

    await stop();
    _currentMicName = micDeviceName;
    _currentSysName = sysDeviceName;

    final receivePort = ReceivePort();
    _receivePort = receivePort;

    final completer = Completer<void>();
    _portSub = receivePort.listen((dynamic message) {
      if (message is SendPort) {
        _controlPort = message;
        if (!completer.isCompleted) completer.complete();
        return;
      }
      if (message is List && message.length >= 8) {
        final levels = LiveAudioLevels(
          micLevel: (message[0] as num).toDouble(),
          micDb: (message[1] as num).toInt(),
          micActive: message[2] as bool,
          sysLevel: (message[3] as num).toDouble(),
          sysDb: (message[4] as num).toInt(),
          sysActive: message[5] as bool,
          micBands: (message[6] as List).cast<num>().map((e) => e.toDouble()).toList(),
          sysBands: (message[7] as List).cast<num>().map((e) => e.toDouble()).toList(),
        );
        _latest = levels;
        if (!_levelsController.isClosed) {
          _levelsController.add(levels);
        }
      }
    });

    try {
      _isolate = await Isolate.spawn(
        _meterIsolateEntry,
        <Object?>[receivePort.sendPort, micDeviceName ?? '', sysDeviceName ?? ''],
        debugName: 'ArdiAudioMeterIsolate',
      );
      _running = true;
      await completer.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } catch (_) {
      await stop();
    }
  }

  /// Stops metering and cleanly closes native `waveIn` handles.
  Future<void> stop() async {
    _running = false;
    final ctrl = _controlPort;
    _controlPort = null;
    if (ctrl != null) {
      try {
        ctrl.send('stop');
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    await _portSub?.cancel();
    _portSub = null;
    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _latest = LiveAudioLevels.silent;
  }

  Future<void> dispose() async {
    await stop();
    if (!_levelsController.isClosed) {
      await _levelsController.close();
    }
  }

  /// Pure-Dart PCM analyzer used both by the isolate and unit tests.
  /// Computes normalized meter level `[0, 1]`, dBFS `[-60, 0]`, and 6 sub-frame
  /// energy bands from 16-bit signed little-endian PCM samples.
  static ({double level, int db, List<double> bands}) analyzePcm16(
    Int16List samples,
  ) {
    if (samples.isEmpty) {
      return (level: 0.0, db: -60, bands: const [0, 0, 0, 0, 0, 0]);
    }

    double sumSq = 0.0;
    int maxAbs = 0;
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final a = s < 0 ? -s : s;
      if (a > maxAbs) maxAbs = a;
      final norm = s / 32768.0;
      sumSq += norm * norm;
    }

    final rms = math.sqrt(sumSq / samples.length);
    final peak = maxAbs / 32768.0;
    // Blend RMS + peak so speech transients feel snappy and accurate.
    final effective = math.max(rms * 1.35, peak * 0.65);
    final dbDouble = effective <= 1e-4
        ? -60.0
        : (20.0 * math.log(effective) / math.ln10).clamp(-60.0, 0.0);
    final level = ((dbDouble + 60.0) / 60.0).clamp(0.0, 1.0);

    // 6-band frequency/envelope visualizer using 6 simple Goertzel/segment slices
    // across the audio chunk (zero allocation overhead, real dynamic movement).
    const bandCount = 6;
    final bands = List<double>.filled(bandCount, 0.0);
    final sliceLen = math.max(1, samples.length ~/ bandCount);
    for (var b = 0; b < bandCount; b++) {
      final start = b * sliceLen;
      final end = math.min(samples.length, start + sliceLen);
      double bSum = 0.0;
      int diffCount = 0;
      int prev = start < samples.length ? samples[start] : 0;
      for (var i = start; i < end; i++) {
        final cur = samples[i];
        final norm = cur / 32768.0;
        bSum += norm * norm;
        if ((cur >= 0) != (prev >= 0)) diffCount++;
        prev = cur;
      }
      final bRms = math.sqrt(bSum / math.max(1, end - start));
      // Modulate higher bands slightly by zero-crossing activity (voice sibilance/treble)
      final zcrWeight = b >= 3 ? (0.65 + (diffCount / math.max(1, end - start)).clamp(0.0, 0.6)) : 1.0;
      final bEff = (bRms * 1.6 * zcrWeight).clamp(0.0, 1.0);
      final bDb = bEff <= 1e-4
          ? -60.0
          : (20.0 * math.log(bEff) / math.ln10).clamp(-60.0, 0.0);
      bands[b] = ((bDb + 60.0) / 60.0).clamp(0.0, 1.0);
    }

    return (level: level, db: dbDouble.round(), bands: bands);
  }

  /// Resolves a DirectShow or friendly Windows audio device name to its
  /// `winmm.dll` waveIn numeric device index (handling 31-char MAXPNAMELEN truncation).
  static int? matchWaveInDeviceId(
    String targetName,
    List<({int id, String name})> devices,
  ) {
    final needle = targetName.trim().toLowerCase();
    if (needle.isEmpty || devices.isEmpty) return null;

    // 1. Exact match
    for (final d in devices) {
      if (d.name.toLowerCase() == needle) return d.id;
    }
    // 2. Prefix match (handles winmm 31-char truncation of DirectShow names)
    for (final d in devices) {
      final cand = d.name.toLowerCase();
      if (needle.startsWith(cand) || cand.startsWith(needle)) return d.id;
    }
    // 3. Contains match
    for (final d in devices) {
      final cand = d.name.toLowerCase();
      if (needle.contains(cand) || cand.contains(needle)) return d.id;
    }
    return null;
  }
}

// ── Background Isolate Runner ────────────────────────────────────────────────

class _WaveInChannel {
  _WaveInChannel({
    required this.handle,
    required this.headers,
    required this.buffers,
  });

  final int handle;
  final List<Pointer<_WaveHdr>> headers;
  final List<Pointer<Uint8>> buffers;

  double smoothedLevel = 0.0;
  int lastDb = -60;
  List<double> smoothedBands = List<double>.filled(6, 0.0);
}

void _meterIsolateEntry(List<Object?> initArgs) {
  final replyPort = initArgs[0] as SendPort;
  final micName = initArgs[1] as String;
  final sysName = initArgs[2] as String;

  final controlReceive = ReceivePort();
  replyPort.send(controlReceive.sendPort);

  const waveFormatPcm = 1;
  const callbackNull = 0;
  const whdrDone = 0x00000001;
  const sampleRate = 16000;
  const channels = 1;
  const bitsPerSample = 16;
  const samplesPerChunk = 800; // 50 ms
  const chunkBytes = samplesPerChunk * 2;
  const bufferCount = 2;

  DynamicLibrary? winmm;
  _WaveInHeaderOpDart? waveInPrepareHeader;
  _WaveInHeaderOpDart? waveInUnprepareHeader;
  _WaveInHeaderOpDart? waveInAddBuffer;
  _WaveInHandleOpDart? waveInStart;
  _WaveInHandleOpDart? waveInReset;
  _WaveInHandleOpDart? waveInClose;

  _WaveInChannel? micChannel;
  _WaveInChannel? sysChannel;

  _WaveInChannel? openChannel(
    int deviceId,
    _WaveInOpenDart waveInOpen,
    _WaveInHeaderOpDart prepare,
    _WaveInHeaderOpDart addBuf,
    _WaveInHandleOpDart startFn,
    _WaveInHandleOpDart closeFn,
  ) {
    final handlePtr = calloc<IntPtr>();
    final fmt = calloc<_WaveFormatEx>();
    try {
      fmt.ref
        ..wFormatTag = waveFormatPcm
        ..nChannels = channels
        ..nSamplesPerSec = sampleRate
        ..wBitsPerSample = bitsPerSample
        ..nBlockAlign = (channels * bitsPerSample) ~/ 8
        ..nAvgBytesPerSec = sampleRate * ((channels * bitsPerSample) ~/ 8)
        ..cbSize = 0;

      final res = waveInOpen(handlePtr, deviceId, fmt, 0, 0, callbackNull);
      if (res != 0) return null;
      final hwi = handlePtr.value;
      if (hwi == 0) return null;

      final headers = <Pointer<_WaveHdr>>[];
      final buffers = <Pointer<Uint8>>[];
      for (var i = 0; i < bufferCount; i++) {
        final buf = calloc<Uint8>(chunkBytes);
        final hdr = calloc<_WaveHdr>();
        hdr.ref
          ..lpData = buf
          ..dwBufferLength = chunkBytes
          ..dwBytesRecorded = 0
          ..dwUser = i
          ..dwFlags = 0
          ..dwLoops = 0
          ..lpNext = nullptr
          ..reserved = 0;

        if (prepare(hwi, hdr, sizeOf<_WaveHdr>()) != 0 ||
            addBuf(hwi, hdr, sizeOf<_WaveHdr>()) != 0) {
          calloc.free(buf);
          calloc.free(hdr);
          closeFn(hwi);
          for (var j = 0; j < headers.length; j++) {
            calloc.free(buffers[j]);
            calloc.free(headers[j]);
          }
          return null;
        }
        headers.add(hdr);
        buffers.add(buf);
      }

      if (startFn(hwi) != 0) {
        closeFn(hwi);
        for (var j = 0; j < headers.length; j++) {
          calloc.free(buffers[j]);
          calloc.free(headers[j]);
        }
        return null;
      }

      return _WaveInChannel(handle: hwi, headers: headers, buffers: buffers);
    } finally {
      calloc.free(handlePtr);
      calloc.free(fmt);
    }
  }

  void closeChannel(_WaveInChannel? ch) {
    if (ch == null) return;
    try {
      waveInReset?.call(ch.handle);
      for (var i = 0; i < ch.headers.length; i++) {
        waveInUnprepareHeader?.call(
          ch.handle,
          ch.headers[i],
          sizeOf<_WaveHdr>(),
        );
        calloc.free(ch.buffers[i]);
        calloc.free(ch.headers[i]);
      }
      waveInClose?.call(ch.handle);
    } catch (_) {}
  }

  void pollChannel(_WaveInChannel? ch) {
    if (ch == null || waveInAddBuffer == null) return;
    var updated = false;
    for (var i = 0; i < ch.headers.length; i++) {
      final hdr = ch.headers[i];
      if ((hdr.ref.dwFlags & whdrDone) != 0) {
        final recorded = hdr.ref.dwBytesRecorded.clamp(0, chunkBytes);
        final sampleCount = recorded ~/ 2;
        if (sampleCount > 0) {
          final byteView = ch.buffers[i].asTypedList(sampleCount * 2);
          final samples = Int16List(sampleCount);
          final bd = ByteData.sublistView(byteView);
          for (var s = 0; s < sampleCount; s++) {
            samples[s] = bd.getInt16(s * 2, Endian.little);
          }
          final stats = Win32AudioMeterService.analyzePcm16(samples);
          // Fast attack, smooth decay for natural studio VU feel
          ch.smoothedLevel = stats.level >= ch.smoothedLevel
              ? (ch.smoothedLevel * 0.25 + stats.level * 0.75)
              : (ch.smoothedLevel * 0.70 + stats.level * 0.30);
          ch.lastDb = stats.db;
          for (var b = 0; b < 6; b++) {
            final target = stats.bands[b];
            ch.smoothedBands[b] = target >= ch.smoothedBands[b]
                ? (ch.smoothedBands[b] * 0.2 + target * 0.8)
                : (ch.smoothedBands[b] * 0.65 + target * 0.35);
          }
          updated = true;
        }
        hdr.ref.dwFlags &= ~whdrDone;
        hdr.ref.dwBytesRecorded = 0;
        waveInAddBuffer(ch.handle, hdr, sizeOf<_WaveHdr>());
      }
    }
    if (!updated) {
      // Gentle decay between chunks
      ch.smoothedLevel = (ch.smoothedLevel * 0.88);
      if (ch.smoothedLevel < 0.005) {
        ch.smoothedLevel = 0.0;
        ch.lastDb = -60;
      }
      for (var b = 0; b < 6; b++) {
        ch.smoothedBands[b] *= 0.85;
      }
    }
  }

  try {
    winmm = DynamicLibrary.open('winmm.dll');
    final getNumDevs =
        winmm.lookupFunction<_WaveInGetNumDevsNative, _WaveInGetNumDevsDart>(
      'waveInGetNumDevs',
    );
    final getDevCaps =
        winmm.lookupFunction<_WaveInGetDevCapsWNative, _WaveInGetDevCapsWDart>(
      'waveInGetDevCapsW',
    );
    final waveInOpen =
        winmm.lookupFunction<_WaveInOpenNative, _WaveInOpenDart>('waveInOpen');
    waveInPrepareHeader = winmm
        .lookupFunction<_WaveInHeaderOpNative, _WaveInHeaderOpDart>(
          'waveInPrepareHeader',
        );
    waveInUnprepareHeader = winmm
        .lookupFunction<_WaveInHeaderOpNative, _WaveInHeaderOpDart>(
          'waveInUnprepareHeader',
        );
    waveInAddBuffer = winmm
        .lookupFunction<_WaveInHeaderOpNative, _WaveInHeaderOpDart>(
          'waveInAddBuffer',
        );
    waveInStart = winmm
        .lookupFunction<_WaveInHandleOpNative, _WaveInHandleOpDart>(
          'waveInStart',
        );
    waveInReset = winmm
        .lookupFunction<_WaveInHandleOpNative, _WaveInHandleOpDart>(
          'waveInReset',
        );
    waveInClose = winmm
        .lookupFunction<_WaveInHandleOpNative, _WaveInHandleOpDart>(
          'waveInClose',
        );

    final devices = <({int id, String name})>[];
    final count = getNumDevs();
    final caps = calloc<_WaveInCapsW>();
    try {
      for (var i = 0; i < count; i++) {
        if (getDevCaps(i, caps, sizeOf<_WaveInCapsW>()) != 0) continue;
        final units = <int>[];
        for (var j = 0; j < 32; j++) {
          final ch = caps.ref.szPname[j];
          if (ch == 0) break;
          units.add(ch);
        }
        final name = String.fromCharCodes(units).trim();
        if (name.isNotEmpty) {
          devices.add((id: i, name: name));
        }
      }
    } finally {
      calloc.free(caps);
    }

    int? micId = Win32AudioMeterService.matchWaveInDeviceId(micName, devices);
    if (micId == null && devices.isNotEmpty) {
      // Fall back to default waveIn device (WAVE_MAPPER = 0xFFFFFFFF) or first mic
      final micFallback = devices.where(
        (d) => d.name.toLowerCase().contains('mic'),
      );
      micId = micFallback.isNotEmpty ? micFallback.first.id : devices.first.id;
    }

    int? sysId = Win32AudioMeterService.matchWaveInDeviceId(sysName, devices);
    if (sysId == null && devices.isNotEmpty) {
      final loopback = devices.where(
        (d) =>
            d.name.toLowerCase().contains('stereo mix') ||
            d.name.toLowerCase().contains('loopback') ||
            d.name.toLowerCase().contains('cable'),
      );
      if (loopback.isNotEmpty) {
        sysId = loopback.first.id;
      }
    }

    if (micId != null) {
      micChannel = openChannel(
        micId,
        waveInOpen,
        waveInPrepareHeader,
        waveInAddBuffer,
        waveInStart,
        waveInClose,
      );
    }
    if (sysId != null && sysId != micId) {
      sysChannel = openChannel(
        sysId,
        waveInOpen,
        waveInPrepareHeader,
        waveInAddBuffer,
        waveInStart,
        waveInClose,
      );
    }
  } catch (_) {
    // Gracefully stay silent if winmm is unavailable.
  }

  final timer = Timer.periodic(const Duration(milliseconds: 55), (_) {
    pollChannel(micChannel);
    pollChannel(sysChannel);
    replyPort.send(<Object?>[
      micChannel?.smoothedLevel ?? 0.0,
      micChannel?.lastDb ?? -60,
      micChannel != null,
      sysChannel?.smoothedLevel ?? 0.0,
      sysChannel?.lastDb ?? -60,
      sysChannel != null,
      List<double>.from(micChannel?.smoothedBands ?? const [0, 0, 0, 0, 0, 0]),
      List<double>.from(sysChannel?.smoothedBands ?? const [0, 0, 0, 0, 0, 0]),
    ]);
  });

  controlReceive.listen((dynamic cmd) {
    if (cmd == 'stop') {
      timer.cancel();
      closeChannel(micChannel);
      closeChannel(sysChannel);
      controlReceive.close();
      Isolate.exit();
    }
  });
}
