import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Search App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 12, 79, 234),
        ),
        useMaterial3: true,
      ),
      home: const MyHomePage(title: 'Flutter Search App'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  // Debounce / waiting timer for search input
  Timer? _debounce;

  // Infinite scroll to accoutn for the images we have
  final ScrollController _scrollController = ScrollController();

  // Search + pagination state

  // this is what is typed into the search bar
  String _searchQuery = '';
  int _page = 1;

  bool _isLoading = false;
  bool _hasMore = true;

  final List<String> _imageUrls = [];

  //  API key for Pixabay
  static const String _pixabayKey = '54547598-908bf601bd6dc9fde8a979e23';

  @override
  // here we are going to need to listen to scroll events to implement infinite scrolling
  void initState() {
    super.initState();

    _scrollController.addListener(() {
      if (!_hasMore || _isLoading) return;

      final pixels = _scrollController.position.pixels;
      final max = _scrollController.position.maxScrollExtent;
      // we are doing this to start our call to get more images before we get there
      // we are doing this to save time and create a moore seamless expereince
      if (pixels >= max - 250) {
        _fetchImages(loadMore: true);
      }
    });
  }

  // we are going to implement our different  states for
  // the search functionality: starting a search, stopping it,
  // and handling changes to the search query

  void _startSearch() {
    setState(() => _isSearching = true);
  }

  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _searchQuery = '';
      _searchController.clear();
      _imageUrls.clear();
      _page = 1;
      _hasMore = true;
    });
  }

  void _onSearchChanged(String query) {
    // we do this to avoid multiple calls
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    // debounce to wait for user typing
    _debounce = Timer(const Duration(milliseconds: 900), () {
      // trim inputs for spaces
      final trimmed = query.trim();

      setState(() {
        _searchQuery = trimmed;
        _page = 1;
        _hasMore = true;
        _imageUrls.clear();
      });

      _fetchImages(loadMore: false);
    });
  }

  Future<void> _fetchImages({required bool loadMore}) async {
    if (_searchQuery.isEmpty) return;
    if (_isLoading) return;
    if (!loadMore && !_hasMore) return;

    setState(() => _isLoading = true);

    final int pageToFetch = loadMore ? _page : 1;
    // how we call  the api to get the results
    final uri = Uri.https('pixabay.com', '/api/', {
      'key': _pixabayKey,
      'q': _searchQuery,
      'image_type': 'photo',
      'safesearch': 'true',
      'page': pageToFetch.toString(),
      'per_page': '10',
    });
    // lets use a try and catch to handle any errors that might come up with the api call
    try {
      final res = await http.get(uri);

      final body = jsonDecode(res.body);
      final List hits = body['hits'];

      final List<String> newUrls = [];
      if (hits.isEmpty) {
        setState(() {
          _hasMore = false;
          _isLoading = false;
        });
        return;
      }
      for (final hit in hits) {
        newUrls.add(hit['webformatURL']);
      }

      setState(() {
        _imageUrls.addAll(newUrls);
        _isLoading = false;
        // We have reached the last call
        if (newUrls.length < 10) _hasMore = false;
        // Update the page number to account for final number of pages we have
        if (newUrls.isNotEmpty) _page = pageToFetch + 1;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  hintText: 'Search images...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white70),
                ),
                style: const TextStyle(color: Colors.white),
                autofocus: true,
              )
            : Text(widget.title),
        actions: [
          _isSearching
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _stopSearch,
                )
              : IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _startSearch,
                ),
        ],
      ),
      body: _searchQuery.isEmpty
          ? Center(child: Text('Type something to search'))
          : ListView.builder(
              controller: _scrollController,
              itemCount: _imageUrls.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Image.network(
                    _imageUrls[index],
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Center(child: CircularProgressIndicator());
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 200,
                        color: Colors.grey[300],
                        child: Center(child: Icon(Icons.error)),
                      );
                    },
                  ),
                );
              },
            ),

      bottomNavigationBar: _imageUrls.isNotEmpty
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Text('', textAlign: TextAlign.center),
            )
          : null,
    );
  }

  // cleanup
  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
