import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// Hosts the native usage report (platform view `sage/report`) in a fixed-height box.
/// It shows [fallback] when native is off, the platform is not iOS, or the parameters are invalid.
/// The native view never sends data back to Flutter.
class SageReportView extends StatelessWidget {
  const SageReportView(
      {super.key, required this.params, this.height = 260, this.fallback});

  final ReportParams params;
  final double height;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (nativeActive && params.isValid) {
      content = UiKitView(
        key: ValueKey<ReportParams>(
            params), // new parameters => a fresh native view
        viewType: NativeContract.reportViewType,
        creationParams: params.toCreationParams(),
        creationParamsCodec: const StandardMessageCodec(),
      );
    } else {
      content = fallback ?? const _ReportFallback();
    }
    return SizedBox(height: height, width: double.infinity, child: content);
  }
}

class _ReportFallback extends StatelessWidget {
  const _ReportFallback();

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: T.line),
        ),
        child: Text(
          "Usage report isn't available on this device.",
          textAlign: TextAlign.center,
          style: TextStyle(
              color: T.sub,
              fontSize: 13,
              height: 1.4,
              decoration: TextDecoration.none),
        ),
      );
}
