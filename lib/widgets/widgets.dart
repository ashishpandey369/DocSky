import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
//  FOLDER CARD
// ─────────────────────────────────────────────
class FolderCard extends StatelessWidget {
  final AicteFolder folder;
  final VoidCallback onTap;
  const FolderCard({super.key, required this.folder, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.03),
              blurRadius: 8, offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: folder.color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: folder.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(folder.icon, color: folder.color, size: 22),
              ),
              const SizedBox(height: 10),
              Text(folder.displayName,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              const SizedBox(height: 3),
              Text(folder.description,
                  style: TextStyle(fontSize: 11, color: context.textHint),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              Text('${folder.subFolders.length} sub-folders',
                  style: TextStyle(
                      fontSize: 10,
                      color: folder.color,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  FILE TILE
// ─────────────────────────────────────────────
class FileTile extends StatelessWidget {
  final DriveItem item;
  final VoidCallback onTap;
  final VoidCallback onShare;
  final VoidCallback onMore;
  final VoidCallback onDownload;
  final VoidCallback? onLongPress;
  final bool showShare;
  final bool showMore;

  const FileTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onShare,
    required this.onMore,
    required this.onDownload,
    this.onLongPress,
    this.showShare = true,
    this.showMore = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.divider),
        ),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              color: item.typeColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.typeIcon, color: item.typeColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Row(children: [
                if (!item.isFolder) ...[
                  _ExtBadge(ext: item.extension, color: item.typeColor),
                  const SizedBox(width: 6),
                ],
                if (item.formattedDate.isNotEmpty)
                  Text(item.formattedDate,
                      style: TextStyle(
                          fontSize: 11, color: context.textHint)),
                if (item.formattedSize.isNotEmpty) ...[
                  Text(' · ',
                      style: TextStyle(fontSize: 11, color: context.textHint)),
                  Text(item.formattedSize,
                      style: TextStyle(fontSize: 11, color: context.textHint)),
                ],
              ]),
            ]),
          ),
          _IconBtn(icon: Icons.download_rounded,
              color: AppColors.blue, onTap: onDownload),
          if (showShare)
            _IconBtn(icon: Icons.share_rounded,
                color: context.textHint, onTap: onShare),
          if (showMore)
            _IconBtn(icon: Icons.more_vert_rounded,
                color: context.textHint, onTap: onMore),
        ]),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _IconBtn(
      {required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}

class _ExtBadge extends StatelessWidget {
  final String ext;
  final Color color;
  const _ExtBadge({required this.ext, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(4)),
      child: Text(ext,
          style: const TextStyle(
              fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
    );
  }
}

// ─────────────────────────────────────────────
//  STORAGE BAR
// ─────────────────────────────────────────────
class StorageBar extends StatelessWidget {
  final int usedBytes;
  final int totalBytes;
  const StorageBar(
      {super.key, required this.usedBytes, required this.totalBytes});

  String _fmt(int b) {
    if (b <= 0) return '0 B';
    if (b < 1 << 10) return '$b B';
    if (b < 1 << 20) return '${(b / (1 << 10)).toStringAsFixed(1)} KB';
    if (b < 1 << 30) return '${(b / (1 << 20)).toStringAsFixed(1)} MB';
    return '${(b / (1 << 30)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final pct = totalBytes > 0
        ? (usedBytes / totalBytes).clamp(0.0, 1.0)
        : 0.0;
    final color = pct > 0.9
        ? AppColors.error
        : pct > 0.7
            ? AppColors.warning
            : AppColors.success;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('${_fmt(usedBytes)} used',
            style: TextStyle(fontSize: 12, color: context.textHint)),
        Text('${_fmt(totalBytes)} total',
            style: TextStyle(fontSize: 12, color: context.textHint)),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: pct,
          minHeight: 5,
          backgroundColor: context.divider,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────
//  SECTION HEADER
// ─────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(children: [
        Expanded(
          child: Text(title.toUpperCase(),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.textHint,
                  letterSpacing: 1.0)),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

// ─────────────────────────────────────────────
//  SHIMMER TILE
// ─────────────────────────────────────────────
class ShimmerTile extends StatelessWidget {
  const ShimmerTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      height: 64,
      decoration: BoxDecoration(
        color: context.divider,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  DOWNLOAD DIALOG
// ─────────────────────────────────────────────
class DownloadDialog extends StatelessWidget {
  final DriveItem item;
  final VoidCallback onDownload;
  final VoidCallback onZipDownload;

  const DownloadDialog({
    super.key,
    required this.item,
    required this.onDownload,
    required this.onZipDownload,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(children: [
        Icon(item.typeIcon, color: item.typeColor, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(item.name,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ]),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('How would you like to download?',
            style: TextStyle(fontSize: 13, color: context.textSecond)),
        const SizedBox(height: 20),
        _DownloadOption(
          icon:        Icons.download_rounded,
          label:       'Download',
          description: item.isFolder
              ? 'Download folder contents'
              : 'Download original file',
          color: AppColors.blue,
          onTap: () { Navigator.pop(context); onDownload(); },
        ),
        const SizedBox(height: 10),
        _DownloadOption(
          icon:        Icons.folder_zip_rounded,
          label:       'Zip & Download',
          description: item.isFolder
              ? 'Compress all files and download'
              : 'Compress file and download',
          color: AppColors.orange,
          onTap: () { Navigator.pop(context); onZipDownload(); },
        ),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _DownloadOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final Color color;
  final VoidCallback onTap;

  const _DownloadOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: color)),
              Text(description,
                  style: TextStyle(fontSize: 11, color: context.textHint)),
            ]),
          ),
        ]),
      ),
    );
  }
}
