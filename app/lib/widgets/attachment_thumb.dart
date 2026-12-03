import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../config/brand.dart';
import '../data/api_client.dart';
import '../data/attachments.dart';
import 'skeleton.dart';

/// Small preview of an uploaded image. It asks the server for a short-lived link to the 320 px thumbnail
/// only when the tile is built, and shows a shimmer block meanwhile. PDFs, demo mode and failures show an icon.
class AttachmentThumb extends StatefulWidget {
  final String orderRef;
  final AttachmentInfo file;
  final double size;
  const AttachmentThumb({super.key, required this.orderRef, required this.file, this.size = 40});
  @override
  State<AttachmentThumb> createState() => _AttachmentThumbState();
}

class _AttachmentThumbState extends State<AttachmentThumb> {
  Future<String?>? _url;

  @override
  void initState() {
    super.initState();
    if (useRealApi && !widget.file.isPdf) _url = _load();
  }

  Future<String?> _load() async {
    try {
      final r = await api.post('/api/admin/requests/${widget.orderRef}/files/${widget.file.id}/link?thumb=true') as Map;
      return '${api.baseUrl}${r['url']}';
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    final icon = Icon(f.isPdf ? Icons.picture_as_pdf : Icons.image, color: f.isPdf ? Colors.redAccent : Brand.medicalBlue, size: 24);
    final box = icon;
    if (_url == null) return box;
    return FutureBuilder<String?>(
      future: _url,
      builder: (context, snap) {
        if (!snap.hasData && !snap.hasError) return Shimmer(child: SkeletonBox(width: widget.size, height: widget.size, radius: 8));
        final u = snap.data;
        if (u == null) return box;
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(u, width: widget.size, height: widget.size, fit: BoxFit.cover,
              cacheWidth: (widget.size * 3).round(), errorBuilder: (_, __, ___) => box),
        );
      },
    );
  }
}
