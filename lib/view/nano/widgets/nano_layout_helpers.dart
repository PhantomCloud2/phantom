import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// 将子组件向上平移 [offsetY]（通常为负值，如 -34.0），
/// 同时真实缩减布局高度，消除 `Transform.translate` 遗留的幽灵空白高度。
/// 并正确映射绘制与命中测试偏移，保证子组件内的所有点击和手势正常响应。
class NanoOverlapShift extends SingleChildRenderObjectWidget {
  final double offsetY;

  const NanoOverlapShift({
    super.key,
    required this.offsetY,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderNanoOverlapShift(offsetY: offsetY);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNanoOverlapShift renderObject,
  ) {
    renderObject.offsetY = offsetY;
  }
}

class RenderNanoOverlapShift extends RenderShiftedBox {
  double _offsetY;

  RenderNanoOverlapShift({required double offsetY, RenderBox? child})
      : _offsetY = offsetY,
        super(child);

  double get offsetY => _offsetY;
  set offsetY(double value) {
    if (_offsetY != value) {
      _offsetY = value;
      markNeedsLayout();
    }
  }

  @override
  void performLayout() {
    if (child != null) {
      child!.layout(constraints, parentUsesSize: true);
      // 当 offsetY 为负数时，实际有效布局高度相应缩减
      final effectiveHeight = math.max(0.0, child!.size.height + offsetY);
      size = constraints.constrain(Size(child!.size.width, effectiveHeight));
      (child!.parentData! as BoxParentData).offset = Offset(0, offsetY);
    } else {
      size = constraints.constrain(Size.zero);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // 子组件在负 offsetY 方向可能超出自身 size 顶部（如上浮重叠在 Hero 上的卡片头部按钮），
    // 不能先用 size.contains(position) 截断，需直接委托 hitTestChildren 做偏移命中检测。
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return size.contains(position) && hitTestSelf(position);
  }
}

/// 动态自适应底部留白容器：
/// 在单次布局遍历中测量内容实际高度 [child.size.height] 与可用视口高度 [viewportHeight - bottomNavPadding]：
/// - 若内容可以在底部导航栏上方完整显示（fits == true），则不追加额外底部留白（bottomSpacing = 0），
///   此时总高度 ≤ 视口高度，使 `maxScrollExtent == 0`，锁定页面禁止多余上拉；
/// - 若内容超出可用视口高度（fits == false，如小屏手机），则自动追加 [bottomNavPadding]，
///   保证用户可顺畅向下滚动且滑至底端时最后一项内容不被底部悬浮导航栏遮挡。
class NanoAutoBottomSpacing extends SingleChildRenderObjectWidget {
  final double viewportHeight;
  final double bottomNavPadding;

  const NanoAutoBottomSpacing({
    super.key,
    required this.viewportHeight,
    required this.bottomNavPadding,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderNanoAutoBottomSpacing(
        viewportHeight: viewportHeight,
        bottomNavPadding: bottomNavPadding,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNanoAutoBottomSpacing renderObject,
  ) {
    renderObject
      ..viewportHeight = viewportHeight
      ..bottomNavPadding = bottomNavPadding;
  }
}

class RenderNanoAutoBottomSpacing extends RenderShiftedBox {
  double _viewportHeight;
  double _bottomNavPadding;

  RenderNanoAutoBottomSpacing({
    required double viewportHeight,
    required double bottomNavPadding,
    RenderBox? child,
  })  : _viewportHeight = viewportHeight,
        _bottomNavPadding = bottomNavPadding,
        super(child);

  double get viewportHeight => _viewportHeight;
  set viewportHeight(double value) {
    if (_viewportHeight != value) {
      _viewportHeight = value;
      markNeedsLayout();
    }
  }

  double get bottomNavPadding => _bottomNavPadding;
  set bottomNavPadding(double value) {
    if (_bottomNavPadding != value) {
      _bottomNavPadding = value;
      markNeedsLayout();
    }
  }

  @override
  void performLayout() {
    if (child != null) {
      child!.layout(constraints, parentUsesSize: true);
      final double contentHeight = child!.size.height;
      final double availableHeight = math.max(
        0.0,
        _viewportHeight - _bottomNavPadding,
      );

      final bool fits = contentHeight <= availableHeight;
      final double totalHeight =
          fits ? contentHeight : (contentHeight + _bottomNavPadding);

      size = constraints.constrain(Size(child!.size.width, totalHeight));
      (child!.parentData! as BoxParentData).offset = Offset.zero;
    } else {
      size = constraints.constrain(Size.zero);
    }
  }
}
