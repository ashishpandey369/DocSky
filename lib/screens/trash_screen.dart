import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  List<DriveItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final trashed = await DriveService.listTrashedFiles();
      if (mounted) {
        setState(() {
          _items = trashed;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _toast('Error loading trash: $e');
      }
    }
  }

  Future<void> _restore(DriveItem item) async {
    try {
      await DriveService.restoreItem(item.id);
      _toast('✅ "${item.name}" restored');
      await _load();
    } catch (e) {
      _toast('Restore failed: $e');
    }
  }

  Future<void> _deleteForever(DriveItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete "${item.name}" permanently?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Forever',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await DriveService.deletePermanently(item.id);
      _toast('Permanently deleted "${item.name}"');
      await _load();
    } catch (e) {
      _toast('Delete failed: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text('Trash',
            style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 64, color: context.divider),
                      const SizedBox(height: 12),
                      Text('Trash is empty',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: context.textSecond)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final item = _items[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: context.divider),
                        ),
                        child: Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: item.typeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(item.typeIcon,
                                color: item.typeColor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary)),
                                if (item.formattedSize.isNotEmpty ||
                                    item.formattedDate.isNotEmpty)
                                  Text(
                                    [
                                      if (item.formattedDate.isNotEmpty)
                                        item.formattedDate,
                                      if (item.formattedSize.isNotEmpty)
                                        item.formattedSize,
                                    ].join(' · '),
                                    style: TextStyle(
                                        fontSize: 11, color: context.textHint),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.restore_rounded,
                                color: AppColors.success),
                            tooltip: 'Restore',
                            onPressed: () => _restore(item),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_forever_rounded,
                                color: AppColors.error),
                            tooltip: 'Delete Forever',
                            onPressed: () => _deleteForever(item),
                          ),
                        ]),
                      );
                    },
                  ),
                ),
    );
  }
}
