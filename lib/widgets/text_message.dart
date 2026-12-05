import 'package:flutter/material.dart';
import 'package:lost_and_found/widgets/app_image.dart';
import 'package:photo_view/photo_view.dart';

class TextMessage extends StatelessWidget {
  final String body;
  final String? imageUrl;
  final bool isMine;
  final bool isAdmin;

  const TextMessage({
    super.key,
    required this.body,
    required this.imageUrl,
    required this.isMine,
    this.isAdmin = false,
  });

  void _openImagePreview(BuildContext context) {
    final source = imageUrl;
    if (source == null || source.isEmpty) return;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: PhotoView(
                  imageProvider: AppImage.providerFor(source),
                  backgroundDecoration: const BoxDecoration(
                    color: Colors.black,
                  ),
                  minScale: PhotoViewComputedScale.contained,
                  maxScale: PhotoViewComputedScale.covered * 2.5,
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    tooltip: 'Close preview',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textColor = isMine
        ? isAdmin
              ? Colors.red
              : Theme.of(context).colorScheme.onPrimary
        : null;
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    final hasBody = body.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasImage)
          GestureDetector(
            onTap: () => _openImagePreview(context),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AppImage(
                source: imageUrl!,
                width: 220,
                height: 220,
                fit: BoxFit.cover,
              ),
            ),
          ),
        if (hasImage && hasBody) const SizedBox(height: 8),
        if (hasBody)
          Text(body, style: TextStyle(color: isAdmin ? Colors.red : textColor)),
      ],
    );
  }
}
