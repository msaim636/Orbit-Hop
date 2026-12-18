import 'package:flutter/material.dart';

class AstronautSkin {
  const AstronautSkin({
    required this.id,
    required this.name,
    required this.cost,
    required this.previewColor,
    this.spriteAsset,
    this.shopPreviewAsset,
    this.colorFilter,
  });

  final String id;
  final String name;
  final int cost;
  final Color previewColor;
  final String? spriteAsset;
  final String? shopPreviewAsset;
  final ColorFilter? colorFilter;

  String? get displayAsset => spriteAsset ?? shopPreviewAsset;
}

class TrailStyle {
  const TrailStyle({
    required this.id,
    required this.name,
    required this.cost,
    required this.primaryColor,
    required this.secondaryColor,
    this.isRainbow = false,
  });

  final String id;
  final String name;
  final int cost;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isRainbow;
}

const int kGemReviveCost = 5;
const int kHeadStartCost = 15;
const int kHeadStartHops = 2;

/// Testing flags: set to `true` to unlock all Suits or Trails without spending gems.
const bool kUnlockAllSuitsForTesting = false;
const bool kUnlockAllTrailsForTesting = false;

const List<AstronautSkin> kAstronautSkins = [
  AstronautSkin(
    id: 'classic',
    name: 'Classic',
    cost: 0,
    previewColor: Color(0xFFE6EEFF),
    shopPreviewAsset: 'sprites/01-idle.png',
  ),
  AstronautSkin(
    id: 'red_explorer',
    name: 'Red Explorer',
    cost: 25,
    previewColor: Color(0xFFE53935),
    spriteAsset: 'sprites/skin-red-explorer.png',
  ),
  AstronautSkin(
    id: 'desert_ranger',
    name: 'Desert Ranger',
    cost: 50,
    previewColor: Color(0xFFFF8F00),
    spriteAsset: 'sprites/skin-desert-ranger.png',
  ),
  AstronautSkin(
    id: 'frost_parka',
    name: 'Frost Parka',
    cost: 75,
    previewColor: Color(0xFF38B6FF),
    spriteAsset: 'sprites/skin-frost-parka.png',
  ),
  AstronautSkin(
    id: 'neon_beat',
    name: 'Neon Beat',
    cost: 125,
    previewColor: Color(0xFFC026D3),
    spriteAsset: 'sprites/skin-neon-beat.png',
  ),
  AstronautSkin(
    id: 'cyber_knight',
    name: 'Cyber Knight',
    cost: 200,
    previewColor: Color(0xFF94A3B8),
    spriteAsset: 'sprites/skin-cyber-knight.png',
  ),
  AstronautSkin(
    id: 'magma_core',
    name: 'Magma Core',
    cost: 300,
    previewColor: Color(0xFFFF6D00),
    spriteAsset: 'sprites/skin-magma-core.png',
  ),
  AstronautSkin(
    id: 'solar_blaze',
    name: 'Solar Blaze',
    cost: 400,
    previewColor: Color(0xFFFF3D00),
    spriteAsset: 'sprites/skin-solar-blaze.png',
  ),
  AstronautSkin(
    id: 'celestial_angel',
    name: 'Celestial Angel',
    cost: 500,
    previewColor: Color(0xFFFFD54F),
    spriteAsset: 'sprites/skin-celestial-angel.png',
  ),
];

List<AstronautSkin> get kShopSuits =>
    kAstronautSkins.where((skin) => skin.displayAsset != null).toList();

const List<TrailStyle> kTrailStyles = [
  TrailStyle(
    id: 'cyan',
    name: 'Cosmic Cyan',
    cost: 0,
    primaryColor: Color(0xFF47C5FF),
    secondaryColor: Color(0xFF8CE0CD),
  ),
  TrailStyle(
    id: 'solar',
    name: 'Solar Flare',
    cost: 25,
    primaryColor: Color(0xFFFF9F1C),
    secondaryColor: Color(0xFFFFE066),
  ),
  TrailStyle(
    id: 'frost',
    name: 'Frost Ice',
    cost: 75,
    primaryColor: Color(0xFFA5F3FC),
    secondaryColor: Color(0xFFFFFFFF),
  ),
  TrailStyle(
    id: 'plasma',
    name: 'Plasma Pink',
    cost: 125,
    primaryColor: Color(0xFFFF4DFF),
    secondaryColor: Color(0xFF9B5DE5),
  ),
  TrailStyle(
    id: 'rainbow',
    name: 'Galaxy',
    cost: 225,
    primaryColor: Color(0xFF47C5FF),
    secondaryColor: Color(0xFFFF59B4),
    isRainbow: true,
  ),
];

AstronautSkin findAstronautSkin(String id) => kAstronautSkins.firstWhere(
  (skin) => skin.id == id,
  orElse: () => kAstronautSkins.first,
);

TrailStyle findTrailStyle(String id) => kTrailStyles.firstWhere(
  (trail) => trail.id == id,
  orElse: () => kTrailStyles.first,
);
