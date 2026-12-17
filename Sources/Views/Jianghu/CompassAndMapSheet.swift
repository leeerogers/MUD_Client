import SwiftUI

/// 单手九宫罗盘与 2D 矢量拓扑地图 (`map`) 双模式抽屉
struct CompassAndMapSheet: View {
    @Bindable var store: MudGameStore
    @State var selectedMode: Int = 1
    @State private var mapZoom: CGFloat = 1.0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("模式", selection: $selectedMode) {
                    Text("九宫罗盘").tag(0)
                    Text("区域舆图").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .onChange(of: selectedMode) { _, mode in
                    if mode == 1 {
                        requestCurrentAreaMap()
                    }
                }

                if selectedMode == 0 {
                    compassDPadView
                } else {
                    vectorAreaMapView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(store.roomName.isEmpty ? "江湖舆图" : store.roomName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("收起") { dismiss() }
                }
            }
        }
    }

    // MARK: - 1. 单手拇指九宫方向罗盘

    private var compassDPadView: some View {
        ScrollView {
            VStack(spacing: 14) {
                // 标准八方 + 中央当前位置九宫格
                let rows: [[(dir: String, label: String)]] = [
                    [("northwest", "西北"), ("north", "正北"), ("northeast", "东北")],
                    [("west", "正西"), ("__CENTER__", store.roomName), ("east", "正东")],
                    [("southwest", "西南"), ("south", "正南"), ("southeast", "东南")]
                ]

                WuxiaCard {
                    VStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { rIdx in
                            HStack(spacing: 10) {
                                ForEach(0..<rows[rIdx].count, id: \.self) { cIdx in
                                    let cell = rows[rIdx][cIdx]
                                    if cell.dir == "__CENTER__" {
                                        Button {
                                            WuxiaHaptics.lightTap()
                                            store.sendCommand("look")
                                        } label: {
                                            VStack(spacing: 3) {
                                                SealStatusBadge("处")
                                                Text(cell.label.isEmpty ? "原地观察" : cell.label)
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                                    .lineLimit(1)
                                            }
                                            .frame(maxWidth: .infinity, minHeight: 62)
                                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 12))
                                        }
                                        .buttonStyle(.plain)
                                    } else {
                                        compassDirectionButton(dir: cell.dir, fallbackLabel: cell.label)
                                    }
                                }
                            }
                        }
                    }
                }

                // 高低地势与进出（上 / 下 / 进入 / 离开 / northup 等）
                let extraDirs = store.roomExits.keys.sorted().filter {
                    !["north", "south", "east", "west", "northeast", "northwest", "southeast", "southwest"].contains($0)
                }
                if !extraDirs.isEmpty {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("台阶 / 秘径 / 进出")
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(extraDirs, id: \.self) { dir in
                                    compassDirectionButton(dir: dir, fallbackLabel: dir)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }

    private func compassDirectionButton(dir: String, fallbackLabel: String) -> some View {
        let dest = store.roomExits[dir]
        let available = dest != nil
        return Button {
            guard available else { return }
            WuxiaHaptics.lightTap()
            store.sendCommand("go \(dir)")
        } label: {
            VStack(spacing: 3) {
                Text(fallbackLabel)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(available ? WuxiaTheme.cinnabarRed : WuxiaTheme.mutedInk.opacity(0.5))
                Text(dest ?? "无路")
                    .font(WuxiaTheme.subheadlineFont)
                    .foregroundStyle(available ? WuxiaTheme.primaryInk : WuxiaTheme.mutedInk.opacity(0.45))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(
                available ? WuxiaTheme.cardBackground : WuxiaTheme.elevatedSlotBackground.opacity(0.45),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        available ? WuxiaTheme.cinnabarRed.opacity(0.45) : WuxiaTheme.hairlineBorder,
                        lineWidth: available ? 1.2 : 0.6
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!available)
    }

    // MARK: - 2. 2D 矢量节点拓扑地图 (`type: "map"`)

    private var vectorAreaMapView: some View {
        VStack(spacing: 10) {
            HStack {
                Text("当前地界：\(store.roomPath.isEmpty ? "未知" : store.roomPath)")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                Spacer()
                Button {
                    mapZoom = max(0.6, mapZoom - 0.25)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .frame(width: 44, height: 44)
                }
                Button {
                    mapZoom = min(2.2, mapZoom + 0.25)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .frame(width: 44, height: 44)
                }
                WuxiaActionChip("刷新舆图", style: .secondary) {
                    requestCurrentAreaMap()
                }
            }
            .padding(.horizontal, 16)

            if store.areaMapNodes.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "map")
                        .font(.largeTitle)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                    Text("该区域暂无绘制舆图，请使用九宫罗盘或江湖快行")
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                }
                Spacer()
            } else {
                ScrollView([.horizontal, .vertical]) {
                    Canvas { context, size in
                        let stepX: CGFloat = 104 * mapZoom
                        let stepY: CGFloat = 62 * mapZoom
                        let xs = store.areaMapNodes.map(\.x)
                        let ys = store.areaMapNodes.map(\.y)
                        let minX = xs.min() ?? 0
                        let minY = ys.min() ?? 0

                        func pointFor(_ node: MudMapNode) -> CGPoint {
                            CGPoint(
                                x: 80 + CGFloat(node.x - minX) * stepX,
                                y: 50 + CGFloat(node.y - minY) * stepY
                            )
                        }

                        // 绘制相邻房间连线
                        for node in store.areaMapNodes {
                            let origin = pointFor(node)
                            for ex in node.exits {
                                let mult = max(1, ex.compactMap { $0.wholeNumberValue }.first ?? 1)
                                var dx = 0, dy = 0
                                if ex.contains("e") { dx += mult }
                                if ex.contains("w") { dx -= mult }
                                if ex.contains("s") { dy += mult }
                                if ex.contains("n") { dy -= mult }
                                if dx != 0 || dy != 0 {
                                    var path = Path()
                                    path.move(to: origin)
                                    path.addLine(to: CGPoint(x: origin.x + CGFloat(dx) * stepX * 0.5, y: origin.y + CGFloat(dy) * stepY * 0.5))
                                    context.stroke(path, with: .color(WuxiaTheme.bronzeGold.opacity(0.5)), lineWidth: 1.8)
                                }
                            }
                        }

                        // 绘制房间节点块与名称
                        for node in store.areaMapNodes {
                            let center = pointFor(node)
                            let isCurrent = (!node.id.isEmpty && node.id == store.roomPath) || (node.id.isEmpty && node.plainName == store.roomName)
                            let rect = CGRect(x: center.x - 42 * mapZoom, y: center.y - 18 * mapZoom, width: 84 * mapZoom, height: 36 * mapZoom)
                            let rounded = Path(roundedRect: rect, cornerRadius: 8)
                            context.fill(rounded, with: .color(isCurrent ? WuxiaTheme.cinnabarRed : WuxiaTheme.cardBackground))
                            context.stroke(rounded, with: .color(isCurrent ? WuxiaTheme.cinnabarRed : WuxiaTheme.bronzeGold.opacity(0.6)), lineWidth: 1.4)
                            let label = Text(node.plainName)
                                .font(.system(size: max(11, 12 * mapZoom), weight: isCurrent ? .bold : .medium))
                                .foregroundStyle(isCurrent ? Color.white : WuxiaTheme.primaryInk)
                            context.draw(label, at: center)
                        }
                    }
                    .frame(width: max(680, 920 * mapZoom), height: max(480, 720 * mapZoom))
                }
                .background(WuxiaTheme.elevatedSlotBackground.opacity(0.5))
            }
        }
    }

    private func requestCurrentAreaMap() {
        store.sendCommand("map here", fromAutomation: true)
    }
}
