import 'package:flutter/material.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/widgets/app_image.dart';

// Class that shows a post summary in the grid
class ProductCard extends StatelessWidget {
  // Product variable for the post shown on the card
  final Product product;

  const ProductCard({super.key, required this.product});

  // Function to show the post card
  @override
  Widget build(BuildContext context) {
    // Container widget for the card size and shape
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.transparent,
        // Round the outside corners of the post card
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            spreadRadius: 1,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // ClipRRect widget to keep the image inside the rounded corners
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        // Stack widget to layer the photo, badge, and item text
        child: Stack(
          children: [
            // Background Image
            Positioned.fill(child: AppImage(source: product.imageUrl)),
            // Gradient for Text Readability
            Positioned.fill(
              child: DecoratedBox(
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
            ),
            // Show the Found badge if the item was found
            if (product.isFound)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  // Space inside the Found badge
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    // Use a pill shape for the Found badge
                    borderRadius: BorderRadius.circular(30),
                  ),
                  // Row widget to put the check icon beside Found
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, color: Colors.white, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        'FOUND',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Title, description and location
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                // Space around the text at the bottom of the card
                padding: const EdgeInsets.all(14),
                // Column widget for the title, description, and location
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  // Line up the text along the left of the card
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontFamily: 'HelveticaNeue',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // Row widget to put the location pin next to the location
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Colors.lightBlueAccent,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        // Give the location text the space left after the pin
                        Expanded(
                          child: Text(
                            product.location,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.lightBlueAccent,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
