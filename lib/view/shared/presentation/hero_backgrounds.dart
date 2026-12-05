import 'dart:math';

/// Touhou 随机背景图接口
const String touhouRandomBackgroundUrl =
    'https://img.paulzzh.com/touhou/random';

const List<String> _legacyHeroBackgroundUrls = [
  'https://kycloud3.koyoo.cn/202507310988720250731010313385.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD01000fDYSK0ZvIKf.jpg',
  'https://kycloud3.koyoo.cn/2025073196016202507310105442120.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD01004ETFl73qzuGt.jpg',
  'https://kycloud3.koyoo.cn/202507316e56c202507310110439476.png',
  'https://g.gtimg.cn/music/photo_new/T053XD01000eumPW2VzfBk.jpg',
  'https://kycloud3.koyoo.cn/20250731f2d2820250731011733325.png',
  'https://g.gtimg.cn/music/photo_new/T053XD01000nyb7u3ZwPA8.png',
  'https://kycloud3.koyoo.cn/202507312db9d202507310117537805.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD01001uXcoJ0NzyaL.jpg',
  'https://kycloud3.koyoo.cn/2025073147629202507310118205487.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD010029Kc8r2weatK.png',
  'https://kycloud3.koyoo.cn/202507316cc8e202507310118405629.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD01002FfLkw4NmPhM.png',
  'https://kycloud3.koyoo.cn/2025073127368202507310119526518.png',
  'https://g.gtimg.cn/music/photo_new/T053XD01004b3l4N1Zj4Vg.jpg',
  'https://kycloud3.koyoo.cn/2025073172c57202507310120217783.jpg',
  'https://g.gtimg.cn/music/photo_new/T053XD01004deuaG4N49wb.png',
];

/// 移动端个人中心顶部随机背景图池（包含原有固定图池与 Touhou 随机图接口）
const List<String> myHeroBackgroundUrls = [
  ..._legacyHeroBackgroundUrls,
  touhouRandomBackgroundUrl,
];

int? _heroBackgroundTurn;

/// 在原有固定图池与 [touhouRandomBackgroundUrl] 之间轮询选取一张背景图 URL
String pickRandomHeroBackgroundUrl([Random? random]) {
  final rng = random ?? Random();
  final turn = _heroBackgroundTurn ??= rng.nextInt(2);
  _heroBackgroundTurn = turn + 1;
  if (turn.isOdd) {
    return touhouRandomBackgroundUrl;
  }
  return _legacyHeroBackgroundUrls[rng.nextInt(_legacyHeroBackgroundUrls.length)];
}

/// 当当前背景图加载失败时，从 [myHeroBackgroundUrls] 中选择一张未失败过的候选图，
/// 优先切换到与最近失败 URL 不同域名的静态图源，降低单站点抖动或限流的影响。
String? pickFallbackHeroBackgroundUrl(
  Set<String> failedUrls, {
  String? lastFailedUrl,
  Random? random,
}) {
  final rng = random ?? Random();
  final lastHost = lastFailedUrl == null
      ? null
      : Uri.tryParse(lastFailedUrl)?.host;

  final differentHostLegacy = <String>[
    for (final url in _legacyHeroBackgroundUrls)
      if (!failedUrls.contains(url) &&
          (lastHost == null || Uri.tryParse(url)?.host != lastHost))
        url,
  ];
  if (differentHostLegacy.isNotEmpty) {
    return differentHostLegacy[rng.nextInt(differentHostLegacy.length)];
  }

  final remaining = <String>[
    for (final url in myHeroBackgroundUrls)
      if (!failedUrls.contains(url)) url,
  ];
  if (remaining.isEmpty) return null;
  return remaining[rng.nextInt(remaining.length)];
}
