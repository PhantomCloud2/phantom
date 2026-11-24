import 'package:material_ui/material_ui.dart';

/// 统一 Design Tokens（通过 Material 3 ThemeExtension 支持多套 UI / 主题的自适应）
@immutable
class PhantomTokens extends ThemeExtension<PhantomTokens> {
  const PhantomTokens({
    this.cardRadius = 16.0,
    this.smallCardRadius = 12.0,
    this.cardElevation = 4.0,
    this.cardBorderWidth = 0.5,
    this.cardBorderOpacity = 0.2,
    this.connectButtonSize = 100.0,
    this.pageHorizontalPadding = 8.0,
    this.cardPadding = const EdgeInsets.all(16.0),
    this.breakpointCompact = 528.0,
    this.breakpointWide = 768.0,
    this.isNano = false,
  });

  /// 卡片大圆角（用于主要卡片如节点卡片、数据卡片）
  final double cardRadius;

  /// 卡片小圆角（用于次要提示、横幅、标签）
  final double smallCardRadius;

  /// 卡片投影
  final double cardElevation;

  /// 卡片边框宽度
  final double cardBorderWidth;

  /// 卡片边框不透明度
  final double cardBorderOpacity;

  /// 主连接按钮尺寸
  final double connectButtonSize;

  /// 页面左右边距
  final double pageHorizontalPadding;

  /// 卡片内边距
  final EdgeInsets cardPadding;

  /// 紧凑断点
  final double breakpointCompact;

  /// 宽屏断点
  final double breakpointWide;

  /// 是否启用 Nano 品牌视觉体系（供共享弹窗等跨套系组件识别）
  final bool isNano;

  @override
  PhantomTokens copyWith({
    double? cardRadius,
    double? smallCardRadius,
    double? cardElevation,
    double? cardBorderWidth,
    double? cardBorderOpacity,
    double? connectButtonSize,
    double? pageHorizontalPadding,
    EdgeInsets? cardPadding,
    double? breakpointCompact,
    double? breakpointWide,
    bool? isNano,
  }) {
    return PhantomTokens(
      cardRadius: cardRadius ?? this.cardRadius,
      smallCardRadius: smallCardRadius ?? this.smallCardRadius,
      cardElevation: cardElevation ?? this.cardElevation,
      cardBorderWidth: cardBorderWidth ?? this.cardBorderWidth,
      cardBorderOpacity: cardBorderOpacity ?? this.cardBorderOpacity,
      connectButtonSize: connectButtonSize ?? this.connectButtonSize,
      pageHorizontalPadding:
          pageHorizontalPadding ?? this.pageHorizontalPadding,
      cardPadding: cardPadding ?? this.cardPadding,
      breakpointCompact: breakpointCompact ?? this.breakpointCompact,
      breakpointWide: breakpointWide ?? this.breakpointWide,
      isNano: isNano ?? this.isNano,
    );
  }

  @override
  PhantomTokens lerp(PhantomTokens? other, double t) {
    if (other == null) return this;
    return PhantomTokens(
      cardRadius: cardRadius + (other.cardRadius - cardRadius) * t,
      smallCardRadius:
          smallCardRadius + (other.smallCardRadius - smallCardRadius) * t,
      cardElevation:
          cardElevation + (other.cardElevation - cardElevation) * t,
      cardBorderWidth:
          cardBorderWidth + (other.cardBorderWidth - cardBorderWidth) * t,
      cardBorderOpacity: cardBorderOpacity +
          (other.cardBorderOpacity - cardBorderOpacity) * t,
      connectButtonSize: connectButtonSize +
          (other.connectButtonSize - connectButtonSize) * t,
      pageHorizontalPadding: pageHorizontalPadding +
          (other.pageHorizontalPadding - pageHorizontalPadding) * t,
      cardPadding: EdgeInsets.lerp(cardPadding, other.cardPadding, t) ??
          cardPadding,
      breakpointCompact: breakpointCompact +
          (other.breakpointCompact - breakpointCompact) * t,
      breakpointWide: breakpointWide +
          (other.breakpointWide - breakpointWide) * t,
      isNano: t < 0.5 ? isNano : other.isNano,
    );
  }

  /// 快捷获取
  static PhantomTokens of(BuildContext context) {
    return Theme.of(context).extension<PhantomTokens>() ??
        const PhantomTokens();
  }
}

