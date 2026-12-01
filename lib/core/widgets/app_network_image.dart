import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/extensions/number_extensions.dart';
import 'app_placeholder.dart';

class AppNetworkImage extends StatelessWidget {
  final String image;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final BorderRadius? borderRadius;
  final double? bottomLeft;
  final double? bottomRight;
  final double? topLeft;
  final double? topRight;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.image,
    this.width = double.infinity,
    this.height,
    this.fit = BoxFit.cover,
    this.bottomLeft,
    this.bottomRight,
    this.topLeft,
    this.topRight,
    this.borderRadius,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    final radius =
        borderRadius ??
        BorderRadius.only(
          bottomLeft: Radius.circular(bottomLeft ?? 16.r),
          bottomRight: Radius.circular(bottomRight ?? 16.r),
          topLeft: Radius.circular(topLeft ?? 0),
          topRight: Radius.circular(topRight ?? 0),
        );
    final fallback =
        errorWidget ??
        Container(
          width: width ?? double.infinity,
          height: height ?? 200.r,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: radius,
          ),
          child: Icon(
            Icons.image_outlined,
            color: Colors.grey.shade500,
            size: min(width ?? 100.r, height ?? 100.r) * 0.25,
          ),
        );

    if (image.trim().isEmpty) {
      return ClipRRect(borderRadius: radius, child: fallback);
    }

    return ClipRRect(
      borderRadius: radius,
      child: CachedNetworkImage(
        imageUrl: image,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, url) => AppPlaceholder(
          width: width ?? double.infinity,
          height: height ?? 200.r,
          borderRadius: radius,
        ),
        errorWidget: (context, url, error) => fallback,
      ),
    );
  }
}
