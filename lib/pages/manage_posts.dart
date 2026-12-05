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

class ManagePostsPage extends StatefulWidget {
  const ManagePostsPage({super.key});

  @override
  State<ManagePostsPage> createState() => _ManagePostsPageState();
}

class _ManagePostsPageState extends State<ManagePostsPage> {
  List<Product> _products = [];
  bool _isLoading = true;
  bool _hasLoaded = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    final isInitialLoad = !_hasLoaded;
    if (isInitialLoad && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final products = await ProductService.getAllProducts();
      await _preloadProductImages(products);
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

  Future<void> _preloadProductImages(List<Product> products) async {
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

  List<Product> get _filteredProducts {
    final query = _searchQuery.trim().toLowerCase();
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

  void _sortProducts() {
    _products.sort((a, b) {
      if (a.isFound != b.isFound) {
        return a.isFound ? 1 : -1;
      }

      final aUpdated = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bUpdated = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bUpdated.compareTo(aUpdated);
    });
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete post?',
      message: 'Delete "${product.name}" permanently?',
      confirmLabel: 'Delete',
      confirmColor: Colors.red,
    );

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

  Future<void> _setProductFoundStatus(Product product, bool isFound) async {
    if (product.id == null || product.isFound == isFound) return;

    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: isFound ? 'Mark item as found?' : 'Mark item as lost?',
      message: isFound
          ? 'Are you sure you want to mark "${product.name}" as found? The owner will receive an automatic message.'
          : 'Are you sure you want to mark "${product.name}" as lost?',
      confirmLabel: 'Yes',
    );

    if (!confirmed) return;

    try {
      await ProductService.updateProductAsAdmin(product.id!, {
        'is_found': isFound,
      });
      if (isFound) await _sendFoundMessage(product);

      if (!mounted) return;
      setState(() {
        final index = _products.indexWhere((item) => item.id == product.id);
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

  Future<void> _sendFoundMessage(Product product) async {
    final admin = UserService.currentUser;
    final ownerId = product.userId;
    final productId = product.id;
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

  @override
  Widget build(BuildContext context) {
    if (!UserService.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const Center(child: Text('Admin access required.')),
      );
    }

    final products = _filteredProducts;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Posts'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(68),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: AppSearchField(
                hintText: 'Search posts...',
                value: _searchQuery,
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),
        ),
        drawer: Drawer(
          child: ListView(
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
                onTap: _signOut,
              ),
            ],
          ),
        ),
        body: _isLoading
            ? const AppLoadingState()
            : products.isEmpty
            ? AppEmptyState(
                message: _searchQuery.isEmpty
                    ? 'No posts found.'
                    : 'No matching posts found.',
              )
            : SafeArea(
                child: RefreshIndicator(
                  onRefresh: _loadPosts,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return _KeepAlivePost(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: () => showProductDetails(product),
                              child: ProductCard(product: product),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _deleteProduct(product),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.red,
                                    ),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Delete'),
                                  ),
                                  ElevatedButton.icon(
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

  void showProductDetails(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ProductPage(product: product),
      ),
    );
  }
}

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
