import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Displays a site's favicon as a small icon
///
/// Uses Google's favicon service at `https://www.google.com/s2/favicons`
/// for reliable cross-domain favicon retrieval
///
/// Falls back to a [FontAwesomeIcons.globe] icon when [faviconUrl] is
/// empty or the image fails to load
class FaviconWidget extends StatelessWidget {
  /// URL of the favicon to display
  ///
  /// If empty, the fallback globe icon is shown instead
  final String faviconUrl;

  /// Size of the displayed favicon icon
  ///
  /// Default: `24`
  final double size;

  const FaviconWidget({super.key, required this.faviconUrl, this.size = 24});

  /// Derives a Google favicon URL from a raw [url] or domain string
  ///
  /// Returns an empty string if [url] is blank
  static String faviconUrlFromDomain(String url) {
    if (url.isEmpty) return '';

    // Strip any trailing slashes and extract domain
    String domain = url.replaceFirst(RegExp(r'^https?://'), '').split('/')[0];

    return 'https://www.google.com/s2/favicons?domain=$domain&sz=64';
  }

  @override
  Widget build(BuildContext context) {
    if (faviconUrl.isEmpty) {
      return FaIcon(
        FontAwesomeIcons.globe,
        size: size,
        color: Theme.of(context).colorScheme.outline,
      );
    }

    return CachedNetworkImage(
      imageUrl: faviconUrl,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorWidget:
          (_, _, _) => FaIcon(
            FontAwesomeIcons.globe,
            size: size,
            color: Theme.of(context).colorScheme.outline,
          ),
      placeholder:
          (_, _) => SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
    );
  }
}
