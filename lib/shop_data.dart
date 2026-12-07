import 'package:flutter/material.dart';

class AstronautSkin {
  const AstronautSkin({
    required this.id,
    required this.name,
    required this.cost,
    required this.previewColor,
    this.colorFilter,
  });

  final String id;
  final String name;
  final int cost;
  final Color previewColor;
  final ColorFilter? colorFilter;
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
const int kHeadStartCost = 3;
const int kHeadStartHops = 2;

const List<AstronautSkin> kAstronautSkins = [
  AstronautSkin(
    id: 'classic',
    name: 'Classic',
    cost: 0,
    previewColor: Color(0xFFE6EEFF),
  ),
  AstronautSkin(
    id: 'neon_cyan',
    name: 'Neon Cyan',
    cost: 5,
    previewColor: Color(0xFF38E4FF),
    colorFilter: ColorFilter.mode(Color(0x5522D3EE), BlendMode.srcATop),
  ),
  AstronautSkin(
    id: 'solar_gold',
    name: 'Solar Gold',
    cost: 15,
    previewColor: Color(0xFFFFC13B),
    colorFilter: ColorFilter.mode(Color(0x5CFFAE00), BlendMode.srcATop),
  ),
  AstronautSkin(
    id: 'crimson_nova',
    name: 'Crimson Nova',
    cost: 30,
    previewColor: Color(0xFFFF4D6D),
    colorFilter: ColorFilter.mode(Color(0x5CFF2E55), BlendMode.srcATop),
  ),
  AstronautSkin(
    id: 'shadow_void',
    name: 'Shadow Void',
    cost: 50,
    previewColor: Color(0xFF9D4EDD),
    colorFilter: ColorFilter.mode(Color(0x666D28D9), BlendMode.srcATop),
  ),
];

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
    cost: 5,
    primaryColor: Color(0xFFFF9F1C),
    secondaryColor: Color(0xFFFFE066),
  ),
  TrailStyle(
    id: 'frost',
    name: 'Frost Ice',
    cost: 15,
    primaryColor: Color(0xFFA5F3FC),
    secondaryColor: Color(0xFFFFFFFF),
  ),
  TrailStyle(
    id: 'plasma',
    name: 'Plasma Pink',
    cost: 25,
    primaryColor: Color(0xFFFF4DFF),
    secondaryColor: Color(0xFF9B5DE5),
  ),
  TrailStyle(
    id: 'rainbow',
    name: 'Galaxy',
    cost: 45,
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
