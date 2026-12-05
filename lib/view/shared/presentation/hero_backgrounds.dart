import 'dart:math';

/// 个人中心顶部随机二次元背景图池（沿用旧版 Nano 与 Phantom 个人中心头图列表）
const List<String> myHeroBackgroundUrls = [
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

/// 从 [myHeroBackgroundUrls] 中随机选取一张顶部背景图 URL
String pickRandomHeroBackgroundUrl([Random? random]) {
  final rng = random ?? Random();
  return myHeroBackgroundUrls[rng.nextInt(myHeroBackgroundUrls.length)];
}
