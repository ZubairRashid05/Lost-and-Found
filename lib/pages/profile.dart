import 'package:flutter/material.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/widgets/product_card.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/pages/create.dart';

// Class that shows the signed-in user's details and posts
class Profile extends StatefulWidget {
  const Profile({super.key});

  @override
  State<Profile> createState() => _Profile();
}

class _Profile extends State<Profile> {
  // List variable for the user's posts
  List<Product> products = [];
  // Boolean variable for whether posts are loading
  bool isLoading = true;
  final Set<String> _deletingPostIds = {};

  @override
  void initState() {
    super.initState();
    loadData();
  }

  // Function to load the posts created by this user
  Future<void> loadData() async {
    try {
      final loadedProducts = await ProductService.getCurrentUserProducts();
      // Show lost posts first, newest in each group
      loadedProducts.sort((a, b) {
        // When the found statuses differ, put the lost post first
        if (a.isFound != b.isFound) {
          return a.isFound ? 1 : -1;
        }

        // DateTime variable for the first post's update time or a default old date
        final aUpdated = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bUpdated = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bUpdated.compareTo(aUpdated);
      });

      // Update the list if the profile is still open
      if (mounted) {
        setState(() {
          products = loadedProducts;
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading data: $e");
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> _deletePost(Product product) async {
    final id = product.id;
    if (id == null || _deletingPostIds.contains(id)) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text(
          'This will permanently delete your post. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor:
                  Theme.of(dialogContext).brightness == Brightness.dark
                  ? Colors.white
                  : null,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted || _deletingPostIds.contains(id)) {
      return;
    }

    setState(() => _deletingPostIds.add(id));
    try {
      await ProductService.deleteProduct(id);
      if (!mounted) return;

      setState(() => products.removeWhere((post) => post.id == id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted successfully.')),
      );
      await loadData();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete post: $error')));
    } finally {
      if (mounted) setState(() => _deletingPostIds.remove(id));
    }
  }

  // Function to show the user information, settings button, and posts
  @override
  Widget build(BuildContext context) {
    // Boolean variable for whether the theme is dark
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = UserService.currentUser;
    // String variable for the user's email or a fallback label
    final email = currentUser?.email ?? '';
    final userEmail = email.isEmpty ? 'No email found' : email;
    final userUsername = currentUser?.username.isNotEmpty == true
        ? currentUser!.username
        : 'No username found';

    // Scaffold widget for the profile screen
    return Scaffold(
      // AppBar widget for the profile title
      appBar: AppBar(title: const Text("Your Profile")),
      // RefreshIndicator widget to reload posts when the user pulls down
      body: RefreshIndicator(
        onRefresh: loadData,
        child: ListView(
          // Allow pull-to-refresh even if there are only a few posts
          physics: const AlwaysScrollableScrollPhysics(),
          // Space at the top and sides of the profile list
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          children: [
            // Profile User Info Card
            Container(
              // Space inside the user info card
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                // Round the corners of the profile card
                borderRadius: BorderRadius.circular(12),
              ),
              // Row widget for the avatar, user info, and settings button
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.lightBlueAccent.shade700,
                    child: Icon(Icons.person, size: 20, color: Colors.white),
                  ),
                  // Space between the avatar and user info
                  const SizedBox(width: 16),
                  // Let the user info fill the space between the avatar and settings button
                  Expanded(
                    // Column widget to put the email under the username
                    child: Column(
                      // Line up the username and email on the left
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userUsername,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        Text(
                          userEmail,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    // Open settings from the profile card
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const Settings(),
                        ),
                      );
                      // Refresh the profile after the user returns from settings
                      if (mounted) {
                        setState(() {});
                        await loadData();
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: isDark ? Colors.grey.shade800 : null),
            const SizedBox(height: 16),
            Text(
              "Your posts",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 16),
            isLoading
                ? const Padding(
                    // Space above and below the loading spinner
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : products.isEmpty
                ? Padding(
                    // Space above and below the message for an empty list
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        "You haven't posted any items yet.",
                        style: TextStyle(
                          color: isDark ? Colors.white60 : Colors.black54,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  )
                : SafeArea(
                    // Scroll view for the user's posts
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      // Column widget to stack the post cards
                      child: Column(
                        spacing: 15,
                        children: [
                          // Add a card for each post owned by this user
                          for (var x in products)
                            // Stack widget to put post actions on top of its card
                            Stack(
                              children: [
                                ProductCard(product: x),
                                Positioned(
                                  top: 8,
                                  right: x.isFound ? 8 : 80,
                                  child: ElevatedButton(
                                    onPressed: x.id == null ||
                                            _deletingPostIds.contains(x.id)
                                        ? null
                                        : () => _deletePost(x),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 5,
                                        horizontal: 15,
                                      ),
                                    ),
                                    child: const Text(
                                      "Delete",
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                                // Offer editing while the item is still marked as lost
                                if (!x.isFound)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: ElevatedButton(
                                      // Open this post in the edit form
                                      onPressed: _deletingPostIds.contains(x.id)
                                          ? null
                                          : () async {
                                              // Boolean variable for whether the edit screen changed the post
                                              final didUpdate =
                                                  await Navigator.push<bool>(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          Request(productToEdit: x),
                                                    ),
                                                  );

                                              // Reload the posts if the edit page reports a change
                                              if (didUpdate == true && mounted) {
                                                await loadData();
                                              }
                                            },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                      ),
                                      child: const Text(
                                        "Edit",
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
