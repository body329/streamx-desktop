import 'package:flutter/foundation.dart';

/// True on Windows / Linux / macOS builds (mouse + keyboard layout).
bool get isDesktop =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS;
