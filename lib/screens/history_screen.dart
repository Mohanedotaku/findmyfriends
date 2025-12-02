import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/location_response.dart';
import '../services/api_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<LocationResponse> _locations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final locations = await ApiService.instance.getAllLocationResponses();
      setState(() {
        _locations = locations;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading locations: $e');
      setState(() {
        _isLoading = false;
      });
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load history: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _openInGoogleMaps(LocationResponse location) async {
    // Try native Google Maps app first (geo: URI)
    final geoUrl = Uri.parse(
      'geo:${location.latitude},${location.longitude}?q=${location.latitude},${location.longitude}',
    );

    try {
      if (await canLaunchUrl(geoUrl)) {
        final launched =
            await launchUrl(geoUrl, mode: LaunchMode.externalApplication);
        if (launched) {
          print('Opened in Maps app');
          return;
        }
      }
    } catch (e) {
      print('Geo URL failed: $e');
    }

    // Try HTTPS Google Maps web
    final httpsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}',
    );

    try {
      final launched =
          await launchUrl(httpsUrl, mode: LaunchMode.externalApplication);
      if (launched) {
        print('Opened in web browser (HTTPS)');
        return;
      }
    } catch (e) {
      print('HTTPS URL failed: $e');
    }

    // Try HTTP as last resort
    final httpUrl = Uri.parse(
      'http://maps.google.com/maps?q=${location.latitude},${location.longitude}',
    );

    try {
      final launched =
          await launchUrl(httpUrl, mode: LaunchMode.externalApplication);
      if (launched) {
        print('Opened in web browser (HTTP)');
        return;
      }
    } catch (e) {
      print('HTTP URL failed: $e');
    }

    // Show dialog with coordinates if all methods fail
    _showLocationDialog(location);
  }

  void _showLocationDialog(LocationResponse location) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Location Coordinates'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Phone: ${location.phoneNumber}'),
            const SizedBox(height: 8),
            Text('Latitude: ${location.latitude.toStringAsFixed(6)}'),
            Text('Longitude: ${location.longitude.toStringAsFixed(6)}'),
            const SizedBox(height: 16),
            const Text(
              'Note: Emulators may not have Google Maps or a browser installed. Test on a real device for full functionality.',
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              final coordinates = '${location.latitude},${location.longitude}';
              Clipboard.setData(ClipboardData(text: coordinates));
              Navigator.pop(context);
              _showSnackBar('Coordinates copied to clipboard!');
            },
            child: const Text('Copy Coordinates'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteLocation(LocationResponse location) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Location'),
        content: Text('Delete location from ${location.phoneNumber}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && location.id != null) {
      await ApiService.instance.deleteLocationResponse(location.id!);
      _loadLocations();
      _showSnackBar('Location deleted');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat('MMM dd, yyyy - hh:mm a').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location History'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLocations,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _locations.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadLocations,
                  child: ListView.builder(
                    itemCount: _locations.length,
                    itemBuilder: (context, index) {
                      final location = _locations[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Colors.deepPurple,
                            child: Icon(Icons.location_on, color: Colors.white),
                          ),
                          title: Text(
                            location.phoneNumber,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(_formatDateTime(location.timestamp)),
                              const SizedBox(height: 2),
                              Text(
                                'Lat: ${location.latitude.toStringAsFixed(6)}, '
                                'Lon: ${location.longitude.toStringAsFixed(6)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteLocation(location),
                                tooltip: 'Delete',
                              ),
                            ],
                          ),
                          onTap: () => _openInGoogleMaps(location),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 20),
          Text(
            'No location history yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Received locations will appear here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }
}
