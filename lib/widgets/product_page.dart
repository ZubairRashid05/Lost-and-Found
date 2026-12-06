import 'package:flutter/material.dart';
import 'package:lost_and_found/app_routes.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/pages/chat_page.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/app_image.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

// Class that displays full item details
class ProductPage extends StatefulWidget {
  // Product variable for the post shown on this page
  final Product product;

  const ProductPage({super.key, required this.product});

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  // Integer variable for the current photo number
  int _activePageIndex = 0;
  bool _checkingPost = false;

  // Function to open a chat with the post owner
  Future<void> _messageOwner() async {
    if (_checkingPost) return;

    // UserProfile variable for the user viewing the post
    final currentUser = UserService.currentUser;
    final ownerId = widget.product.userId;
    final productId = widget.product.id;

    // Ask the user to sign in before starting a chat
    if (currentUser == null) {
      // Ask the user to sign in if the page is open
      if (!mounted) return;
      Navigator.pop(context);
      Navigator.pushNamed(context, AppRoutes.login);
      return;
    }

    // Stop if the owner Id or post Id is missing
    if (productId == null) {
      _showMessage('This post is no longer available.');
      return;
    }
    if (ownerId == null) {
      _showMessage('This product does not have an owner yet.');
      return;
    }

    // Stop the user from starting a chat with themselves
    if (ownerId == currentUser.id) {
      _showMessage('You cannot message yourself.');
      return;
    }

    setState(() => _checkingPost = true);
    try {
      final isFound = await ProductService.getFoundStatus(productId);
      if (!mounted) return;

      if (isFound == null) {
        _showMessage('This post is no longer available. It may have been deleted.');
        return;
      }
      if (isFound) {
        _showMessage('This item has already been marked as found.');
        return;
      }

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(otherUserId: ownerId, productId: productId),
        ),
      );
    } catch (error) {
      _showMessage(
        UserService.isConnectionError(error)
            ? UserService.connectionErrorMessage
            : 'Could not check this post. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _checkingPost = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Function to open the built-in PhotoView gallery
  void _openFullscreenViewer(
    BuildContext context,
    List<String> imageUrls,
    int initialIndex,
  ) {
    showDialog(
      context: context,
      barrierColor: Colors.black,
      builder: (context) {
        // Integer variable for the active photo in fullscreen
        int currentIndex = initialIndex;
        // PageController variable for swiping through fullscreen photos
        final pageController = PageController(initialPage: initialIndex);

        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Scaffold widget for the fullscreen photo gallery
            return Scaffold(
              backgroundColor: Colors.black,
              // AppBar widget for the photo counter and close button
              appBar: AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                elevation: 0,
                title: Text(
                  imageUrls.length > 1
                      ? "${currentIndex + 1} of ${imageUrls.length}"
                      : "",
                  style: const TextStyle(fontSize: 16, color: Colors.white),
                ),
                centerTitle: true,
                leading: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  // Close the fullscreen viewer from the top bar
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              body: Stack(
                children: [
                  // Gallery widget for swiping and zooming through photos
                  PhotoViewGallery.builder(
                    pageController: pageController,
                    itemCount: imageUrls.length,
                    backgroundDecoration: const BoxDecoration(
                      color: Colors.black,
                    ),
                    scrollPhysics: const BouncingScrollPhysics(),
                    // Update the photo number when the user swipes
                    onPageChanged: (index) {
                      setDialogState(() {
                        currentIndex = index;
                      });
                    },
                    builder: (context, index) {
                      // String variable for the current fullscreen photo link
                      final url = imageUrls[index];
                      return PhotoViewGalleryPageOptions(
                        imageProvider: AppImage.providerFor(url),
                        minScale: PhotoViewComputedScale.contained,
                        maxScale: PhotoViewComputedScale.covered * 2.5,
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Function to show the photos and post details
  @override
  Widget build(BuildContext context) {
    // List variable for all photo links on the post
    final imageUrls = widget.product.imageUrls;

    // Scaffold widget for the post details screen
    return Scaffold(
      // SafeArea widget to keep the details clear of system bars
      body: SafeArea(
        // Scroll view for the photos and item details
        child: SingleChildScrollView(
          // Column widget to put the photos above the item details
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            // Stretch each section across the details page
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                // Set the height of the photo section
                height: 280,
                // ClipRRect widget to round the top corners of the gallery
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  // Stack widget to place the title and buttons over the photos
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // PageView widget to swipe through the post photos
                      PageView.builder(
                        itemCount: imageUrls.length,
                        // Update the counter when the user swipes the small gallery
                        onPageChanged: (index) {
                          setState(() {
                            _activePageIndex = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          // String variable for the current photo link
                          final url = imageUrls[index];
                          return GestureDetector(
                            // Open the fullscreen viewer at the tapped photo
                            onTap: () => _openFullscreenViewer(
                              context,
                              imageUrls,
                              index,
                            ),
                            // Stack widget to darken the photo behind the title
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                AppImage(source: url, fit: BoxFit.cover),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.2),
                                        Colors.black.withValues(alpha: 0.85),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      // Close Button
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black38,
                          ),
                          // Return to the previous screen from the close button
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),

                      // Image Page Counter Badge
                      // Show the counter if there is more than one photo
                      if (imageUrls.length > 1)
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            // Space inside the photo counter badge
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              // Round the corners of the counter badge
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              "${_activePageIndex + 1} / ${imageUrls.length}",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                      // Product Title
                      Positioned(
                        left: 20,
                        right: 80,
                        bottom: 16,
                        child: Text(
                          widget.product.name,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Product information
              Padding(
                // Space around the item details
                padding: const EdgeInsets.all(20),
                // Column widget to stack the item details and message button
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          // Row widget to put the account icon beside the username
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_circle_outlined,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              // Let the username shrink if it is too long for one line
                              Flexible(
                                child: Text(
                                  widget.product.username,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // Divider widget to separate the owner from the location
                    const Divider(height: 24),
                    // Row widget for the location pin and location text
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 20),
                        const SizedBox(width: 6),
                        // Give the location text the space left after the pin
                        Expanded(
                          child: Text(
                            widget.product.location,
                            style: const TextStyle(fontSize: 16),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    // Row widget for the category icon and text
                    Row(
                      children: [
                        const Icon(Icons.category_outlined, size: 20),
                        const SizedBox(width: 6),
                        // Give the category text the space left after the icon
                        Expanded(
                          child: Text(
                            "${widget.product.category}: ${widget.product.subcategory}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Container(
                      width: double.infinity,
                      // Space inside the description box
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        // Round the corners of the description box
                        borderRadius: BorderRadius.circular(12),
                      ),
                      // Column widget to put the heading above the description
                      child: Column(
                        // Line up the description heading and text on the left
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Description",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.product.description,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                    // Space between the description and the message button
                    const SizedBox(height: 16),
                    // SizedBox widget to make the message button fill the row
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        // Start a chat with the owner from the post details
                        onPressed: _checkingPost ? null : _messageOwner,
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Message Owner'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
