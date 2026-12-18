import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppIconOption {
  final String id;
  final String labelEn;
  final String labelAr;
  final Color color;
  final IconData icon;
  final String assetPath;

  const AppIconOption(
    this.id,
    this.labelEn,
    this.labelAr,
    this.color,
    this.icon,
    this.assetPath,
  );
}

const List<AppIconOption> appIconOptions = [
  AppIconOption('black', 'Carbon Gold', 'كربون ذهبي', Color(0xFF181B22), Icons.calculate_outlined, 'assets/icons/black.png'),
  AppIconOption('wallet', 'Wallet', 'محفظة', Color(0xFF059669), Icons.account_balance_wallet_outlined, 'assets/icons/wallet.png'),
  AppIconOption('alu', 'Aluminum', 'ألمنيوم', Color(0xFF64748B), Icons.grid_view_outlined, 'assets/icons/alu.png'),
  AppIconOption('crown', 'Crown', 'التاج المالي', Color(0xFFD97706), Icons.workspace_premium_outlined, 'assets/icons/crown.png'),
  AppIconOption('base', 'Programmer', 'مبرمج / قواعد', Color(0xFF1D4ED8), Icons.memory_outlined, 'assets/icons/base.png'),
];

class AppIconService {
  static const MethodChannel _channel = MethodChannel('com.bayanpro.app/icon');

  static bool supportsIcon(String iconId) =>
      appIconOptions.any((option) => option.id == iconId);

  static Future<bool> setAppIcon(String iconId) async {
    if (!Platform.isAndroid || !supportsIcon(iconId)) return false;
    try {
      final res = await _channel.invokeMethod<bool>('setIcon', {'icon': iconId});
      return res ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
