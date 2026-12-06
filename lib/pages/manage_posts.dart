import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/services/conversation_service.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/app_image.dart';
import 'package:lost_and_found/widgets/product_card.dart';
import 'package:lost_and_found/widgets/common_widgets.dart';

import '../widgets/product_page.dart';

// Class that shows admin post tools
class ManagePostsPage extends StatefulWidget {
  const ManagePostsPage({super.key});

  @override
  State<ManagePostsPage> createState() => _ManagePostsPageState();
}

class _ManagePostsPageState extends State<ManagePostsPage> {
  // List variable for all posts shown to the admin
  List<Product> _products = [];
  // Boolean variable for whether the first load is running
  bool _isLoading = true;
  // Boolean variable for whether posts have already loaded
  bool _hasLoaded = false;
  // String variable for the post search text
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  // Function to load posts and their photos
  Future<void> _loadPosts() async {
    final isInitialLoad = !_hasLoaded;
    // Show the full loading spinner only for the initial load
    if (isInitialLoad && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final products = await ProductService.getAllProducts();
      await _preloadProductImages(products);
      // Show posts only if the page is still open
      if (!mounted) return;
      setState(() {
        _products = products;
        _sortProducts();
        _hasLoaded = true;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load posts: $error');
    }
  }

  // Function to load photos before the cards appear
  Future<void> _preloadProductImages(List<Product> products) async {
    // Set variable for unique photo links to load early
    final imageUrls = products
        .map((product) => product.imageUrl.trim())
        .where((url) => url.isNotEmpty && url.startsWith('http'))
        .toSet();

    await Future.wait(
      imageUrls.map(
        (url) => precacheImage(
          AppImage.providerFor(url),
          context,
        ).catchError((_) {}),
      ),
    );
  }

  // Function to filter the posts by the search text
  List<Product> get _filteredProducts {
    // String variable for the search text in lowercase with spaces trimmed
    final query = _searchQuery.trim().toLowerCase();
    // Show the full list when the search box is empty
    if (query.isEmpty) return _products;

    return _products.where((product) {
      return [
        product.name,
        product.description,
        product.category,
        product.subcategory,
        product.username,
        product.location,
      ].any((value) => value.toLowerCase().contains(query));
    }).toList();
  }

  // Function to sort lost items first, then newest updates
  void _sortProducts() {
    _products.sort((a, b) {
      // Put the lost post first if their statuses differ
      if (a.isFound != b.isFound) {
        return a.isFound ? 1 : -1;
      }

      // DateTime variable for the first post's update time or a default old date
      final aUpdated = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bUpdated = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bUpdated.compareTo(aUpdated);
    });
  }

  // Function to ask for confirmation and delete the chosen post
  Future<void> _deleteProduct(Product product) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete post?',
      message: 'Delete "${product.name}" permanently?',
      confirmLabel: 'Delete',
      confirmColor: isDark ? Colors.red.shade700 : Colors.red,
      confirmForegroundColor: isDark ? Colors.white : null,
    );

    // Stop if cancelled or the post Id is missing
    if (!confirmed || product.id == null) return;

    try {
      await ProductService.deleteProductAsAdmin(product.id!);
      if (!mounted) return;
      setState(() => _products.removeWhere((item) => item.id == product.id));
      _showMessage('Post deleted.');
    } catch (error) {
      _showMessage('Could not delete post: $error');
    }
  }

  // Function to confirm and change the found status
  Future<void> _setProductFoundStatus(Product product, bool isFound) async {
    // Skip if the Id is missing or the status is already set
    if (product.id == null || product.isFound == isFound) return;

    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: isFound ? 'Mark item as found?' : 'Mark item as lost?',
      message: isFound
          ? 'Are you sure you want to mark "${product.name}" as found? The owner will receive an automatic message.'
          : 'Are you sure you want to mark "${product.name}" as lost?',
      confirmLabel: 'Yes',
    );

    // Keep the old status if the admin cancels the change
    if (!confirmed) return;

    try {
      await ProductService.updateProductAsAdmin(product.id!, {
        'is_found': isFound,
      });
      // Notify the owner when the post is marked as found
      if (isFound) await _sendFoundMessage(product);

      if (!mounted) return;
      setState(() {
        // Integer variable for the changed post's position in the list
        final index = _products.indexWhere((item) => item.id == product.id);
        // Update the card if it is still in the list
        if (index != -1) {
          _products[index] = product.copyWith(
            isFound: isFound,
            updatedAt: DateTime.now().toUtc(),
          );
          _sortProducts();
        }
      });
      _showMessage(
        isFound
            ? 'Item marked as found and the owner was notified.'
            : 'Item changed back to lost.',
      );
    } catch (error) {
      _showMessage(
        'Could not mark item as ${isFound ? 'found' : 'lost'}: $error',
      );
    }
  }

  // Function to message the post owner as the admin
  Future<void> _sendFoundMessage(Product product) async {
    // UserProfile variable for the admin sending the message
    final admin = UserService.currentUser;
    final ownerId = product.userId;
    final productId = product.id;
    // Skip the message if an Id is missing
    if (admin == null || ownerId == null || productId == null) return;

    final conversationId = await ConversationService.getOrCreate(
      currentUserId: admin.id,
      otherUserId: ownerId,
      productId: productId,
    );

    await ConversationService.sendMessage(
      conversationId: conversationId,
      senderId: admin.id,
      body:
          'Good news! Your item, "${product.name}", has been found. Please message what preferred time you would like to pick it up.',
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Function to sign out and return to the login screen
  Future<void> _signOut() async {
    Navigator.pop(context);
    await UserService.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.login,
      (route) => false,
    );
  }

  // Function to show the admin post tools
  @override
  Widget build(BuildContext context) {
    // Show an access message for regular users
    if (!UserService.isAdmin) {
      // Scaffold widget for the admin access message
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const Center(child: Text('Admin access required.')),
      );
    }

    // List variable for posts that match the search
    final products = _filteredProducts;
    return Theme(
      data: Theme.of(context),
      // Scaffold widget for the admin post list and menu
      child: Scaffold(
        // AppBar widget for the title and search field
        appBar: AppBar(
          title: const Text('Manage Posts'),
          bottom: PreferredSize(
            // Reserve space under the title for search
            preferredSize: const Size.fromHeight(68),
            child: Padding(
              // Space below the search box and along its sides
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: AppSearchField(
                hintText: 'Search posts...',
                value: _searchQuery,
                // Run the post search again when the text changes
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),
        ),
        drawer: Drawer(
          // ListView widget so the admin menu can scroll
          child: ListView(
            // Remove extra space above the drawer header
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 120,
                child: DrawerHeader(
                  decoration: BoxDecoration(color: Colors.lightBlueAccent),
                  child: const Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      'Admin Panel',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Profile Settings'),
                // Open settings and refresh the posts when it closes
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const Settings()),
                  );
                  if (mounted) await _loadPosts();
                },
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeNotifier,
                builder: (context, currentMode, child) {
                  final isDarkMode = currentMode == ThemeMode.dark;
                  return SwitchListTile(
                    title: const Text('Dark Mode'),
                    secondary: Icon(
                      isDarkMode ? Icons.dark_mode : Icons.light_mode,
                    ),
                    value: isDarkMode,
                    // Update the app theme when the admin flips the switch
                    onChanged: (value) {
                      themeNotifier.value = value
                          ? ThemeMode.dark
                          : ThemeMode.light;
                    },
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text(
                  'Sign Out',
                  style: TextStyle(color: Colors.redAccent),
                ),
                // Sign out from the admin menu
                onTap: _signOut,
              ),
            ],
          ),
        ),
        // Show a spinner, an empty message, or the post list
        body: _isLoading
            ? const AppLoadingState()
            : products.isEmpty
            ? AppEmptyState(
                message: _searchQuery.isEmpty
                    ? 'No posts found.'
                    : 'No matching posts found.',
              )
            : SafeArea(
                // RefreshIndicator widget to reload posts when the user pulls down
                child: RefreshIndicator(
                  onRefresh: _loadPosts,
                  // ListView widget for the post cards and their buttons
                  child: ListView.separated(
                    // Space around the admin post list
                    padding: const EdgeInsets.all(16),
                    itemCount: products.length,
                    // Leave a gap between post cards
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      // Product variable for the post for this row
                      final product = products[index];
                      return _KeepAlivePost(
                        // Column widget to keep each post above its action buttons
                        child: Column(
                          children: [
                            GestureDetector(
                              // Open the full post when its card is tapped
                              onTap: () => showProductDetails(product),
                              child: ProductCard(product: product),
                            ),
                            Padding(
                              // Space between the post card and its buttons
                              padding: const EdgeInsets.only(top: 5),
                              // Row widget to put Delete and the status button on opposite sides
                              child: Row(
                                // Put the two admin buttons at opposite ends of the row
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton.icon(
                                    // Start the delete flow for this post
                                    onPressed: () => _deleteProduct(product),
                                    style: TextButton.styleFrom(
                                      foregroundColor:
                                          Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.red.shade400
                                          : Colors.red,
                                    ),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Delete'),
                                  ),
                                  ElevatedButton.icon(
                                    // Change the post to the opposite found status
                                    onPressed: () => _setProductFoundStatus(
                                      product,
                                      !product.isFound,
                                    ),
                                    label: Text(
                                      product.isFound
                                          ? 'Mark as Lost'
                                          : 'Mark as Found',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: product.isFound
                                          ? Colors.deepOrangeAccent
                                          : Colors.green,
                                      foregroundColor: Colors.white,
                                      minimumSize: Size.zero,
                                      // Space inside the lost or found status button
                                      padding: const EdgeInsets.fromLTRB(
                                        10,
                                        10,
                                        15,
                                        10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(26),
                                      ),
                                    ),
                                    icon: Icon(
                                      product.isFound
                                          ? Icons.not_interested_sharp
                                          : Icons.check_circle_outline,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }

  // Function to open the full details for the selected post
  void showProductDetails(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ProductPage(product: product),
      ),
    );
  }
}

// Class that keeps the card loaded off screen
class _KeepAlivePost extends StatefulWidget {
  final Widget child;

  const _KeepAlivePost({required this.child});

  @override
  State<_KeepAlivePost> createState() => _KeepAlivePostState();
}

class _KeepAlivePostState extends State<_KeepAlivePost>
    with AutomaticKeepAliveClientMixin<_KeepAlivePost> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
