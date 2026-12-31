import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../../domain/models/capture_source.dart';
import 'overlay_asset_generator.dart';

// ── Native Win32 Structs ─────────────────────────────────────────────────────

final class _Rect extends Struct {
  @Int32()
  external int left;
  @Int32()
  external int top;
  @Int32()
  external int right;
  @Int32()
  external int bottom;
}

final class _BitmapInfoHeader extends Struct {
  @Uint32()
  external int biSize;
  @Int32()
  external int biWidth;
  @Int32()
  external int biHeight;
  @Uint16()
  external int biPlanes;
  @Uint16()
  external int biBitCount;
  @Uint32()
  external int biCompression;
  @Uint32()
  external int biSizeImage;
  @Int32()
  external int biXPelsPerMeter;
  @Int32()
  external int biYPelsPerMeter;
  @Uint32()
  external int biClrUsed;
  @Uint32()
  external int biClrImportant;
}

/// Win32 WAVEINCAPSW struct (80 bytes on Windows x64) for `winmm.dll`
/// `waveInGetDevCapsW` native microphone & loopback audio device enumeration.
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

// ── Win32 Typedefs ───────────────────────────────────────────────────────────

typedef _GetSystemMetricsNative = Int32 Function(Int32 nIndex);
typedef _GetSystemMetricsDart = int Function(int nIndex);

typedef _EnumWindowsProcNative = Int32 Function(IntPtr hwnd, IntPtr lParam);

typedef _EnumWindowsNative = Int32 Function(
  Pointer<NativeFunction<_EnumWindowsProcNative>> lpEnumFunc,
  IntPtr lParam,
);
typedef _EnumWindowsDart = int Function(
  Pointer<NativeFunction<_EnumWindowsProcNative>> lpEnumFunc,
  int lParam,
);

typedef _IsWindowVisibleNative = Int32 Function(IntPtr hwnd);
typedef _IsWindowVisibleDart = int Function(int hwnd);

typedef _GetWindowTextLengthWNative = Int32 Function(IntPtr hwnd);
typedef _GetWindowTextLengthWDart = int Function(int hwnd);

typedef _GetWindowTextWNative = Int32 Function(
  IntPtr hwnd,
  Pointer<Utf16> lpString,
  Int32 nMaxCount,
);
typedef _GetWindowTextWDart = int Function(
  int hwnd,
  Pointer<Utf16> lpString,
  int nMaxCount,
);

typedef _GetWindowRectNative = Int32 Function(IntPtr hwnd, Pointer<_Rect> lpRect);
typedef _GetWindowRectDart = int Function(int hwnd, Pointer<_Rect> lpRect);

typedef _EnumDisplayMonitorsProcNative = Int32 Function(
  IntPtr hMonitor,
  IntPtr hdcMonitor,
  Pointer<_Rect> lprcMonitor,
  IntPtr dwData,
);

typedef _EnumDisplayMonitorsNative = Int32 Function(
  IntPtr hdc,
  Pointer<_Rect> lprcClip,
  Pointer<NativeFunction<_EnumDisplayMonitorsProcNative>> lpfnEnum,
  IntPtr dwData,
);
typedef _EnumDisplayMonitorsDart = int Function(
  int hdc,
  Pointer<_Rect> lprcClip,
  Pointer<NativeFunction<_EnumDisplayMonitorsProcNative>> lpfnEnum,
  int dwData,
);

typedef _GetDCNative = IntPtr Function(IntPtr hwnd);
typedef _GetDCDart = int Function(int hwnd);

typedef _ReleaseDCNative = Int32 Function(IntPtr hwnd, IntPtr hdc);
typedef _ReleaseDCDart = int Function(int hwnd, int hdc);

typedef _CreateCompatibleDCNative = IntPtr Function(IntPtr hdc);
typedef _CreateCompatibleDCDart = int Function(int hdc);

typedef _DeleteDCNative = Int32 Function(IntPtr hdc);
typedef _DeleteDCDart = int Function(int hdc);

typedef _CreateCompatibleBitmapNative = IntPtr Function(
  IntPtr hdc,
  Int32 cx,
  Int32 cy,
);
typedef _CreateCompatibleBitmapDart = int Function(int hdc, int cx, int cy);

typedef _SelectObjectNative = IntPtr Function(IntPtr hdc, IntPtr h);
typedef _SelectObjectDart = int Function(int hdc, int h);

typedef _DeleteObjectNative = Int32 Function(IntPtr ho);
typedef _DeleteObjectDart = int Function(int ho);

typedef _BitBltNative = Int32 Function(
  IntPtr hdc,
  Int32 x,
  Int32 y,
  Int32 cx,
  Int32 cy,
  IntPtr hdcSrc,
  Int32 x1,
  Int32 y1,
  Uint32 rop,
);
typedef _BitBltDart = int Function(
  int hdc,
  int x,
  int y,
  int cx,
  int cy,
  int hdcSrc,
  int x1,
  int y1,
  int rop,
);

typedef _GetDIBitsNative = Int32 Function(
  IntPtr hdc,
  IntPtr hbm,
  Uint32 start,
  Uint32 cLines,
  Pointer<Uint8> lpvBits,
  Pointer<_BitmapInfoHeader> lpbmi,
  Uint32 usage,
);
typedef _GetDIBitsDart = int Function(
  int hdc,
  int hbm,
  int start,
  int cLines,
  Pointer<Uint8> lpvBits,
  Pointer<_BitmapInfoHeader> lpbmi,
  int usage,
);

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

/// Enumerates real Windows displays, open application windows, and audio input
/// devices directly from the laptop via Win32 FFI (`user32.dll`, `gdi32.dll`,
/// `winmm.dll`), and captures live PNG frames without any static mockup images.
class Win32CaptureSourceService {
  Win32CaptureSourceService({
    OverlayAssetGenerator pngEncoder = const OverlayAssetGenerator(),
    this.enableNativeCalls = true,
  }) : _pngEncoder = pngEncoder;

  final OverlayAssetGenerator _pngEncoder;
  final bool enableNativeCalls;

  static const int _srccopy = 0x00CC0020;
  static const int _biRgb = 0;
  static const int _dibRgbColors = 0;
  static const int _smCxScreen = 0;
  static const int _smCyScreen = 1;

  static List<CaptureSource>? _activeMonitorCollector;
  static List<CaptureSource>? _activeWindowCollector;
  static int _monitorCounter = 0;
  static int _windowCounter = 0;

  static DynamicLibrary? _user32Lib;
  static _IsWindowVisibleDart? _isWindowVisibleFn;
  static _GetWindowTextLengthWDart? _getWindowTextLengthFn;
  static _GetWindowTextWDart? _getWindowTextFn;
  static _GetWindowRectDart? _getWindowRectFn;

  static DynamicLibrary _ensureUser32() {
    final existing = _user32Lib;
    if (existing != null) return existing;
    final lib = DynamicLibrary.open('user32.dll');
    _user32Lib = lib;
    _isWindowVisibleFn =
        lib.lookupFunction<_IsWindowVisibleNative, _IsWindowVisibleDart>(
      'IsWindowVisible',
    );
    _getWindowTextLengthFn = lib.lookupFunction<_GetWindowTextLengthWNative,
        _GetWindowTextLengthWDart>('GetWindowTextLengthW');
    _getWindowTextFn =
        lib.lookupFunction<_GetWindowTextWNative, _GetWindowTextWDart>(
      'GetWindowTextW',
    );
    _getWindowRectFn =
        lib.lookupFunction<_GetWindowRectNative, _GetWindowRectDart>(
      'GetWindowRect',
    );
    return lib;
  }

  static int _monitorEnumCallback(
    int hMonitor,
    int hdcMonitor,
    Pointer<_Rect> rectPtr,
    int dwData,
  ) {
    final list = _activeMonitorCollector;
    if (list == null || rectPtr == nullptr) return 1;

    final rect = rectPtr.ref;
    final width = (rect.right - rect.left).abs();
    final height = (rect.bottom - rect.top).abs();
    if (width <= 0 || height <= 0) return 1;

    _monitorCounter += 1;
    final isPrimary = rect.left == 0 && rect.top == 0;
    list.add(
      CaptureSource(
        id: isPrimary ? 'display-primary' : 'display-$_monitorCounter',
        name: isPrimary
            ? 'Laptop Display (Primary)'
            : 'External Display #$_monitorCounter',
        subtitle: isPrimary
            ? 'Primary Windows monitor · $width×$height'
            : 'Secondary Windows monitor · $width×$height',
        category: CaptureSourceCategory.display,
        tag: isPrimary
            ? 'DISPLAY 01'
            : 'DISPLAY ${_monitorCounter.toString().padLeft(2, '0')}',
        width: width,
        height: height,
        offsetX: rect.left,
        offsetY: rect.top,
        isPrimary: isPrimary,
      ),
    );
    return 1;
  }

  static int _windowEnumCallback(int hwnd, int lParam) {
    final list = _activeWindowCollector;
    if (list == null || list.length >= 24) return 0;

    final isVisible = _isWindowVisibleFn;
    final getLen = _getWindowTextLengthFn;
    final getText = _getWindowTextFn;
    final getRect = _getWindowRectFn;
    if (isVisible == null || getLen == null || getText == null || getRect == null) {
      return 0;
    }

    if (isVisible(hwnd) == 0) return 1;

    final len = getLen(hwnd);
    if (len <= 0 || len > 256) return 1;

    final buf = calloc<Uint16>(len + 1).cast<Utf16>();
    final rectPtr = calloc<_Rect>();
    try {
      getText(hwnd, buf, len + 1);
      final title = buf.toDartString().trim();
      if (title.isEmpty ||
          title == 'Program Manager' ||
          title == 'Windows Input Experience' ||
          title == 'Settings' ||
          title.startsWith('Ardi Studio')) {
        return 1;
      }

      if (getRect(hwnd, rectPtr) == 0) return 1;
      final width = rectPtr.ref.right - rectPtr.ref.left;
      final height = rectPtr.ref.bottom - rectPtr.ref.top;
      if (width < 200 || height < 140) return 1;

      _windowCounter += 1;
      list.add(
        CaptureSource(
          id: 'window-$hwnd',
          name: title,
          subtitle: 'Windows application · $width×$height',
          category: CaptureSourceCategory.window,
          tag: 'WINDOW ${_windowCounter.toString().padLeft(2, '0')}',
          width: width,
          height: height,
          offsetX: rectPtr.ref.left,
          offsetY: rectPtr.ref.top,
          windowTitle: title,
          hwnd: hwnd,
        ),
      );
    } finally {
      calloc.free(buf);
      calloc.free(rectPtr);
    }
    return 1;
  }

  /// Enumerates ONLY real connected Windows displays and visible open windows
  /// from the host laptop (zero hardcoded dummy sources) on a background isolate
  /// so the Flutter UI thread is never blocked.
  Future<List<CaptureSource>> enumerateSources() async {
    if (!enableNativeCalls || !Platform.isWindows) {
      return const [];
    }

    try {
      return await Isolate.run(_enumerateSourcesSync)
          .timeout(const Duration(seconds: 5), onTimeout: () => const []);
    } catch (_) {
      return const [];
    }
  }

  static List<CaptureSource> _enumerateSourcesSync() {
    final results = <CaptureSource>[];
    try {
      final user32 = _ensureUser32();

      // 1. Enumerate physical monitors attached to this laptop
      final monitors = <CaptureSource>[];
      _activeMonitorCollector = monitors;
      _monitorCounter = 0;
      final enumMonitors = user32.lookupFunction<_EnumDisplayMonitorsNative,
          _EnumDisplayMonitorsDart>('EnumDisplayMonitors');
      final monitorCb = Pointer.fromFunction<_EnumDisplayMonitorsProcNative>(
        _monitorEnumCallback,
        0,
      );
      enumMonitors(0, nullptr, monitorCb, 0);
      _activeMonitorCollector = null;

      if (monitors.isEmpty) {
        final getMetric = user32
            .lookupFunction<_GetSystemMetricsNative, _GetSystemMetricsDart>(
              'GetSystemMetrics',
            );
        final w = getMetric(_smCxScreen);
        final h = getMetric(_smCyScreen);
        if (w > 0 && h > 0) {
          monitors.add(
            CaptureSource(
              id: 'display-primary',
              name: 'Laptop Display (Primary)',
              subtitle: 'Primary Windows monitor · $w×$h',
              category: CaptureSourceCategory.display,
              tag: 'DISPLAY 01',
              width: w,
              height: h,
              isPrimary: true,
            ),
          );
        }
      }

      monitors.sort((a, b) => (b.isPrimary ? 1 : 0) - (a.isPrimary ? 1 : 0));
      results.addAll(monitors);

      // 2. Enumerate open visible application windows
      final windows = <CaptureSource>[];
      _activeWindowCollector = windows;
      _windowCounter = 0;
      final enumWindows = user32
          .lookupFunction<_EnumWindowsNative, _EnumWindowsDart>('EnumWindows');
      final winCb = Pointer.fromFunction<_EnumWindowsProcNative>(
        _windowEnumCallback,
        0,
      );
      enumWindows(winCb, 0);
      _activeWindowCollector = null;
      results.addAll(windows);
    } catch (_) {
      return const [];
    }

    return results;
  }

  /// Enumerates real Windows audio recording endpoints (microphones & Stereo Mix)
  /// directly via `winmm.dll` (`waveInGetNumDevs` + `waveInGetDevCapsW`).
  List<String> enumerateAudioInputDevices() {
    if (!enableNativeCalls || !Platform.isWindows) return const [];

    final devices = <String>[];
    try {
      final winmm = DynamicLibrary.open('winmm.dll');
      final getNumDevs = winmm
          .lookupFunction<_WaveInGetNumDevsNative, _WaveInGetNumDevsDart>(
            'waveInGetNumDevs',
          );
      final getDevCaps = winmm
          .lookupFunction<_WaveInGetDevCapsWNative, _WaveInGetDevCapsWDart>(
            'waveInGetDevCapsW',
          );

      final count = getNumDevs();
      final caps = calloc<_WaveInCapsW>();
      try {
        for (var i = 0; i < count; i++) {
          final res = getDevCaps(i, caps, sizeOf<_WaveInCapsW>());
          if (res != 0) continue;
          final codeUnits = <int>[];
          for (var j = 0; j < 32; j++) {
            final ch = caps.ref.szPname[j];
            if (ch == 0) break;
            codeUnits.add(ch);
          }
          final name = String.fromCharCodes(codeUnits).trim();
          if (name.isNotEmpty && !devices.contains(name)) {
            devices.add(name);
          }
        }
      } finally {
        calloc.free(caps);
      }
    } catch (_) {
      return const [];
    }
    return devices;
  }

  /// Captures a live PNG screenshot of the selected laptop monitor or window
  /// using Win32 GDI (`BitBlt` + `GetDIBits`) on a **background isolate** so
  /// pixel copying and PNG encoding NEVER block or freeze the Flutter UI thread.
  Future<Uint8List?> captureSourceSnapshotPng(
    CaptureSource source, {
    int maxWidth = 640,
    int compressionLevel = 1,
  }) async {
    if (!enableNativeCalls || !Platform.isWindows) return null;

    final srcW = source.width.clamp(64, 3840);
    final srcH = source.height.clamp(64, 2160);
    final offsetX = source.offsetX;
    final offsetY = source.offsetY;
    final encoder = _pngEncoder;

    try {
      return await Isolate.run(
        () => _captureGdiPngSync(
          srcW: srcW,
          srcH: srcH,
          offsetX: offsetX,
          offsetY: offsetY,
          maxWidth: maxWidth,
          compressionLevel: compressionLevel,
          pngEncoder: encoder,
        ),
      ).timeout(const Duration(seconds: 4), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  static Uint8List? _captureGdiPngSync({
    required int srcW,
    required int srcH,
    required int offsetX,
    required int offsetY,
    required int maxWidth,
    required int compressionLevel,
    required OverlayAssetGenerator pngEncoder,
  }) {
    try {
      final user32 = DynamicLibrary.open('user32.dll');
      final gdi32 = DynamicLibrary.open('gdi32.dll');

      final getDC = user32.lookupFunction<_GetDCNative, _GetDCDart>('GetDC');
      final releaseDC =
          user32.lookupFunction<_ReleaseDCNative, _ReleaseDCDart>('ReleaseDC');
      final createCompatDC = gdi32.lookupFunction<_CreateCompatibleDCNative,
          _CreateCompatibleDCDart>('CreateCompatibleDC');
      final deleteDC =
          gdi32.lookupFunction<_DeleteDCNative, _DeleteDCDart>('DeleteDC');
      final createCompatBmp = gdi32.lookupFunction<
          _CreateCompatibleBitmapNative,
          _CreateCompatibleBitmapDart>('CreateCompatibleBitmap');
      final selectObj =
          gdi32.lookupFunction<_SelectObjectNative, _SelectObjectDart>(
            'SelectObject',
          );
      final deleteObj =
          gdi32.lookupFunction<_DeleteObjectNative, _DeleteObjectDart>(
            'DeleteObject',
          );
      final bitBlt =
          gdi32.lookupFunction<_BitBltNative, _BitBltDart>('BitBlt');
      final getDIBits =
          gdi32.lookupFunction<_GetDIBitsNative, _GetDIBitsDart>('GetDIBits');

      final screenDc = getDC(0);
      if (screenDc == 0) return null;

      final memDc = createCompatDC(screenDc);
      if (memDc == 0) {
        releaseDC(0, screenDc);
        return null;
      }
      final bmp = createCompatBmp(screenDc, srcW, srcH);
      if (bmp == 0) {
        deleteDC(memDc);
        releaseDC(0, screenDc);
        return null;
      }
      final oldObj = selectObj(memDc, bmp);

      final bmi = calloc<_BitmapInfoHeader>();
      final bgraPtr = calloc<Uint8>(srcW * srcH * 4);

      try {
        final bltOk = bitBlt(
          memDc,
          0,
          0,
          srcW,
          srcH,
          screenDc,
          offsetX,
          offsetY,
          _srccopy,
        );
        if (bltOk == 0) return null;

        bmi.ref
          ..biSize = sizeOf<_BitmapInfoHeader>()
          ..biWidth = srcW
          ..biHeight = -srcH // top-down DIB
          ..biPlanes = 1
          ..biBitCount = 32
          ..biCompression = _biRgb;

        final scanlines = getDIBits(
          memDc,
          bmp,
          0,
          srcH,
          bgraPtr,
          bmi,
          _dibRgbColors,
        );
        if (scanlines == 0) return null;

        final rawBgra = bgraPtr.asTypedList(srcW * srcH * 4);

        final step = srcW > maxWidth ? (srcW / maxWidth).ceil() : 1;
        final outW = (srcW / step).floor();
        final outH = (srcH / step).floor();
        if (outW <= 0 || outH <= 0) return null;
        final rgba = Uint8List(outW * outH * 4);

        for (var y = 0; y < outH; y++) {
          final sy = y * step;
          for (var x = 0; x < outW; x++) {
            final sx = x * step;
            final srcIdx = (sy * srcW + sx) * 4;
            final dstIdx = (y * outW + x) * 4;
            rgba[dstIdx] = rawBgra[srcIdx + 2]; // R
            rgba[dstIdx + 1] = rawBgra[srcIdx + 1]; // G
            rgba[dstIdx + 2] = rawBgra[srcIdx]; // B
            rgba[dstIdx + 3] = 255; // A
          }
        }

        return pngEncoder.encodeRgbaPng(
          width: outW,
          height: outH,
          rgba: rgba,
          compressionLevel: compressionLevel,
        );
      } finally {
        calloc.free(bmi);
        calloc.free(bgraPtr);
        selectObj(memDc, oldObj);
        deleteObj(bmp);
        deleteDC(memDc);
        releaseDC(0, screenDc);
      }
    } catch (_) {
      return null;
    }
  }
}
