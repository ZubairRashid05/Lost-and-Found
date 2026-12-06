import 'package:flutter/material.dart';
import 'package:lost_and_found/model/draft.dart';
import 'package:lost_and_found/widgets/draft_product_card.dart';

// Class that shows the unfinished posts saved on this device
class DraftPage extends StatefulWidget {
  const DraftPage({super.key});

  @override
  State<DraftPage> createState() => _DraftPageState();
}

// Class that holds the drafts and loading status
class _DraftPageState extends State<DraftPage> {
  // List variable for the saved drafts shown here
  List<RequestDraft> drafts = [];
  // Boolean variable for whether drafts are loading
  bool isLoading = true;
  // String variable for the error shown if loading fails
  String? errorMessage;

  // Function to load drafts on initialization
  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  // Function to load the drafts
  Future<void> _loadDrafts() async {
    try {
      // List variable for the drafts loaded from this device
      final loadedDrafts = await DraftStorage.load();
      // Skip the update if the page closed
      if (!mounted) return;
      // Update the state with the loaded drafts
      setState(() {
        drafts = loadedDrafts;
        isLoading = false;
      });
    } catch (e) {
      // Show an error if drafts fail to load
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  // Function to delete drafts
  Future<void> _deleteDraft(RequestDraft draft) async {
    // Delete the draft from local storage and update the state
    await DraftStorage.delete(draft.id);
    // Reload drafts after deleting if the page is open
    if (!mounted) return;
    await _loadDrafts();
  }

  // Function to build the draft page
  @override
  Widget build(BuildContext context) {
    // Scaffold widget for the drafts screen
    return Scaffold(
      // AppBar widget for the Drafts title
      appBar: AppBar(title: const Text('Drafts')),
      // Use the same page layout for loading, errors, and saved drafts
      body: _buildBody(),
    );
  }

  // Function to build the body of the draft page
  Widget _buildBody() {
    // If the page is loading, show a loading indicator
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Show the error if loading failed
    if (errorMessage != null) {
      return Center(child: Text('Could not load drafts: $errorMessage'));
    }

    // If there are no drafts, show a message
    if (drafts.isEmpty) {
      return const Center(child: Text('No saved drafts yet.'));
    }

    // Otherwise, show the list of drafts
    return ListView(
      // Space between the draft cards and the screen edges
      padding: const EdgeInsets.all(16),
      children: [
        // Iterating through all drafts
        for (var draft in drafts)
          Padding(
            // Leave a gap below each draft card
            padding: const EdgeInsets.only(bottom: 10),
            // Create a card for each draft
            child: DraftProductCard(
              draft: draft,
              // Remove this draft when the card's Delete button is tapped
              onDelete: () => _deleteDraft(draft),
              // Send the selected draft back to the post form
              onTap: () => Navigator.pop(context, draft),
            ),
          ),
      ],
    );
  }
}
