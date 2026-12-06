import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

// Class that shows web, device, or bundled images
class AppImage extends StatelessWidget {
  // String variable for the image link or file name
  final String source;
  // Double variable for the image width
  final double? width;
  // Double variable for the image height
  final double? height;
  // BoxFit variable for how the image fits
  final BoxFit fit;

  const AppImage({
    super.key,
    required this.source,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  // Function to choose where to load the image from
  static ImageProvider<Object> providerFor(String source) {
    // Choose a network image when the source starts with HTTP
    if (source.startsWith('http')) {
      // String variable for the path from the image link
      final path = Uri.tryParse(source)?.path;
      // Save post photos so they load faster next time
      if (path != null &&
          path.startsWith('/storage/v1/object/public/post_images/posts/')) {
        return CachedNetworkImageProvider(source);
      }
      return NetworkImage(source);
    }
    // Try a local file before looking for a bundled asset
    if (File(source).existsSync()) return FileImage(File(source));
    return AssetImage(source);
  }

  // Function to show the image at the requested size
  @override
  Widget build(BuildContext context) {
    // Image widget for a web, file, or bundled image
    return Image(
      image: providerFor(source),
      width: width,
      height: height,
      fit: fit,
      // Show the download progress when the image is still loading
      loadingBuilder: (context, child, progress) {
        // Show the image when loading finishes
        if (progress == null) return child;

        // Integer variable for the expected image size in bytes
        final total = progress.expectedTotalBytes;
        // SizedBox widget to hold the image space while it loads
        return SizedBox(
          // Keep the loading box the requested width
          width: width,
          height: height ?? 200,
          // Center the spinner in the image space
          child: Center(
            child: CircularProgressIndicator(
              // Show download progress when the total size is known
              value: total == null
                  ? null
                  : progress.cumulativeBytesLoaded / total,
            ),
          ),
        );
      },
      // Show a placeholder when the image cannot be loaded
      errorBuilder: (context, error, stackTrace) {
        // SizedBox widget to keep the image space if loading fails
        return SizedBox(
          // Keep the same width when the missing image icon is shown
          width: width,
          height: height ?? 200,
          child: const Center(
            // Keep the missing image icon centered in its box
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(Icons.hide_image_sharp, size: 48)],
            ),
          ),
        );
      },
    );
  }
}
