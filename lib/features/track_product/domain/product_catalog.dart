import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Bundled offline skincare product suggestion for name autocomplete (`AMPM-043`).
class ProductCatalogEntry {
  final String brand;
  final String name;
  final String? variant;
  final ProductType type;
  final UseTime useTime;
  final int? volumeMl;
  final String unit;
  final Set<ActiveIngredient> actives;

  const ProductCatalogEntry({
    required this.brand,
    required this.name,
    this.variant,
    required this.type,
    required this.useTime,
    this.volumeMl,
    this.unit = 'ml',
    this.actives = const {},
  });

  String get displayName =>
      variant == null ? '$brand $name' : '$brand $name ($variant)';

  String get subtitle {
    final parts = <String>[type.label];
    if (volumeMl != null) parts.add('$volumeMl $unit');
    if (actives.isNotEmpty) {
      parts.add(actives.map((a) => a.label).join(', '));
    }
    return parts.join(' · ');
  }
}

/// Curated offline catalog for product name autocomplete (`AMPM-043`).
/// Zero network calls; selecting an entry only prefills editable form fields.
class ProductCatalog {
  static const List<ProductCatalogEntry> entries = [
    // Cleansers
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'Hydrating Facial Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 236,
    ),
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'Foaming Facial Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 236,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'SA Smoothing Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 236,
      actives: {ActiveIngredient.bha},
    ),
    ProductCatalogEntry(
      brand: 'Cetaphil',
      name: 'Gentle Skin Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 250,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'Simple',
      name: 'Refreshing Facial Wash',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 150,
    ),
    ProductCatalogEntry(
      brand: 'COSRX',
      name: 'Low pH Good Morning Gel Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 150,
      actives: {ActiveIngredient.bha},
    ),
    ProductCatalogEntry(
      brand: 'La Roche-Posay',
      name: 'Toleriane Hydrating Gentle Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 400,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'PanOxyl',
      name: 'Acne Foaming Wash',
      variant: '4% BPO',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 170,
      unit: 'g',
      actives: {ActiveIngredient.benzoylPeroxide},
    ),
    ProductCatalogEntry(
      brand: 'Vanicream',
      name: 'Gentle Facial Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
      volumeMl: 237,
    ),

    // Toners & Essences
    ProductCatalogEntry(
      brand: 'Hada Labo',
      name: 'Gokujyun Hydrating Lotion',
      variant: 'Light',
      type: ProductType.toner,
      useTime: UseTime.both,
      volumeMl: 170,
    ),
    ProductCatalogEntry(
      brand: 'Hada Labo',
      name: 'Gokujyun Premium Lotion',
      type: ProductType.toner,
      useTime: UseTime.both,
      volumeMl: 170,
    ),
    ProductCatalogEntry(
      brand: 'Paula\'s Choice',
      name: '2% BHA Liquid Exfoliant',
      type: ProductType.toner,
      useTime: UseTime.pm,
      volumeMl: 118,
      actives: {ActiveIngredient.bha},
    ),
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Glycolic Acid 7% Exfoliating Toner',
      type: ProductType.toner,
      useTime: UseTime.pm,
      volumeMl: 240,
      actives: {ActiveIngredient.aha},
    ),
    ProductCatalogEntry(
      brand: 'COSRX',
      name: 'AHA/BHA Clarifying Treatment Toner',
      type: ProductType.toner,
      useTime: UseTime.pm,
      volumeMl: 150,
      actives: {ActiveIngredient.aha, ActiveIngredient.bha},
    ),
    ProductCatalogEntry(
      brand: 'Round Lab',
      name: '1025 Dokdo Toner',
      type: ProductType.toner,
      useTime: UseTime.both,
      volumeMl: 200,
    ),
    ProductCatalogEntry(
      brand: 'Naturie',
      name: 'Hatomugi Skin Conditioner',
      type: ProductType.toner,
      useTime: UseTime.both,
      volumeMl: 500,
    ),
    ProductCatalogEntry(
      brand: 'Klairs',
      name: 'Supple Preparation Unscented Toner',
      type: ProductType.toner,
      useTime: UseTime.both,
      volumeMl: 180,
      actives: {ActiveIngredient.centella},
    ),
    ProductCatalogEntry(
      brand: 'Some By Mi',
      name: 'AHA BHA PHA 30 Days Miracle Toner',
      type: ProductType.toner,
      useTime: UseTime.pm,
      volumeMl: 150,
      actives: {ActiveIngredient.aha, ActiveIngredient.bha, ActiveIngredient.niacinamide},
    ),

    // Serums & Treatments
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Niacinamide 10% + Zinc 1%',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 30,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Alpha Arbutin 2% + HA',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 30,
      actives: {ActiveIngredient.alphaArbutin},
    ),
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Retinol 0.5% in Squalane',
      type: ProductType.serum,
      useTime: UseTime.pm,
      volumeMl: 30,
      actives: {ActiveIngredient.retinol},
    ),
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Azelaic Acid Suspension 10%',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 30,
      actives: {ActiveIngredient.azelaicAcid},
    ),
    ProductCatalogEntry(
      brand: 'The Ordinary',
      name: 'Lactic Acid 5% + HA',
      type: ProductType.serum,
      useTime: UseTime.pm,
      volumeMl: 30,
      actives: {ActiveIngredient.aha},
    ),
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'Resurfacing Retinol Serum',
      type: ProductType.serum,
      useTime: UseTime.pm,
      volumeMl: 30,
      actives: {ActiveIngredient.retinol, ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'Melano CC',
      name: 'Vitamin C Brightening Essence',
      type: ProductType.serum,
      useTime: UseTime.am,
      volumeMl: 20,
      actives: {ActiveIngredient.vitaminC},
    ),
    ProductCatalogEntry(
      brand: 'SKIN1004',
      name: 'Madagascar Centella Ampoule',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 55,
      actives: {ActiveIngredient.centella},
    ),
    ProductCatalogEntry(
      brand: 'Beauty of Joseon',
      name: 'Glow Deep Serum',
      variant: 'Rice + Alpha-Arbutin',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 30,
      actives: {ActiveIngredient.alphaArbutin},
    ),
    ProductCatalogEntry(
      brand: 'COSRX',
      name: 'Advanced Snail 96 Mucin Power Essence',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 100,
    ),
    ProductCatalogEntry(
      brand: 'Good Molecules',
      name: 'Discoloration Correcting Serum',
      type: ProductType.serum,
      useTime: UseTime.both,
      volumeMl: 30,
      actives: {ActiveIngredient.tranexamicAcid, ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'Differin',
      name: 'Adapalene Gel 0.1%',
      type: ProductType.serum,
      useTime: UseTime.pm,
      volumeMl: 15,
      unit: 'g',
      actives: {ActiveIngredient.retinol},
    ),

    // Moisturizers
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'Moisturizing Cream',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 177,
    ),
    ProductCatalogEntry(
      brand: 'CeraVe',
      name: 'PM Facial Moisturizing Lotion',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 89,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'Neutrogena',
      name: 'Hydro Boost Water Gel',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 50,
      unit: 'g',
    ),
    ProductCatalogEntry(
      brand: 'La Roche-Posay',
      name: 'Cicaplast Baume B5+',
      type: ProductType.moisturizer,
      useTime: UseTime.pm,
      volumeMl: 40,
      actives: {ActiveIngredient.centella},
    ),
    ProductCatalogEntry(
      brand: 'Skintific',
      name: '5X Ceramide Barrier Moisture Gel',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 30,
      unit: 'g',
    ),
    ProductCatalogEntry(
      brand: 'Illiyoon',
      name: 'Ceramide Ato Concentrate Cream',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 200,
    ),
    ProductCatalogEntry(
      brand: 'Vanicream',
      name: 'Daily Facial Moisturizer',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
      volumeMl: 89,
    ),

    // Sunscreens
    ProductCatalogEntry(
      brand: 'Biore',
      name: 'UV Aqua Rich Watery Essence',
      variant: 'SPF 50+ PA++++',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 50,
      unit: 'g',
    ),
    ProductCatalogEntry(
      brand: 'Beauty of Joseon',
      name: 'Relief Sun: Rice + Probiotics',
      variant: 'SPF 50+ PA++++',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 50,
      actives: {ActiveIngredient.niacinamide},
    ),
    ProductCatalogEntry(
      brand: 'La Roche-Posay',
      name: 'Anthelios UVMune 400 Invisible Fluid',
      variant: 'SPF 50+',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 50,
    ),
    ProductCatalogEntry(
      brand: 'Anessa',
      name: 'Perfect UV Sunscreen Skincare Milk',
      variant: 'SPF 50+ PA++++',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 60,
    ),
    ProductCatalogEntry(
      brand: 'Isntree',
      name: 'Hyaluronic Acid Watery Sun Gel',
      variant: 'SPF 50+ PA++++',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 50,
      actives: {ActiveIngredient.niacinamide, ActiveIngredient.centella},
    ),
    ProductCatalogEntry(
      brand: 'SKIN1004',
      name: 'Hyalu-Cica Water-Fit Sun Serum',
      variant: 'SPF 50+ PA++++',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
      volumeMl: 50,
      actives: {ActiveIngredient.centella, ActiveIngredient.niacinamide},
    ),

    // Masks
    ProductCatalogEntry(
      brand: 'Innisfree',
      name: 'Super Volcanic Pore Clay Mask',
      type: ProductType.mask,
      useTime: UseTime.pm,
      volumeMl: 100,
    ),
    ProductCatalogEntry(
      brand: 'Laneige',
      name: 'Water Sleeping Mask',
      type: ProductType.mask,
      useTime: UseTime.pm,
      volumeMl: 70,
    ),
    ProductCatalogEntry(
      brand: 'Mediheal',
      name: 'Tea Tree Essential Sheet Mask',
      type: ProductType.mask,
      useTime: UseTime.pm,
      volumeMl: 24,
      actives: {ActiveIngredient.centella},
    ),
  ];

  /// Returns up to [limit] catalog entries matching [query] (case-insensitive,
  /// all whitespace-separated query tokens must match brand, name, or variant).
  static List<ProductCatalogEntry> search(String query, {int limit = 5}) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.length < 2) return const [];
    final tokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return const [];

    final matches = <ProductCatalogEntry>[];
    for (final entry in entries) {
      final haystack =
          '${entry.brand} ${entry.name} ${entry.variant ?? ''}'.toLowerCase();
      if (tokens.every(haystack.contains)) {
        matches.add(entry);
        if (matches.length >= limit) break;
      }
    }
    return List<ProductCatalogEntry>.unmodifiable(matches);
  }
}
