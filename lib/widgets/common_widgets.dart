import 'package:flutter/material.dart';

// Class that provides a reusable search box for list pages
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.value = '',
  });

  // String variable for the hint in an empty search box
  final String hintText;
  // String variable for the search text that controls the clear button
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    // TextField widget with a search icon and a clear button
    return TextField(
      // Send changes in search text back to the page
      onChanged: onChanged,
      // Prevent the device password manager from treating searches as login fields
      autofillHints: const <String>[],
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search),
        // Show Clear only when the search has text
        suffixIcon: value.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.clear),
                // Clear the search by sending an empty string
                onPressed: () => onChanged(''),
              ),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

// Class that shows when there are no results
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    // Center the empty message in the available space
    return Center(child: Text(message));
  }
}

// Class that shows a spinner while data is loading
class AppLoadingState extends StatelessWidget {
  const AppLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    // Center the loading spinner in the available space
    return const Center(child: CircularProgressIndicator());
  }
}

// Class that shows an error and optional retry
class AppErrorState extends StatelessWidget {
  const AppErrorState({super.key, required this.message, this.onRetry});

  // String variable for the error text
  final String message;
  // VoidCallback variable for what to run if Retry is tapped
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // Center the error message and its controls
    return Center(
      // Column widget for the error icon, text, and retry button
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 42),
          // Space between the error icon and text
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          // Show Retry if a retry action was given
          if (onRetry != null) ...[
            // Space above the retry button
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ],
      ),
    );
  }
}

// Function to ask for confirmation
Future<bool> showAppConfirmationDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  Color? confirmColor,
  Color? confirmForegroundColor,
}) async {
  return await showDialog<bool>(
        context: context,
        // AlertDialog widget for the message and confirmation buttons
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              // Close the dialog and return false on Cancel
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              // Close the dialog and return true on confirmation
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: confirmColor,
                foregroundColor: confirmForegroundColor,
              ),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ) ??
      false;
}
