import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../design/tb.dart';

/// White QR card with a round badge in the middle (e.g. "UPI" or "JOIN").
class QrTile extends StatelessWidget {
  final String data;
  final double size;
  final String badge;
  final Color badgeColor;

  const QrTile({
    super.key,
    required this.data,
    this.size = 210,
    required this.badge,
    this.badgeColor = TB.coral,
  });

  @override
  Widget build(BuildContext context) {
    final inner = size - 24;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TB.cardBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 5))],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          QrImageView(
            data: data,
            size: inner,
            padding: EdgeInsets.zero,
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TB.navy),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TB.navy),
          ),
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
            ),
            child: Text(badge, style: TB.label(10, color: Colors.white, spacing: 0.3)),
          ),
        ],
      ),
    );
  }
}
