import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

class AvatarPreset {
  const AvatarPreset({
    required this.id,
    required this.name,
    required this.accent,
    this.imageAsset,
    this.vectorKind,
  });

  final String id;
  final String name;
  final Color accent;
  final String? imageAsset;
  final String? vectorKind;
}

/// Curated esports avatar catalog combining our bespoke generated key-art
/// portraits with crisp procedural vector crests.
class AvatarCatalog {
  static const List<AvatarPreset> presets = [
    AvatarPreset(
      id: 'solar_crown',
      name: 'SOLAR CROWN',
      accent: ArenaColors.gold,
      imageAsset: ArenaAssets.posterRanked,
    ),
    AvatarPreset(
      id: 'cyber_sentinel',
      name: 'SENTINEL',
      accent: ArenaColors.emerald,
      imageAsset: ArenaAssets.posterBots,
    ),
    AvatarPreset(
      id: 'crimson_deck',
      name: 'CRIMSON ACE',
      accent: ArenaColors.ruby,
      imageAsset: ArenaAssets.posterSalon,
    ),
    AvatarPreset(
      id: 'neon_kitsune',
      name: 'KITSUNE',
      accent: ArenaColors.goldSoft,
      vectorKind: 'kitsune',
    ),
    AvatarPreset(
      id: 'emerald_viper',
      name: 'VIPER',
      accent: ArenaColors.emerald,
      vectorKind: 'viper',
    ),
    AvatarPreset(
      id: 'obsidian_knight',
      name: 'PHANTOM',
      accent: ArenaColors.goldHighlight,
      vectorKind: 'phantom',
    ),
    AvatarPreset(
      id: 'gold_spade',
      name: 'ACE SPADE',
      accent: ArenaColors.gold,
      vectorKind: 'spade',
    ),
    AvatarPreset(
      id: 'ruby_phoenix',
      name: 'PHOENIX',
      accent: ArenaColors.ruby,
      vectorKind: 'phoenix',
    ),
  ];

  static AvatarPreset byId(String? id) {
    if (id == null) return presets.first;
    return presets.firstWhere(
      (p) => p.id == id,
      orElse: () => presets.first,
    );
  }

  /// Deterministic esports avatar for bot players so the table always looks vibrant.
  static AvatarPreset forBot(String username) {
    final lower = username.toLowerCase();
    if (lower.contains('nova')) return byId('cyber_sentinel');
    if (lower.contains('cipher')) return byId('emerald_viper');
    if (lower.contains('vector')) return byId('crimson_deck');
    final idx = username.codeUnits.fold<int>(0, (a, b) => a + b) % presets.length;
    return presets[idx];
  }
}

/// Persists the local player's chosen esports avatar and notifies UI live.
class AvatarService {
  AvatarService._();
  static final AvatarService instance = AvatarService._();

  static const _prefKey = 'selected_avatar_id';
  final ValueNotifier<String> selectedId = ValueNotifier<String>('solar_crown');
  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved != null && saved.isNotEmpty) {
        selectedId.value = saved;
      }
    } catch (_) {}
  }

  Future<void> select(String id) async {
    selectedId.value = id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, id);
    } catch (_) {}
  }

  AvatarPreset get current => AvatarCatalog.byId(selectedId.value);
}
