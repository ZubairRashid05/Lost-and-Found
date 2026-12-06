import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lost_and_found/model/draft.dart';
import 'package:lost_and_found/widgets/app_image.dart';

// Class that shows a draft preview
class DraftProductCard extends StatelessWidget {
  const DraftProductCard({
    super.key,
    required this.draft,
    required this.onDelete,
    required this.onTap,
  });

  // RequestDraft variable for the draft shown on the card
  final RequestDraft draft;
  // VoidCallback variable for what to run if Delete is tapped
  final VoidCallback onDelete;
  final VoidCallback onTap;

  // Function to show a draft and its photo
  @override
  Widget build(BuildContext context) {
    // Boolean variable for whether the first draft photo still exists
    final hasImage =
        draft.imagePath != null && File(draft.imagePath!).existsSync();

    // Card widget for one saved draft
    return Card(
      // Get the draft info and fill in the card
      clipBehavior: Clip.antiAlias,
      // ListTile widget for the draft photo, text, and delete button
      child: ListTile(
        // Space around the contents of the draft tile
        contentPadding: const EdgeInsets.all(10),
        // SizedBox widget to keep the draft thumbnail square
        leading: SizedBox(
          width: 72,
          height: 72,
          // Show the saved photo or a draft icon
          child: hasImage
              ? AppImage(source: draft.imagePath!, fit: BoxFit.cover)
              : const ColoredBox(
                  color: Color(0xFFEAF5FA),
                  child: Icon(Icons.drafts_outlined, size: 32),
                ),
        ),
        title: Text(
          // Use a default title if the draft has no title
          draft.title.isEmpty ? 'Untitled draft' : draft.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          draft.description.isEmpty ? 'No description yet' : draft.description,
          // Show up to two lines of the draft description
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        // Put the delete button at the end of the tile
        trailing: IconButton(
          tooltip: 'Delete draft',
          icon: const Icon(Icons.delete_outline),
          // Delete the draft using the action from the drafts page
          onPressed: onDelete,
        ),
        // Open the draft when the user taps the card
        onTap: onTap,
      ),
    );
  }
}
