import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'image_store.dart';

class StoredImage extends StatefulWidget {
  const StoredImage(
    this.assetRef, {
    super.key,
    this.fallback = const SizedBox(),
  });

  final String assetRef;
  final Widget fallback;

  @override
  State<StoredImage> createState() => _StoredImageState();
}

class _StoredImageState extends State<StoredImage> {
  final _imageStore = ImageStore();
  Future<Uint8List?>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StoredImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.assetRef != oldWidget.assetRef) _load();
  }

  void _load() {
    final path = widget.assetRef;
    _bytes = path.startsWith('assets/') ? null : _imageStore.read(path);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      return Image.asset(
        widget.assetRef,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => widget.fallback,
      );
    }
    return FutureBuilder<Uint8List?>(
      key: ValueKey(widget.assetRef),
      future: bytes,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) return widget.fallback;
        return Image.memory(
          data,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => widget.fallback,
        );
      },
    );
  }
}
