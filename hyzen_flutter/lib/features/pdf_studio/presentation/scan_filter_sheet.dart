import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/widgets/panda_icon.dart';

class ScanFilterChoice {
  const ScanFilterChoice(
    this.filter,
    this.all, {
    this.strength = 100,
    this.brightness = 0,
    this.contrast = 0,
  });
  final String filter;
  final bool all;
  final int strength;
  final int brightness;
  final int contrast;
}

class ScanFilterSheet extends StatefulWidget {
  const ScanFilterSheet({
    super.key,
    required this.path,
    required this.multiple,
  });
  final String path;
  final bool multiple;
  @override
  State<ScanFilterSheet> createState() => _ScanFilterSheetState();
}

class _ScanFilterSheetState extends State<ScanFilterSheet> {
  static const _camera = MethodChannel('com.hyzen.pharmd/camera_pages');
  bool _allowPop = false;
  Future<void> _close([ScanFilterChoice? choice]) async {
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context, choice);
  }

  String _filter = 'original', _committed = 'original';
  int _strength = 100, _brightness = 0, _contrast = 0;
  int _committedStrength = 100,
      _committedBrightness = 0,
      _committedContrast = 0;
  bool _all = false, _loading = true, _processing = false;
  bool _initialized = false;
  String? _renderedFilter;
  int _renderedStrength = 100, _renderedBrightness = 0, _renderedContrast = 0;
  Uint8List? _bytes;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await _camera.invokeMapMethod<String, dynamic>('pageInfo', {
        'path': widget.path,
      });
      _committed = info?['filter'] as String? ?? 'original';
      _filter = _committed;
      _committedStrength = (info?['strength'] as num?)?.round() ?? 100;
      _committedBrightness = (info?['brightness'] as num?)?.round() ?? 0;
      _committedContrast = (info?['contrast'] as num?)?.round() ?? 0;
      _brightness = _committedBrightness;
      _strength = _committedStrength;
      _contrast = _committedContrast;
    } catch (_) {}
    if (mounted) {
      setState(() => _initialized = true);
      _preview();
    }
  }

  void _adjust(VoidCallback change) {
    if (!_initialized) return;
    setState(() { change(); _loading = true; _error = null; });
    // One native preview in flight. Subsequent pointer events replace the
    // desired state; the loop immediately renders the newest snapshot.
    _preview();
  }

  Widget _liveImage() {
    final image = Image.memory(_bytes!, fit: BoxFit.contain, gaplessPlayback: true);
    if (_renderedFilter != _filter || _renderedStrength != _strength) return image;
    // Instant approximate brightness/contrast while the exact native preview
    // runs. Native clips channels to 8 bit, so never export this approximation.
    double factor(int c) => ((100 + c) / 100) * ((100 + c) / 100);
    final oldFactor = factor(_renderedContrast);
    if (oldFactor < .04 || (_renderedBrightness == _brightness && _renderedContrast == _contrast)) return image;
    final ratio = (factor(_contrast) / oldFactor).clamp(0.0, 8.0).toDouble();
    final shift = 128 * (1 - ratio) + _brightness * 1.2 - _renderedBrightness * 1.2 * ratio;
    return ColorFiltered(colorFilter: ColorFilter.matrix([
      ratio, 0, 0, 0, shift, 0, ratio, 0, 0, shift,
      0, 0, ratio, 0, shift, 0, 0, 0, 1, 0,
    ]), child: image);
  }

  Future<void> _preview() async {
    if (_processing) return;
    _processing = true;
    while (mounted) {
      final requested = _filter;
      final requestedBrightness = _brightness;
      final requestedContrast = _contrast;
      final requestedStrength = _strength;
      setState(() {
        _loading = true;
        _error = null;
      });
      try {
        final bytes = await _camera.invokeMethod<Uint8List>('preview', {
          'path': widget.path,
          'filter': requested,
          'strength': requestedStrength,
          'brightness': requestedBrightness,
          'contrast': requestedContrast,
        });
        if (!mounted) break;
        if (bytes == null || bytes.isEmpty) throw StateError('Empty preview');
        // Publish intermediate frames for the same filter, not only the final
        // slider value. Because requests are serial, older frames cannot race
        // newer ones. Only the exact latest response unlocks Apply.
        if (requested == _filter) {
          setState(() {
            _bytes = bytes;
            _renderedFilter = requested;
            _renderedStrength = requestedStrength;
            _renderedBrightness = requestedBrightness;
            _renderedContrast = requestedContrast;
            _loading = requestedBrightness != _brightness ||
                requestedContrast != _contrast || requestedStrength != _strength;
          });
        }
      } catch (_) {
        if (mounted &&
            requested == _filter &&
            requestedBrightness == _brightness &&
            requestedContrast == _contrast &&
            requestedStrength == _strength) {
          setState(() {
            _error = 'Preview could not load. Select a filter to retry.';
            _loading = false;
          });
        }
      }
      if (requested == _filter &&
          requestedBrightness == _brightness &&
          requestedContrast == _contrast &&
          requestedStrength == _strength) {
        break;
      }
    }
    _processing = false;
  }

  Future<void> _back() async {
    if (_filter == _committed &&
        _strength == _committedStrength &&
        _brightness == _committedBrightness &&
        _contrast == _committedContrast &&
        !_all) {
      if (mounted) await _close();
      return;
    }
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apply filter changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, 'cancel'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: _loading || _error != null ? null : () => Navigator.pop(c, 'apply'),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'discard') await _close();
    if (action == 'apply' && !_loading && _error == null) {
      _close(
        ScanFilterChoice(
          _filter,
          _all,
          strength: _strength,
          brightness: _brightness,
          contrast: _contrast,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .72,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _close,
                tooltip: 'Cancel filters',
                icon: const PandaIcon(PandaMark.close),
              ),
              const Expanded(
                child: Text(
                  'Filters',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
                ),
              ),
              IconButton(
                tooltip: 'Confirm filter',
                onPressed: _loading || _error != null
                    ? null
                    : () => _close(
                        ScanFilterChoice(
                          _filter,
                          _all,
                          strength: _strength,
                          brightness: _brightness,
                          contrast: _contrast,
                        ),
                      ),
                icon: const PandaIcon(PandaMark.check),
              ),
            ],
          ),
          SizedBox(height: 2, child: _loading ? const LinearProgressIndicator(minHeight: 2) : null),
          Expanded(
            child: _bytes == null
                ? Center(child: Text(_error ?? 'Preparing preview…'))
                : _liveImage(),
          ),
          if (_error != null) Text(_error!),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in [
                  ('original', 'Original'),
                  ('magic', 'Magic colour'),
                  ('gray', 'Grayscale'),
                  ('bw', 'Black & white'),
                ])
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(
                      label: Text(item.$2),
                      selected: _filter == item.$1,
                      onSelected: (_) {
                        _adjust(() => _filter = item.$1);
                      },
                    ),
                  ),
              ],
            ),
          ),
          _AdjustmentSlider(
            label: 'Filter strength',
            value: _strength,
            min: 0,
            max: 100,
            icon: Icons.tune_rounded,
            onChanged: (v) => _adjust(() => _strength = v.round()),
            onChangeEnd: (_) { if (_initialized && _loading && !_processing) _preview(); },
          ),
          _AdjustmentSlider(
            label: 'Brightness',
            value: _brightness,
            icon: Icons.brightness_6_outlined,
            onChanged: (v) => _adjust(() => _brightness = v.round()),
            onChangeEnd: (_) { if (_initialized && _loading && !_processing) _preview(); },
          ),
          _AdjustmentSlider(
            label: 'Contrast',
            value: _contrast,
            icon: Icons.contrast_rounded,
            onChanged: (v) => _adjust(() => _contrast = v.round()),
            onChangeEnd: (_) { if (_initialized && _loading && !_processing) _preview(); },
          ),
          if (widget.multiple)
            SwitchListTile(
              title: const Text('Apply to all pages'),
              value: _all,
              onChanged: (v) => setState(() => _all = v),
            ),
        ],
      ),
    ),
  );
}

class _AdjustmentSlider extends StatelessWidget {
  const _AdjustmentSlider({
    required this.label,
    required this.value,
    this.min = -100,
    this.max = 100,
    required this.icon,
    required this.onChanged,
    required this.onChangeEnd,
  });
  final String label;
  final int value;
  final double min, max;
  final IconData icon;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
    child: Row(
      children: [
        Icon(icon, size: 19),
        const SizedBox(width: 8),
        SizedBox(width: 76, child: Text(label)),
        Expanded(
          child: Slider(
            min: min,
            max: max,
            divisions: ((max - min) / 5).round(),
            value: value.toDouble().clamp(min, max).toDouble(),
            label: '$value',
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
        SizedBox(width: 34, child: Text('$value', textAlign: TextAlign.end)),
      ],
    ),
  );
}
