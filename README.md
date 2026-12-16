# MUD_Client (iOS Native SwiftUI Portrait Client)

基于纯原生 **`Swift + SwiftUI` (iOS 17.0+)** 构建的竖屏武侠文字 MUD 客户端（仅包含客户端 UI 与协议解析层，不含任何游戏服务端代码）。

## 核心特性

- **「玄墨金石」双模自适应视觉**：跟随 iOS 系统浅色/深色外观切换，内置经典 MUD 16 色与七档品阶色双模对比度校准（WCAG AA $\ge 4.5:1$）及 Dynamic Type 动态字号支持。
- **主屏直观方位盘（上北下南 · 左西右东）**：主战屏直接内嵌九宫十字房间移动盘、2D `Canvas` 矢量区域拓扑地图、单行紧凑环形冷却招式栏与刷屏日志自动合并。
- **纯 Swift JSON5 与富文本引擎**：零第三方依赖递归下降解析紧凑 JS 对象字面量数据包与 `<cmd>` 内联交互富文本标签。
- **0.2s 无感断线热重连与 Keychain 多号管理**：支持 `ws://IP:Port` 直连与 `wss://Domain/ws` 单端口反向代理隧道，以及基于 `JavaScriptCore` 的本地定时触发/挂机脚本沙盒。

## 本地编译（macOS + Xcode 16+）

```bash
brew install xcodegen
xcodegen generate
open WuShenMud.xcodeproj
```

或使用脚本一键构建免签 `.ipa`（适用于 SideStore / AltStore / TrollStore / Feather 自签安装）：

```bash
chmod +x scripts/build-unsigned-ipa.sh
./scripts/build-unsigned-ipa.sh
```

## License

[MIT](LICENSE)
