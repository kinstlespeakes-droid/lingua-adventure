import 'package:material_ui/material_ui.dart';

/// Greyed-out, non-interactive sample sticker shown when the child owns none yet.
class SampleStickerChip extends StatelessWidget {
  const SampleStickerChip({super.key, required this.item});

  final ShelfItem item;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.45,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFBDBDBD)),
        ),
        child: Text(
          '${item.emoji} ${item.name} \u00b7 \u793a\u4f8b',
          style: const TextStyle(fontSize: 15, color: Color(0xFF616161)),
        ),
      ),
    );
  }
}

class ShelfItem {
  const ShelfItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.price,
    required this.category, // 'sticker' | 'skin'
    required this.color,
    this.description = '',
  });

  final String id;
  final String name;
  final String emoji;
  final int price;
  final String category;
  final Color color;
  final String description;
}

const List<ShelfItem> starZoneShelfItems = [
  ShelfItem(
    id: 'sticker_sunflower',
    name: '向日葵贴纸',
    emoji: '🌻',
    price: 5,
    category: 'sticker',
    color: Color(0xFFFFF8E1),
    description: '可贴在画板、宠物小窝与城堡',
  ),
  ShelfItem(
    id: 'sticker_rainbow',
    name: '彩虹桥贴纸',
    emoji: '🌈',
    price: 8,
    category: 'sticker',
    color: Color(0xFFE1F5FE),
    description: '可贴在画板、宠物小窝与城堡',
  ),
  ShelfItem(
    id: 'sticker_rocket',
    name: '小火箭贴纸',
    emoji: '🚀',
    price: 12,
    category: 'sticker',
    color: Color(0xFFF3E5F5),
    description: '可贴在画板、宠物小窝与城堡',
  ),
  ShelfItem(
    id: 'sticker_trophy',
    name: '金奖杯贴纸',
    emoji: '🏆',
    price: 15,
    category: 'sticker',
    color: Color(0xFFFFF3E0),
    description: '可贴在画板、宠物小窝与城堡',
  ),
  ShelfItem(
    id: 'skin_candy_garden',
    name: '糖果花园皮肤',
    emoji: '🌸',
    price: 25,
    category: 'skin',
    color: Color(0xFFFCE4EC),
    description: '装扮宠物小窝与首页主题氛围',
  ),
  ShelfItem(
    id: 'skin_starlight_sky',
    name: '星空奇境皮肤',
    emoji: '🌌',
    price: 35,
    category: 'skin',
    color: Color(0xFFE8EAF6),
    description: '装扮宠物小窝与首页主题氛围',
  ),
];
