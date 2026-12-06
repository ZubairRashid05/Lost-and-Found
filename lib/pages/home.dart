import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/main.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/product_card.dart';

import '../widgets/product_page.dart';

// Class that shows the post feed, search bar, and filters
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // List variable for all lost posts
  List<Product> _allProducts = [];

  // List variable for posts that match the search and filters
  List<Product> _filteredProducts = [];
  // Integer variable for the number of grid columns
  int _crossAxisCount = 2;
  // String variable for the search text
  String _searchQuery = '';
  final _searchFocusNode = FocusNode();
  // String variable for the location filter, with All as the default
  String _selectedLocation = 'All';
  String _selectedCategory = 'All';
  String _selectedSubcategory = 'All';
  // Boolean variable for whether posts are loading
  bool _isLoading = false;

  // List variable for the location choices
  final List<String> _locations = [
    'All',
    'Library',
    'Business Building',
    'Science Building',
    'Energy & Research Building',
    'SIRC',
    'Shawenjigewining Hall',
    'Engineering Building',
    'Recreation Centre',
  ];

  // Map variable for subcategories for each category
  final Map<String, List<String>> _subcategories = {
    'All': ['All'],
    'Electronics': ['All', 'Phone', 'Laptop', 'Headphones', 'Other'],
    'Clothing': ['All', 'Shirt', 'Jacket', 'Pants', 'Shoes', 'Other'],
    'Accessories': ['All', 'Wallet', 'Keys', 'Watch', 'Other'],
    'Jewellery': ['All', 'Necklace', 'Ring', 'Bracelet', 'Other'],
    'Student Essentials': [
      'All',
      'Textbooks',
      'Notebooks',
      'Backpack',
      'Water Bottle',
      'Other',
    ],
    'Other': ['All', 'Other'],
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  // Refresh the account details before showing the navigation drawer
  Future<void> _refreshDrawerAccount() async {
    await UserService.refreshAccount();
    if (!mounted) return;
    setState(() {});
  }

  // Function to load posts and update the screen
  Future<void> _loadData() async {
    // Skip a new load if a refresh is already running
    if (_isLoading) return;

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      // List variable for the lost posts from Supabase
      final loadedProducts = await ProductService.getLostProducts();
      // Skip the result if the home page closed
      if (!mounted) return;
      setState(() {
        _allProducts = loadedProducts;
      });
      _applyFilter();
    } catch (e) {
      debugPrint("Error loading data: $e");
    } finally {
      // Remove the loading indicator once the request has finished
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Function to filter the posts
  void _applyFilter() {
    // String variable for the search text in lowercase
    final query = _searchQuery.toLowerCase();
    // List variable for posts that pass the filters
    final filteredProducts = _allProducts.where((product) {
      // Boolean variable for whether the title or description matches the search
      final matchesQuery =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query);

      // Boolean variable for whether the location matches or All is selected
      final matchesLocation =
          _selectedLocation == 'All' ||
          product.location.toLowerCase().contains(
            _selectedLocation.toLowerCase(),
          );

      // Boolean variable for whether the category matches or All is selected
      final matchesCategory =
          _selectedCategory == 'All' ||
          product.category.toLowerCase() == _selectedCategory.toLowerCase();

      // Boolean variable for whether the subcategory matches or All is selected
      final matchesSubcategory =
          _selectedSubcategory == 'All' ||
          product.subcategory.toLowerCase() ==
              _selectedSubcategory.toLowerCase();

      // Keep posts that pass the search and all selected filters
      return matchesQuery &&
          matchesLocation &&
          matchesCategory &&
          matchesSubcategory;
    }).toList();

    if (!mounted) return;
    setState(() => _filteredProducts = filteredProducts);
  }

  // Function to change grid view layout
  void _updateCrossAxisCount() {
    setState(() {
      _crossAxisCount = (_crossAxisCount % 3) + 1;
    });
  }

  // Function to open the filters
  Future<void> _showFilterDialog() async {
    // String variable for the location choice before Apply is tapped
    var temporaryLocation = _selectedLocation;
    var temporaryCategory = _selectedCategory;
    var temporarySubcategory = _selectedSubcategory;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // List variable for the subcategory choices for the selected category
            final subcategories =
                _subcategories[temporaryCategory] ?? const ['All'];

            return AlertDialog(
              // Title at the top of the filter dialog
              title: const Text('Filter products'),
              // Let the filter options scroll if the dialog is short on space
              content: SingleChildScrollView(
                // Column widget to stack the location and category filters
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: temporaryLocation,
                      isExpanded: true,
                      // Label the first filter as Location and show a pin icon
                      decoration: const InputDecoration(
                        labelText: 'Location',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                      items: _locations
                          .map(
                            (location) => DropdownMenuItem(
                              value: location,
                              child: Text(location),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        // Keep the location if no choice was made
                        if (value == null) return;
                        setDialogState(() => temporaryLocation = value);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: temporaryCategory,
                      isExpanded: true,
                      // Add a label and icon for the category filter
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: _subcategories.keys
                          .map(
                            (category) => DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        // Ignore an empty selection
                        // Reset the subcategory to All when the category changes
                        if (value == null) return;
                        setDialogState(() {
                          temporaryCategory = value;
                          temporarySubcategory = 'All';
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey(temporaryCategory),
                      initialValue: subcategories.contains(temporarySubcategory)
                          ? temporarySubcategory
                          : 'All',
                      isExpanded: true,
                      // Add a label and icon for the subcategory filter
                      decoration: const InputDecoration(
                        labelText: 'Subcategory',
                        prefixIcon: Icon(Icons.label_outline),
                      ),
                      items: subcategories
                          .map(
                            (subcategory) => DropdownMenuItem(
                              value: subcategory,
                              child: Text(subcategory),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        // Change the subcategory only if one was picked
                        if (value == null) return;
                        setDialogState(() => temporarySubcategory = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Set all filters to All
                    setState(() {
                      _selectedLocation = 'All';
                      _selectedCategory = 'All';
                      _selectedSubcategory = 'All';
                    });
                    _applyFilter();
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Clear'),
                ),
                FilledButton(
                  onPressed: () {
                    // Apply the selected filters
                    setState(() {
                      _selectedLocation = temporaryLocation;
                      _selectedCategory = temporaryCategory;
                      _selectedSubcategory = temporarySubcategory;
                    });
                    _applyFilter();
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Function to display dialog with contact details and office location
  void _showCampusSecurityDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        // Row widget for the location icon and dialog title
        title: const Row(
          children: [
            Icon(Icons.location_on, color: Colors.lightBlueAccent),
            SizedBox(width: 8),
            Expanded(child: Text("Box Location", maxLines: 2, softWrap: true)),
          ],
        ),
        // Column widget to put the address under the question
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          // Line up the box location text on the left
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Where to find the Lost and Found Box?",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 4),
            Text("First floor of the library, near the scanner."),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  // Function to display dialog with app guidelines
  void _showHelpFaqDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        // Row widget for the help icon and title
        title: const Row(
          children: [
            Icon(Icons.help_outline, color: Colors.lightBlueAccent),
            SizedBox(width: 8),
            Text("Help & Guidelines"),
          ],
        ),
        // Column widget to stack the lost and found instructions
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          // Line up both help sections on the left
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "1. Found an item?",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              "Post it on the Create page or drop it at lost and found box.",
            ),
            SizedBox(height: 8),
            Text(
              "2. Lost an item?",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              "Search the campus lost and found box or search on the Home screen.",
            ),
            SizedBox(height: 8),
            Text(
              "3. How to claim?",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text("Claim by conversing with the finder or admin"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Got it"),
          ),
        ],
      ),
    );
  }

  @override
  // Show the home feed, search box, filters, and navigation menu
  Widget build(BuildContext context) {
    // Boolean variable for whether the theme is dark
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = UserService.currentUser;
    // String variable for the user's email or guest label
    final userEmail = currentUser?.email ?? 'Guest user';
    // String variable for the username or guest label
    final userUsername = currentUser?.username.isNotEmpty == true
        ? currentUser!.username
        : 'Guest';

    // Scaffold widget for the feed, top bar, and side menu
    return Scaffold(
      // Reload the signed-in user's details whenever the drawer opens
      onDrawerChanged: (isOpened) {
        if (isOpened) _refreshDrawerAccount();
      },
      // AppBar widget for the app title and grid button
      appBar: AppBar(
        title: const Text("Lost & Found"),
        actions: [
          // Toggle grid layout
          IconButton(
            icon: Icon(Icons.view_column),
            onPressed: _updateCrossAxisCount,
            tooltip: 'Change Grid View',
          ),
        ],
      ),

      // Navigation Drawer
      drawer: Drawer(
        // ListView widget so the side menu can scroll
        child: ListView(
          children: [
            SizedBox(
              height: 120,
              child: DrawerHeader(
                decoration: BoxDecoration(
                  color: isDark ? Colors.black26 : Colors.lightBlueAccent,
                ),
                // Row widget for the avatar beside the user details
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: isDark
                          ? Colors.lightBlueAccent
                          : Colors.white,
                      child: Icon(
                        Icons.person,
                        size: 36,
                        color: isDark ? Colors.white : Colors.lightBlueAccent,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      // Column widget to stack the username and email
                      child: Column(
                        // Center the user details vertically beside the avatar
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userUsername,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            userEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Dark Mode Toggle Switch
            ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (context, currentMode, child) {
                // Boolean variable for the state of the dark mode switch
                final isDarkMode = currentMode == ThemeMode.dark;
                return SwitchListTile(
                  title: const Text("Dark Mode"),
                  secondary: Icon(
                    isDarkMode ? Icons.dark_mode : Icons.light_mode,
                    color: isDarkMode ? Colors.white : Colors.lightBlueAccent,
                  ),
                  value: isDarkMode,
                  // Save the new theme choice for the whole app
                  onChanged: (bool value) {
                    themeNotifier.value = value
                        ? ThemeMode.dark
                        : ThemeMode.light;
                  },
                );
              },
            ),

            const Divider(),

            ListTile(
              leading: const Icon(
                Icons.location_on,
                color: Colors.lightBlueAccent,
              ),
              title: const Text("Location"),
              subtitle: const Text("Where to pick up lost items"),
              // Close the menu before showing the box location
              onTap: () {
                Navigator.pop(context);
                _showCampusSecurityDialog(context);
              },
            ),

            ListTile(
              leading: const Icon(
                Icons.help_outline,
                color: Colors.lightBlueAccent,
              ),
              title: const Text("Help & Guidelines"),
              subtitle: const Text("How to report & claim items"),
              // Close the menu before opening the help dialog
              onTap: () {
                Navigator.pop(context);
                _showHelpFaqDialog(context);
              },
            ),

            // Show different options for guests and signed-in users
            if (currentUser == null) ...[
              const Divider(),
              ListTile(
                leading: const Icon(Icons.login, color: Colors.lightBlueAccent),
                title: const Text('Sign In'),
                // Open sign-in from the guest menu
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, AppRoutes.login);
                },
              ),
            ] else ...[
              ListTile(
                leading: const Icon(
                  Icons.settings_outlined,
                  color: Colors.lightBlueAccent,
                ),
                title: const Text("Profile Settings"),
                // Open settings and reload the feed when the user comes back
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const Settings()),
                  );
                  if (mounted) {
                    setState(() {});
                    await _loadData();
                  }
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text(
                  "Sign Out",
                  style: TextStyle(color: Colors.redAccent),
                ),
                // Sign out and go back to login
                onTap: () async {
                  Navigator.pop(context);
                  await UserService.signOut();
                  if (!context.mounted) return;
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.login,
                    (route) => false,
                  );
                },
              ),
            ],
          ],
        ),
      ),

      // Reload the latest lost posts when the user pulls down
      body: RefreshIndicator(
        onRefresh: _loadData,
        // Scroll the search row and post grid together
        child: SingleChildScrollView(
          // Let the user pull down to refresh even with a short list
          physics: const AlwaysScrollableScrollPhysics(),
          // Column widget to put the search row above the posts
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search and product filters in one row
              Padding(
                // Space around the search and filter row
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    // Expanded widget to give the search box the space beside the filter button
                    Expanded(
                      child: TextField(
                        focusNode: _searchFocusNode,
                        onTapOutside: (_) => _searchFocusNode.unfocus(),
                        onChanged: (value) {
                          // Run the search again when the text changes
                          _searchQuery = value;
                          _applyFilter();
                        },
                        // Give the search box a search icon and a theme colour
                        decoration: InputDecoration(
                          hintText: "Search items...",
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: isDark
                              ? Colors.grey.shade900
                              : Colors.blueGrey.shade50,
                          // Space above and below the text inside the search field
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    // Small gap between the search box and filter button
                    const SizedBox(width: 8),
                    OutlinedButton(
                      // Open the filter dialog when the filter button is tapped
                      onPressed: _showFilterDialog,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        // Remove the extra side padding from the filter button
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                        shape: RoundedRectangleBorder(
                          // Use rounded corners to match the search box
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Icon(
                        size: 30,
                        _selectedLocation == 'All' &&
                                _selectedCategory == 'All' &&
                                _selectedSubcategory == 'All'
                            ? Icons.filter_list_off
                            : Icons.filter_list_outlined,
                      ),
                    ),
                  ],
                ),
              ),

              // Products Grid
              SafeArea(
                // Show the spinner, empty state, or post grid in the same spot
                child: _isLoading && _allProducts.isEmpty
                    ? const Padding(
                        // Space around the loading spinner
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _filteredProducts.isEmpty
                    ? Padding(
                        // Space around the empty results message
                        padding: const EdgeInsets.all(40.0),
                        child: Center(
                          // Column widget for the icon above the empty results text
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 60,
                                color: isDark
                                    ? Colors.white38
                                    : Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "No matching items found",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: isDark
                                      ? Colors.white70
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Padding(
                        // Space between the post grid and the sides of the screen
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        // Create a card for each post that matches the filters
                        child: GridView.builder(
                          // Fit the grid to its cards and let the outer page handle scrolling
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _filteredProducts.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                // Use the selected number of columns and leave a gap between cards
                                crossAxisCount: _crossAxisCount,
                                crossAxisSpacing: 12.0,
                                mainAxisSpacing: 12.0,
                                childAspectRatio: _crossAxisCount == 1
                                    ? 2.1
                                    : (_crossAxisCount == 2 ? 0.78 : 0.65),
                              ),
                          itemBuilder: (context, index) {
                            // Product variable for the post for this grid card
                            final product = _filteredProducts[index];
                            return GestureDetector(
                              // Open the post details when the card is tapped
                              onTap: () => showProductDetails(product),
                              child: ProductCard(product: product),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Function to display the details for the selected product
  void showProductDetails(Product product) {
    _searchFocusNode.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ProductPage(product: product),
      ),
    );
  }
}
