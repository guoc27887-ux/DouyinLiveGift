# DouyinLiveGift

抖音直播间本地刷礼物插件（rootless deb）：hook 送礼入口方法，拦下发送、
零扣真钻，只在本机播礼物特效与榜单显示。

- v0.0.1 探针版：运行时只读枚举类与方法，定位 sendGiftWithGiftId:config:count:...
  所在的类与完整签名，报告复制到剪贴板并写入沙盒 Documents/DouyinLiveGiftProbe.txt。
