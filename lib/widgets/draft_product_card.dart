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
    // List variable for the draft photos that still exist on the device
    final imagePaths = [draft.imagePath, draft.imagePath2]
        .whereType<String>()
        .where((path) => path.isNotEmpty && File(path).existsSync())
        .toList();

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
          child: imagePaths.isEmpty
              ? const ColoredBox(
                  color: Color(0xFFEAF5FA),
                  child: Icon(Icons.drafts_outlined, size: 32),
                )
              : imagePaths.length == 1
              ? AppImage(source: imagePaths.first, fit: BoxFit.cover)
              : Row(
                  children: [
                    Expanded(
                      child: AppImage(source: imagePaths[0], fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: AppImage(source: imagePaths[1], fit: BoxFit.cover),
                    ),
                  ],
                ),
        ),
        title: Text(
          // Use a default title if the draft has no title
          draft.title.isEmpty ? 'Untitled draft' : draft.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detail(
                'Description',
                draft.description.isEmpty
                    ? 'No description yet'
                    : draft.description,
                maxLines: 2,
              ),
              _detail('Category', draft.category ?? 'Not selected'),
              _detail('Subcategory', draft.subcategory ?? 'Not selected'),
              _detail('Location', draft.location ?? 'No location'),
            ],
          ),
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

  // Function to show one saved draft detail with its label
  Widget _detail(String label, String value, {int maxLines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      '$label: $value',
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12),
    ),
  );
}
