import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:ui'; // Import for BackdropFilter
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

// flutter_wallpaper_manager removed due to AGP incompatibility; we fallback to saving the image

// Helper enum for wallpaper target selection
enum _WallpaperTarget { home, lock, both }

// --- Main App --- A Vibe-Focused Wallpaper App ---
void main() => runApp(const WallpaperApp());

class WallpaperApp extends StatelessWidget {
  const WallpaperApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vibe Wallpaper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.cyanAccent,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: Colors.cyanAccent,
          secondary: Colors.purpleAccent,
          surface: Colors.black,
        ),
        fontFamily: 'Poppins',
      ),
      home: const HomeScreen(),
    );
  }
}

// --- Data Model for a Single Photo ---
class Photo {
  final int id;
  final String src; // URL for the wallpaper image
  final String photographer;
  final int width;
  final int height;

  Photo({
    required this.id,
    required this.src,
    required this.photographer,
    required this.width,
    required this.height,
  });

  // Factory method for creating a Photo from JSON data
  factory Photo.fromJson(Map<String, dynamic> json) {
    return Photo(
      id: json['id'],
      src: json['src']['original'], // Using 'original' for highest quality
      photographer: json['photographer'],
      width: json['width'],
      height: json['height'],
    );
  }
}

// --- Home Screen (Main UI) ---
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // State variables
  final List<Photo> _wallpapers = [];
  bool _isLoading = false;
  int _page = 1;
  String _currentQuery = 'Curated'; // Default category
  bool _isMenuOpen = false; // New state for category menu visibility

  // API credentials from Pexels
  final String _apiKey = 'NXe1HAA0GbLw0Rr4HWMEV8o8sGMnju63Df1iTxUVcMFPm0KWm0XEWtyv';

  // Scroll controller for infinite scrolling
  final ScrollController _scrollController = ScrollController();
  
  // Controller for the new search bar
  final TextEditingController _searchController = TextEditingController();

  // Predefined categories for the UI
  final List<String> _categories = [
    'Curated', // Default Pexels Curated feed
    'Nature',
    'Abstract',
    'Space',
    'City',
    'Minimal',
    'Gaming',
    'Cars',
    'Patterns',
    'Neon',
    'Anime',
    'Cyberpunk',
    'Dark',
  ];

  @override
  void initState() {
    super.initState();
    _fetchWallpapers(isInitial: true);

    // Add listener for infinite scroll
    _scrollController.addListener(() {
      // Load more when user is near the bottom of the list
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 &&
          !_isLoading) {
        _fetchWallpapers();
      }
    });

    // Listener for search input changes (to update the clear button visibility)
    _searchController.addListener(_onSearchTextChange);
  }

  // Function to toggle the category menu visibility
  void _toggleMenu() {
    setState(() {
      _isMenuOpen = !_isMenuOpen;
    });
  }

  // Function to force a rebuild when search text changes (for the clear icon)
  void _onSearchTextChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Function to fetch wallpapers from Pexels API
  Future<void> _fetchWallpapers({bool isInitial = false, bool isRefresh = false}) async {
    if (_isLoading) return; // Prevent multiple simultaneous requests

    setState(() {
      _isLoading = true;
      // On initial load or refresh, clear the list immediately and reset page
      if (isInitial || isRefresh) {
        _wallpapers.clear();
        _page = 1;
      }
    });

    final int pageToLoad = _page; 
    String url;

    if (_currentQuery == 'Curated') {
      url = 'https://api.pexels.com/v1/curated?per_page=20&page=$pageToLoad';
    } else {
      // Use query for searching based on category selection or user input
      url = 'https://api.pexels.com/v1/search?query=$_currentQuery&per_page=20&page=$pageToLoad';
    }

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'Authorization': _apiKey},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<Photo> newWallpapers = (data['photos'] as List)
            .map((json) => Photo.fromJson(json))
            .toList();

        setState(() {
          // Since the list is cleared on fresh loads above, we always just add.
          _wallpapers.addAll(newWallpapers);
          _page++; // Increment page for the next load
        });
      } else {
        _showSnackbar('API Error: Failed to load wallpapers (${response.statusCode})');
      }
    } catch (e) {
      _showSnackbar('Network Error: Could not connect to Pexels ($e)');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Function to change the category and refresh the list
  void _changeCategory(String newQuery) {
    if (newQuery != _currentQuery) {
      setState(() {
        _currentQuery = newQuery;
        _isMenuOpen = false; // Close menu on selection
        _searchController.clear(); // Clear search bar when selecting a category
      });
      _fetchWallpapers(isRefresh: true);
      // Scroll to the top when changing categories for better UX
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // Function to handle search bar submission
  void _performSearch(String query) {
    final cleanQuery = query.trim();
    final newQuery = cleanQuery.isEmpty ? 'Curated' : cleanQuery;

    if (newQuery != _currentQuery) {
      setState(() {
        _currentQuery = newQuery;
        _isMenuOpen = false; // Close menu on search
      });
      _fetchWallpapers(isRefresh: true);
      // Scroll to the top when changing queries for better UX
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _showSnackbar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Theme.of(context).colorScheme.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildCategoryDropdownButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: OutlinedButton.icon(
        onPressed: _toggleMenu,
        icon: Icon(_isMenuOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded),
        label: Text('Category: $_currentQuery'),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.grey.shade900,
          side: BorderSide(color: Theme.of(context).colorScheme.primary),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30.0)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildDropdownOverlay(BuildContext context) {
    // Determine the height of the overlay based on categories (max 6 items shown with scroll)
    final menuHeight = (_categories.length * 48.0).clamp(0.0, MediaQuery.of(context).size.height * 0.5);
    
    return Positioned.fill(
      child: GestureDetector(
        onTap: _toggleMenu, // Close menu when tapping outside
        child: AnimatedOpacity(
          opacity: _isMenuOpen ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 250),
          child: BackdropFilter(
            // Apply blur to the background
            filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
            child: Container(
              // Refactored from withOpacity(0.4) to withAlpha(102) to avoid deprecated warning
              color: Colors.black.withAlpha(102), // Darken the blurred background slightly
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 150), // Position dropdown below app bar/search
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                child: Container(
                  constraints: BoxConstraints(maxHeight: menuHeight),
                  width: MediaQuery.of(context).size.width * 0.8,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade900,
                    borderRadius: BorderRadius.circular(16.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(128),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      final isSelected = category == _currentQuery;
                      return ListTile(
                        title: Text(
                          category,
                          style: TextStyle(
                            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.white70,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary) : null,
                        onTap: () => _changeCategory(category),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VIBE',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: 3,
            color: Colors.cyanAccent,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          // LAYER 1: Main Content
          Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: TextField(
                  controller: _searchController,
                  onSubmitted: _performSearch,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search high-vibe wallpapers...',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    prefixIcon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Colors.grey),
                            onPressed: () {
                              _searchController.clear();
                              _performSearch('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey.shade900,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30.0),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 10.0),
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              
              // New Category Dropdown Button
              _buildCategoryDropdownButton(),

              Expanded(
                // RefreshIndicator for pull-to-refresh functionality
                child: RefreshIndicator(
                  onRefresh: () => _fetchWallpapers(isRefresh: true),
                  color: Theme.of(context).colorScheme.secondary,
                  child: _wallpapers.isEmpty && !_isLoading
                      ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image, size: 60, color: Colors.grey.shade700),
                        const SizedBox(height: 10),
                        const Text('No wallpapers found. Try a different category.', style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () => _fetchWallpapers(isRefresh: true),
                          icon: const Icon(Icons.refresh, color: Colors.black),
                          label: const Text('Try Again', style: TextStyle(color: Colors.black)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.cyanAccent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  )
                      : MasonryGridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    controller: _scrollController, // Attach controller for infinite scroll
                    padding: const EdgeInsets.all(8.0),
                    // Add one extra slot for the loading indicator at the bottom
                    itemCount: _wallpapers.length + (_isLoading && _wallpapers.isNotEmpty ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _wallpapers.length) {
                        // Show loading indicator at the bottom for infinite scroll
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: CircularProgressIndicator(color: Colors.cyanAccent),
                          ),
                        );
                      }
                      final photo = _wallpapers[index];
                      return WallpaperCard(photo: photo);
                    },
                  ),
                ),
              ),
            ],
          ),

          // LAYER 2: Animated Blur Overlay and Dropdown Menu
          if (_isMenuOpen)
            _buildDropdownOverlay(context),
        ],
      ),
    );
  }
}

// --- Wallpaper Card Widget ---
class WallpaperCard extends StatelessWidget {
// ... (omitted for brevity, content is unchanged)
  final Photo photo;
  const WallpaperCard({super.key, required this.photo});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailScreen(photo: photo),
          ),
        );
      },
      child: Hero(
        tag: photo.id,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.0),
          child: AspectRatio(
            aspectRatio: photo.width / photo.height,
            child: Image.network(
              photo.src,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  color: Colors.grey.shade900,
                  alignment: Alignment.center,
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                        : null,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) => Container(
                color: Colors.red.shade900,
                alignment: Alignment.center,
                child: const Icon(Icons.error_outline, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- Detail Screen (View, Download, Set) ---
class DetailScreen extends StatelessWidget {
// ... (omitted for brevity, content is unchanged)
  final Photo photo;
  const DetailScreen({super.key, required this.photo});

  // Function to show a common Snackbar message
  void _showActionSnackbar(ScaffoldMessengerState messenger, String message, Color color) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // Function to save the wallpaper, handling mobile only (via image_gallery_saver)
  Future<void> _downloadWallpaper(BuildContext context) async {
    // Capture the messenger before the first async gap
    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    // Show a loading indicator
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const CircularProgressIndicator(color: Colors.black),
            const SizedBox(width: 10),
            const Text('Downloading wallpaper...', style: TextStyle(color: Colors.black)),
          ],
        ),
        backgroundColor: Colors.cyanAccent,
        duration: const Duration(minutes: 5), // Long duration, will be removed on completion
      ),
    );

    try {
      final response = await http.get(Uri.parse(photo.src));
      if (response.statusCode == 200) {
        final Uint8List bytes = response.bodyBytes;

        // --- MOBILE DOWNLOAD LOGIC (Uses image_gallery_saver) ---
        // This functionality is only designed for Android/iOS.
        final result = await ImageGallerySaver.saveImage(
          bytes,
          quality: 100,
          name: "VibeWallpaper_${photo.id}_${DateTime.now().millisecondsSinceEpoch}",
        );

        messenger.hideCurrentSnackBar();
        if (result != null && result['isSuccess']) {
          _showActionSnackbar(messenger, 'Wallpaper saved to gallery!', Colors.green.shade400);
        } else {
          _showActionSnackbar(messenger, 'Download failed. Check permissions.', Colors.red.shade400);
        }

      } else {
        messenger.hideCurrentSnackBar();
        _showActionSnackbar(messenger, 'Failed to fetch image data.', Colors.red.shade400);
      }
    } catch (e) {
      messenger.hideCurrentSnackBar();
      _showActionSnackbar(messenger, 'Download error: $e', Colors.red.shade400);
    }
  }

  // Function for setting the wallpaper (Mobile Implementation)
  Future<void> _setWallpaper(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);

    // Present bottom sheet to choose target
    final choice = await showModalBottomSheet<_WallpaperTarget>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.home),
                title: const Text('Home screen'),
                onTap: () => Navigator.pop(ctx, _WallpaperTarget.home),
              ),
              ListTile(
                leading: const Icon(Icons.lock),
                title: const Text('Lock screen'),
                onTap: () => Navigator.pop(ctx, _WallpaperTarget.lock),
              ),
              ListTile(
                leading: const Icon(Icons.smartphone),
                title: const Text('Both'),
                onTap: () => Navigator.pop(ctx, _WallpaperTarget.both),
              ),
            ],
          ),
        );
      },
    );

    if (choice == null) return; // user cancelled

    // We'll fallback to saving the image and instructing the user to set it manually, since plugin support is removed.
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: const [
            CircularProgressIndicator(color: Colors.black),
            SizedBox(width: 10),
            Text('Preparing image...', style: TextStyle(color: Colors.black)),
          ],
        ),
        backgroundColor: Colors.cyanAccent,
        duration: const Duration(minutes: 5),
      ),
    );

    try {
      final response = await http.get(Uri.parse(photo.src));
      if (response.statusCode != 200) throw Exception('Failed to fetch image');
      final Uint8List bytes = response.bodyBytes;
      final result = await ImageGallerySaver.saveImage(
        bytes,
        quality: 100,
        name: "VibeWallpaper_${photo.id}_${DateTime.now().millisecondsSinceEpoch}",
      );
      messenger.hideCurrentSnackBar();
      if (result != null && result['isSuccess']) {
        _showActionSnackbar(messenger, 'Image saved. Open Settings or Gallery to set it as your wallpaper (select Home/Lock/Both).', Colors.green.shade400);
      } else {
        _showActionSnackbar(messenger, 'Unable to save image. Check permissions.', Colors.red.shade400);
      }
    } catch (e) {
      messenger.hideCurrentSnackBar();
      _showActionSnackbar(messenger, 'Error: $e', Colors.red.shade400);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Check if the "Set Vibe" button should be visible (using simple mobile check)
    final isMobile = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white, size: 30),
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            backgroundColor: Colors.black.withAlpha(77),
          ),
        ),
      ),
      body: Stack(
        children: [
          // 1. Background Wallpaper Image
          Hero(
            tag: photo.id,
            child: SizedBox(
              height: double.infinity,
              width: double.infinity,
              child: Image.network(
                photo.src,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: Colors.grey.shade900,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: Colors.cyanAccent),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.red.shade900,
                  alignment: Alignment.center,
                  child: const Icon(Icons.error, color: Colors.white, size: 50),
                ),
              ),
            ),
          ),

          // 2. Action Buttons (Gen Z floating vibe)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.only(bottom: 40),
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(102),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(128),
                    spreadRadius: 2,
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Download Button (Label simplified for mobile focus)
                  _ActionButton(
                    icon: Icons.download_rounded,
                    label: 'Save',
                    onPressed: () => _downloadWallpaper(context),
                    color: Colors.cyanAccent,
                  ),
                  // Only show 'Set Vibe' button on mobile platforms
                  if (isMobile) ...[
                    const SizedBox(width: 20),
                    // Set Wallpaper Button (Simulated on Mobile)
                    _ActionButton(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Set Vibe',
                      onPressed: () => _setWallpaper(context),
                      color: Colors.purple.shade300,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 3. Photographer Info
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 60),
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(128),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'By ${photo.photographer}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 16,
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

// Custom Floating Action Button for Detail Screen
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          heroTag: label,
          onPressed: onPressed,
          backgroundColor: color,
          foregroundColor: Colors.black,
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: Icon(icon, size: 28),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
