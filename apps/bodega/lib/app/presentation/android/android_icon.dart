import 'dart:io';

import 'package:flutter/material.dart';

/// An app's icon, or a generic one.
class AndroidIcon extends StatelessWidget {
  final String? path;
  final double size;

  const AndroidIcon(this.path, {super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final missing = Icon(Icons.apps_rounded, size: size * 0.6);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.23),
      child: SizedBox.square(
        dimension: size,
        child: path == null
            ? missing
            : Image.file(
                File(path!),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => missing,
              ),
      ),
    );
  }
}
