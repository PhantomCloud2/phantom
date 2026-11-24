import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class FadeTransitionPage<T> extends CustomTransitionPage<T> {
  FadeTransitionPage({
    super.key,
    required super.child,
    Duration duration = const Duration(milliseconds: 300),
  }) : super(
         transitionDuration: duration,
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           var curveTween = CurveTween(curve: Curves.easeIn);
           return FadeTransition(
             opacity: animation.drive(curveTween),
             child: child,
           );
         },
       );
}
