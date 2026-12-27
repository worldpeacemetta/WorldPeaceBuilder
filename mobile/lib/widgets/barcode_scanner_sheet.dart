import '../l10n/localization.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/barcode_lookup.dart';
import '../theme.dart';

Future<Map<String, dynamic>?> showBarcodeScannerSheet(BuildContext context) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const BarcodeScannerSheet(),
  );
}

enum _ScanState { scanning, loading, found, notFound, lookupFailed }

/// Scans a barcode and returns the product to the caller for review.
class BarcodeScannerSheet extends StatefulWidget {
  const BarcodeScannerSheet({super.key});

  @override
  State<BarcodeScannerSheet> createState() => _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends State<BarcodeScannerSheet> {
  final _controller = MobileScannerController();
  _ScanState _state = _ScanState.scanning;
  final _attemptedCodes = <String>{};
  String? _lastCode;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_state == _ScanState.loading || _state == _ScanState.found) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code == null || code.isEmpty || _attemptedCodes.contains(code)) {
        continue;
      }
      await _lookup(code);
      return;
    }
  }

  Future<void> _lookup(String code) async {
    final route = ModalRoute.of(context);
    if (route?.isCurrent != true ||
        _state == _ScanState.loading ||
        _state == _ScanState.found) {
      return;
    }
    setState(() {
      _attemptedCodes.add(code);
      _lastCode = code;
      _state = _ScanState.loading;
    });

    final Map<String, dynamic>? food;
    try {
      food = await lookupScannedFood(code, language: context.l10n.localeName);
    } catch (_) {
      if (mounted && route?.isCurrent == true) {
        setState(() => _state = _ScanState.lookupFailed);
      }
      return;
    }

    if (!mounted || route?.isCurrent != true) return;
    if (food == null) {
      setState(() => _state = _ScanState.notFound);
      return;
    }

    setState(() => _state = _ScanState.found);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted && route?.isCurrent == true) Navigator.pop(context, food);
  }

  @override
  Widget build(BuildContext context) {
    final canRetry =
        _state == _ScanState.notFound || _state == _ScanState.lookupFailed;
    final frameColor = switch (_state) {
      _ScanState.found => AppColors.success,
      _ScanState.notFound || _ScanState.lookupFailed => AppColors.danger,
      _ScanState.loading => AppColors.protein,
      _ScanState.scanning => Colors.white70,
    };
    final message = switch (_state) {
      _ScanState.scanning => context.l10n.pointTheCameraAtAProductBarcode,
      _ScanState.loading => context.l10n.barcodeReadLookingUpProduct,
      _ScanState.found => context.l10n.productFound,
      _ScanState.notFound =>
        context.l10n.productNotFoundAimAtAnotherBarcodeOrRetry,
      _ScanState.lookupFailed => context.l10n.lookupFailedTryAgain,
    };

    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.72,
        decoration: const BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Text(
                      context.l10n.scanBarcode2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.closeScanner,
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final frame = Rect.fromCenter(
                    center: constraints.biggest.center(Offset.zero),
                    width: math.min(220, constraints.maxWidth),
                    height: math.min(140, constraints.maxHeight),
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _controller,
                        onDetect: _onDetect,
                        scanWindow: frame,
                      ),
                      Positioned.fromRect(
                        rect: frame,
                        child: IgnorePointer(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            decoration: BoxDecoration(
                              border: Border.all(color: frameColor, width: 3),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: _state == _ScanState.loading
                                ? const CircularProgressIndicator(
                                    color: AppColors.protein,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: canRetry
                  ? TextButton(
                      onPressed: () => _lookup(_lastCode!),
                      child: Text(
                        context.l10n.retryBarcodeLookup,
                        style: const TextStyle(color: AppColors.protein),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
