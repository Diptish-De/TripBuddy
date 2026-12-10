import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ui.dart';

/// Opens [query] (a place name or address) in Google Maps / the default maps app.
Future<void> openInMaps(BuildContext context, String query) async {
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
  );
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showSnack(context, "Couldn't open maps", error: true);
}
