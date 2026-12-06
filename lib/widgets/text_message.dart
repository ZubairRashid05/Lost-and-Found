import 'package:flutter/material.dart';
import 'package:lost_and_found/widgets/app_image.dart';
import 'package:photo_view/photo_view.dart';

// Class that shows a chat message
class TextMessage extends StatelessWidget {
  // String variable for the message text
  final String body;
  // String variable for the attached photo link
  final String? imageUrl;
  // Boolean variable for whether the signed-in user sent the message
  final bool isMine;
  // Boolean variable for whether the admin sent it
  final bool isAdmin;

  const TextMessage({
    super.key,
    required this.body,
    required this.imageUrl,
    required this.isMine,
    this.isAdmin = false,
  });

  // Function to open the attached photo in a larger preview
  void _openImagePreview(BuildContext context) {
    final source = imageUrl;
    // Skip the preview when the message has no photo URL
    if (source == null || source.isEmpty) return;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) {
        // Scaffold widget for the fullscreen chat photo
        return Scaffold(
          backgroundColor: Colors.black,
          // Stack widget to put the close button over the photo
          body: Stack(
            children: [
              // Let the photo take up the whole preview
              Positioned.fill(
                // PhotoView widget to zoom the chat photo
                child: PhotoView(
                  imageProvider: AppImage.providerFor(source),
                  backgroundDecoration: const BoxDecoration(
                    color: Colors.black,
                  ),
                  minScale: PhotoViewComputedScale.contained,
                  maxScale: PhotoViewComputedScale.covered * 2.5,
                ),
              ),
              // SafeArea widget to keep the close button clear of the status bar
              SafeArea(
                // Align widget to put the close button in the top left
                child: Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    tooltip: 'Close preview',
                    // Close the photo preview with the X button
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

  // Function to show the message text or photo
  @override
  Widget build(BuildContext context) {
    // Color variable for the text colour for this sender
    final textColor = isMine
        ? isAdmin
              ? Colors.red
              : Theme.of(context).colorScheme.onPrimary
        : null;
    // Boolean variable for whether there is a photo to show
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    final hasBody = body.trim().isNotEmpty;

    // Column widget to put the photo above the message text
    return Column(
      // Line up the photo and message text on the left
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Show the photo and let the user open it
        if (hasImage)
          GestureDetector(
            // Open the larger photo when the preview is tapped
            onTap: () => _openImagePreview(context),
            // ClipRRect widget to round the photo corners
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AppImage(
                source: imageUrl!,
                // Keep the photo preview square inside the bubble
                width: 220,
                height: 220,
                fit: BoxFit.cover,
              ),
            ),
          ),
        // Add space if there is both text and a photo
        if (hasImage && hasBody) const SizedBox(height: 8),
        // Show the text only if it is not blank
        if (hasBody)
          Text(body, style: TextStyle(color: isAdmin ? Colors.red : textColor)),
      ],
    );
  }
}
