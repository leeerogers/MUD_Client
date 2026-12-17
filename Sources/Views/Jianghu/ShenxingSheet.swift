import SwiftUI

/// 「神行」快速移动与自定义地点路标面板
/// - 支持日常/师门快捷直达、扬州城百业与采集点、七大门派山门快速神行；
/// - 支持将普通场景保存为角色专属自定义路标（服务端持久化），严格拦截副本、擂台、武道塔层、悬崖暗阁、住宅帮会镜像及他派内部等特殊地点。
struct ShenxingSheet: View {
    @Bindable var store: MudGameStore

    @State private var selectedSegment: Int = 0 // 0: 快捷神行, 1: 自定义地点
    @State private var aliasDraft: String = ""
    @FocusState private var isAliasFocused: Bool

    private struct PresetTarget: Identifiable {
        let key: String
        let title: String
        let subtitle: String
        let icon: String
        let accent: Color
        var id: String { key }
    }

    private static let dailyAndSectShortcuts: [PresetTarget] = [
        PresetTarget(key: "@home", title: "回住宅", subtitle: "私人府邸", icon: "house.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "@master", title: "寻师父", subtitle: "请教武学", icon: "person.crop.circle.badge.checkmark", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "@mpguanli", title: "门派后勤", subtitle: "职位秘籍", icon: "shippingbox.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "@sm2", title: "师门历练", subtitle: "一键前往", icon: "scroll.fill", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "@ddz", title: "首席请安", subtitle: "同门问候", icon: "hand.raised.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "@banghui", title: "回帮会", subtitle: "帮派驻地", icon: "person.3.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "yz/ymzhengting", title: "衙门正厅", subtitle: "程药发", icon: "building.columns.fill", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "@yamen2", title: "追捕逃犯", subtitle: "一键追踪", icon: "scope", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "wudao/men", title: "武道塔前", subtitle: "塔门入口", icon: "building.2.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "@wudao", title: "闯武道塔", subtitle: "当前挑战层", icon: "flame.fill", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "xiangyang/guangchang", title: "襄阳广场", subtitle: "郭靖军功", icon: "shield.lefthalf.filled", accent: WuxiaTheme.bronzeGold)
    ]

    private static let yangzhouCoreTargets: [PresetTarget] = [
        PresetTarget(key: "yz/guangchang", title: "中央广场", subtitle: "扬州枢纽", icon: "circle.grid.cross.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "yz/wumiao", title: "武庙疗伤", subtitle: "巫医祈福", icon: "cross.case.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "yz/qianzhuang", title: "钱庄仓库", subtitle: "存取储物", icon: "banknote.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/dangpu", title: "荣宝当铺", subtitle: "典当买卖", icon: "bag.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/cangbao", title: "藏宝拍卖", subtitle: "全服竞拍", icon: "sparkles", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/shuyuan", title: "白鹿书院", subtitle: "读书识字", icon: "book.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "yz/wuguan", title: "扬州武馆", subtitle: "基础武学", icon: "figure.martial.arts", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "yz/yaopu", title: "平氏药铺", subtitle: "购药配丹", icon: "leaf.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "yz/neishi", title: "炼药内室", subtitle: "免费丹炉", icon: "flame.circle.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "yz/datiepu", title: "打铁铺", subtitle: "精炼镶嵌", icon: "hammer.fill", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "yz/zhujianlu", title: "铸剑庐", subtitle: "神兵洗练", icon: "wand.and.stars", accent: WuxiaTheme.cinnabarRed),
        PresetTarget(key: "yz/zahuopu", title: "杂货铺", subtitle: "铁镐工具", icon: "cart.fill", accent: WuxiaTheme.secondaryInk),
        PresetTarget(key: "yz/zhengting", title: "福威镖局", subtitle: "林震南", icon: "flag.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/zuixianlou", title: "醉仙楼", subtitle: "酒席茶楼", icon: "cup.and.saucer.fill", accent: WuxiaTheme.secondaryInk),
        PresetTarget(key: "yz/kedian", title: "扬州客店", subtitle: "店小二", icon: "bed.double.fill", accent: WuxiaTheme.secondaryInk)
    ]

    private static let gatheringAndLivingTargets: [PresetTarget] = [
        PresetTarget(key: "yz/kuang", title: "西门矿山", subtitle: "挂机挖矿", icon: "cube.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/yaolin", title: "东门药林", subtitle: "林间采药", icon: "leaf.circle.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "yz/hanshui", title: "汉水南岸", subtitle: "垂钓休闲", icon: "drop.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "yz/work", title: "南门工厂", subtitle: "打工赚银", icon: "gearshape.2.fill", accent: WuxiaTheme.secondaryInk),
        PresetTarget(key: "yz/garments", title: "成衣铺", subtitle: "裁缝打工", icon: "tshirt.fill", accent: WuxiaTheme.secondaryInk),
        PresetTarget(key: "yz/zhongting", title: "中庭冷泉", subtitle: "饮泉歇息", icon: "drop.circle.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "yz/home", title: "售房管家", subtitle: "购置房产", icon: "key.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "yz/banghui", title: "帮会总管", subtitle: "开宗立派", icon: "person.2.badge.gearshape.fill", accent: WuxiaTheme.bronzeGold)
    ]

    private static let sevenSectsTargets: [PresetTarget] = [
        PresetTarget(key: "wd/guangchang", title: "武当派", subtitle: "武当广场", icon: "mountain.2.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "shaolin/guangchang", title: "少林派", subtitle: "少林山门", icon: "bell.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "huashan/zhenyue", title: "华山派", subtitle: "镇岳宫", icon: "bolt.fill", accent: WuxiaTheme.qiAzure),
        PresetTarget(key: "emei/jinding", title: "峨眉派", subtitle: "峨眉金顶", icon: "moon.stars.fill", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "xiaoyao/qingcaop", title: "逍遥派", subtitle: "青草坪", icon: "wind", accent: WuxiaTheme.jadeGreen),
        PresetTarget(key: "gaibang/shudong", title: "丐帮", subtitle: "树洞入口", icon: "flame.fill", accent: WuxiaTheme.bronzeGold),
        PresetTarget(key: "shashou/damen", title: "杀手楼", subtitle: "杀手楼大门", icon: "shield.fill", accent: WuxiaTheme.cinnabarRed)
    ]

    private let gridColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                headerBar
                Divider()

                Picker("神行模式", selection: $selectedSegment) {
                    Text("快捷神行").tag(0)
                    Text("自定义地点 (\(store.shenxingBookmarks.count)/\(store.shenxingMaxCount))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                if let notice = store.shenxingNotice {
                    noticeBanner(notice)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        currentLocationSaveCard

                        if selectedSegment == 0 {
                            if !store.shenxingBookmarks.isEmpty {
                                quickSavedBookmarksSection
                            }
                            presetSection(title: "日常与师门直达", icon: "bolt.circle.fill", targets: Self.dailyAndSectShortcuts)
                            presetSection(title: "扬州城核心百业", icon: "building.2.crop.circle.fill", targets: Self.yangzhouCoreTargets)
                            presetSection(title: "采集打工与起居", icon: "hammer.circle.fill", targets: Self.gatheringAndLivingTargets)
                            presetSection(title: "七大门派山门", icon: "mountain.2.circle.fill", targets: Self.sevenSectsTargets)
                        } else {
                            customBookmarksManageSection
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 24)
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - 顶栏

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "wind")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(WuxiaTheme.jadeGreen)

            VStack(alignment: .leading, spacing: 2) {
                Text("神行千里")
                    .font(WuxiaTheme.titleSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                Text("当前所在：\(store.roomName.isEmpty ? "未知地点" : store.roomName)")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                WuxiaHaptics.lightTap()
                store.shenxingNotice = nil
                store.sendCommand("shenxing", fromAutomation: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                    .frame(width: 36, height: 36)
                    .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("刷新神行地点")

            Button {
                WuxiaHaptics.lightTap()
                store.isShowingShenxingSheet = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                    .frame(width: 36, height: 36)
                    .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭神行面板")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(WuxiaTheme.cardBackground)
    }

    private func noticeBanner(_ notice: (text: String, isError: Bool)) -> some View {
        let tint = notice.isError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
        return HStack(spacing: 8) {
            Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
            Text(notice.text)
                .font(WuxiaTheme.captionFont.weight(.medium))
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - 当前地点保存与特殊地点拦截卡片

    private var currentLocationSaveCard: some View {
        let state = store.effectiveShenxingSaveState
        let alreadySaved = store.shenxingBookmarks.first(where: { $0.path == store.roomPath })

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: state.canSave ? "mappin.and.ellipse" : "lock.shield.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(state.canSave ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)
                Text(alreadySaved != nil ? "当前地点已收藏（可修改名称）" : "保存当前位置为自定义地点")
                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.primaryInk)
                Spacer()
                Text("\(store.shenxingBookmarks.count)/\(store.shenxingMaxCount)")
                    .font(WuxiaTheme.monoNumberFont)
                    .foregroundStyle(WuxiaTheme.mutedInk)
            }

            if state.canSave {
                HStack(spacing: 8) {
                    TextField(
                        alreadySaved.map { "已存为「\($0.alias)」，输入可改名" } ?? "自定义名称（留空默认房间名）",
                        text: $aliasDraft
                    )
                    .font(WuxiaTheme.subheadlineFont)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isAliasFocused)
                    .submitLabel(.done)
                    .onSubmit { saveCurrentLocation() }
                    .padding(.horizontal, 11)
                    .frame(height: 40)
                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    Button {
                        saveCurrentLocation()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: alreadySaved != nil ? "square.and.pencil" : "plus.circle.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text(alreadySaved != nil ? "更新" : "保存地点")
                                .font(WuxiaTheme.subheadlineFont.weight(.bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .frame(height: 40)
                        .background(WuxiaTheme.jadeGreen, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "nosign")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("特殊地点不可保存")
                            .font(WuxiaTheme.captionFont.weight(.bold))
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                        Text(state.reason.isEmpty ? "当前区域设有禁制，不可保存为自定义神行路标。" : state.reason)
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(WuxiaTheme.cinnabarRed.opacity(0.09), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        .padding(12)
        .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 1)
        )
    }

    // MARK: - 快捷页顶部的已收藏自定义路标速达区

    private var quickSavedBookmarksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("我的自定义地点", systemImage: "bookmark.fill")
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                Spacer()
                Button {
                    WuxiaHaptics.lightTap()
                    selectedSegment = 1
                } label: {
                    Text("管理")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.jadeGreen)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(store.shenxingBookmarks) { bm in
                    let isHere = bm.path == store.roomPath
                    Button {
                        WuxiaHaptics.lightTap()
                        store.shenxingNotice = nil
                        store.sendCommand("shenxing to \(bm.index)", fromAutomation: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Image(systemName: isHere ? "location.fill" : "bookmark.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(isHere ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                                Text(bm.alias)
                                    .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                    .lineLimit(1)
                            }
                            Text(bm.roomName)
                                .font(.system(size: 11))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isHere ? WuxiaTheme.jadeGreen.opacity(0.13) : WuxiaTheme.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isHere ? WuxiaTheme.jadeGreen.opacity(0.6) : WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 预设快速神行网格

    private func presetSection(title: String, icon: String, targets: [PresetTarget]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(WuxiaTheme.sectionSerifFont)
                .foregroundStyle(WuxiaTheme.primaryInk)

            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(targets) { item in
                    let isHere = !item.key.hasPrefix("@") && item.key == store.roomPath
                    Button {
                        WuxiaHaptics.lightTap()
                        store.shenxingNotice = nil
                        store.sendCommand("shenxing go \(item.key)", fromAutomation: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(isHere ? WuxiaTheme.jadeGreen : item.accent)
                                Text(item.title)
                                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                    .lineLimit(1)
                            }
                            Text(isHere ? "当前所在" : item.subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(isHere ? WuxiaTheme.jadeGreen : WuxiaTheme.mutedInk)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isHere ? WuxiaTheme.jadeGreen.opacity(0.13) : WuxiaTheme.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isHere ? WuxiaTheme.jadeGreen.opacity(0.6) : WuxiaTheme.hairlineBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 自定义地点管理列表

    private var customBookmarksManageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("规则说明：副本秘境、比武擂台、武道塔挑战层、襄阳城墙战区、悬崖暗阁秘境、客栈客房、私人住宅与帮会镜像、以及非本门派内部区域均属特殊地点，不可保存。")
                .font(WuxiaTheme.captionFont)
                .foregroundStyle(WuxiaTheme.mutedInk)
                .padding(.horizontal, 2)

            if store.shenxingBookmarks.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bookmark.slash")
                        .font(.system(size: 26))
                        .foregroundStyle(WuxiaTheme.mutedInk)
                    Text("尚未保存任何自定义地点")
                        .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                    Text("漫步至普通街巷、商铺或本门派场景后，点击上方「保存地点」即可一键记录。")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .padding(.horizontal, 16)
                .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 1)
                )
            } else {
                ForEach(store.shenxingBookmarks) { bm in
                    let isHere = bm.path == store.roomPath
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(bm.alias)
                                    .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                if isHere {
                                    Text("当前所在")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(WuxiaTheme.jadeGreen)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(WuxiaTheme.jadeGreen.opacity(0.14), in: Capsule())
                                }
                            }
                            Text(bm.roomName)
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 6)

                        Button {
                            WuxiaHaptics.lightTap()
                            store.shenxingNotice = nil
                            store.sendCommand("shenxing to \(bm.index)", fromAutomation: true)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 11, weight: .bold))
                                Text("前往")
                                    .font(WuxiaTheme.captionFont.weight(.bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(WuxiaTheme.jadeGreen, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            WuxiaHaptics.lightTap()
                            store.shenxingNotice = nil
                            store.sendCommand("shenxing del \(bm.index)", fromAutomation: true)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                                .frame(width: 36, height: 36)
                                .background(WuxiaTheme.cinnabarRed.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删除路标 \(bm.alias)")
                    }
                    .padding(12)
                    .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(isHere ? WuxiaTheme.jadeGreen.opacity(0.55) : WuxiaTheme.hairlineBorder, lineWidth: 1)
                    )
                }
            }
        }
    }

    private func saveCurrentLocation() {
        WuxiaHaptics.lightTap()
        isAliasFocused = false
        let cleaned = aliasDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            store.sendCommand("shenxing add", fromAutomation: true)
        } else {
            store.sendCommand("shenxing add \(cleaned)", fromAutomation: true)
        }
        aliasDraft = ""
    }
}
