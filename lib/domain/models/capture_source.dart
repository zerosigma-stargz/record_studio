enum CaptureSourceCategory {
  display('display', 'Displays'),
  window('window', 'Windows');

  const CaptureSourceCategory(this.id, this.label);
  final String id;
  final String label;
}

/// Represents a real Windows monitor or open application window
/// enumerated directly from the host laptop via Win32 FFI.
class CaptureSource {
  const CaptureSource({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.tag,
    required this.width,
    required this.height,
    this.refreshRateHz = 60,
    this.offsetX = 0,
    this.offsetY = 0,
    this.windowTitle,
    this.hwnd = 0,
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final CaptureSourceCategory category;
  final String tag;
  final int width;
  final int height;
  final int refreshRateHz;
  final int offsetX;
  final int offsetY;

  /// Exact Win32 window title passed to `gdigrab -i title=...` when category is [CaptureSourceCategory.window].
  final String? windowTitle;
  final int hwnd;
  final bool isPrimary;

  String get resolutionLabel => '$width×$height';

  String get detailedMeta {
    switch (category) {
      case CaptureSourceCategory.display:
        return '$resolutionLabel · $refreshRateHz Hz';
      case CaptureSourceCategory.window:
        return '$resolutionLabel · Window';
    }
  }
}
