import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/drive_service.dart';
import '../theme/app_theme.dart';

class FileViewerScreen extends StatefulWidget {
  final DriveItem item;
  final bool canEdit;

  const FileViewerScreen({
    super.key,
    required this.item,
    this.canEdit = true,
  });

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  String? _error;
  Uint8List? _imageBytes;
  final TextEditingController _textCtrl = TextEditingController();

  bool get _isImage => widget.item.mimeType.startsWith('image/');

  bool get _isEditableText {
    final mime = widget.item.mimeType.toLowerCase();
    final ext = widget.item.extension.toLowerCase();
    return mime.startsWith('text/') ||
        mime == 'application/json' ||
        const {'txt', 'md', 'json', 'csv', 'log', 'yaml', 'yml', 'xml'}
            .contains(ext);
  }

  @override
  void initState() {
    super.initState();
    if (_isImage || _isEditableText) {
      _loadPreview();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPreview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (_, bytes) = await DriveService.fetchFileBytes(widget.item);
      if (!mounted) return;
      if (_isImage) {
        setState(() {
          _imageBytes = Uint8List.fromList(bytes);
          _loading = false;
        });
      } else {
        _textCtrl.text = utf8.decode(bytes, allowMalformed: true);
        setState(() {
          _dirty = false;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveText() async {
    if (!widget.canEdit) return;
    setState(() => _saving = true);
    try {
      final bytes = utf8.encode(_textCtrl.text);
      await DriveService.updateFileBytes(
        fileId: widget.item.id,
        mimeType: widget.item.mimeType.isEmpty
            ? 'text/plain'
            : widget.item.mimeType,
        bytes: bytes,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Changes saved to Google Drive'),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Save failed: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _downloadAndShare({bool shareFile = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
      content: Text('Downloading ${widget.item.name}…'),
      behavior: SnackBarBehavior.floating,
    ));
    try {
      final path = await DriveService.downloadFile(widget.item);
      if (!mounted) return;
      if (shareFile) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(path)],
          subject: widget.item.name,
        ));
      } else {
        messenger.showSnackBar(SnackBar(
          content: Text('✅ Saved: $path'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Open / Share',
            onPressed: () {
              SharePlus.instance.share(ShareParams(
                files: [XFile(path)],
                subject: widget.item.name,
              ));
            },
          ),
        ));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _openExternal() async {
    final url = widget.item.webViewLink ??
        'https://drive.google.com/file/d/${widget.item.id}/view';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: Text(
          widget.item.name,
          style: const TextStyle(
              color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_isEditableText && widget.canEdit && !_loading && _error == null)
            _saving
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                  )
                : TextButton(
                    onPressed: _dirty ? _saveText : null,
                    child: Text(
                      'Save',
                      style: TextStyle(
                        color: _dirty ? Colors.white : Colors.white54,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          IconButton(
            icon: const Icon(Icons.download_rounded, color: Colors.white),
            tooltip: 'Download',
            onPressed: () => _downloadAndShare(shareFile: false),
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
            tooltip: 'Open in Browser',
            onPressed: _openExternal,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text('Could not load preview',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              const SizedBox(height: 6),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.textSecond)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open in Google Drive'),
              ),
            ],
          ),
        ),
      );
    }

    if (_isImage && _imageBytes != null) {
      return InteractiveViewer(
        minScale: 0.5,
        maxScale: 4.0,
        child: Center(
          child: Image.memory(_imageBytes!, fit: BoxFit.contain),
        ),
      );
    }

    if (_isEditableText) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.canEdit)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Read-only preview',
                  style: TextStyle(fontSize: 12, color: AppColors.blue),
                ),
              ),
            Expanded(
              child: TextField(
                controller: _textCtrl,
                readOnly: !widget.canEdit,
                maxLines: null,
                expands: true,
                onChanged: (_) {
                  if (!_dirty) setState(() => _dirty = true);
                },
                style: TextStyle(
                  fontSize: 14,
                  height: 1.55,
                  color: context.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Empty document',
                  filled: true,
                  fillColor: context.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: context.divider),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Document metadata & actions card for PDF/Word/Sheets/Binary files
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: widget.item.typeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(widget.item.typeIcon,
                    size: 48, color: widget.item.typeColor),
              ),
              const SizedBox(height: 16),
              Text(
                widget.item.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  widget.item.extension,
                  if (widget.item.formattedSize.isNotEmpty)
                    widget.item.formattedSize,
                  if (widget.item.formattedDate.isNotEmpty)
                    'Modified ${widget.item.formattedDate}',
                ].join('  ·  '),
                style: TextStyle(fontSize: 12, color: context.textHint),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openExternal,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open in Google Drive'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _downloadAndShare(shareFile: true),
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('Download & Open with App'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
