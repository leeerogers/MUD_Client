import SwiftUI

/// NPC / 怪物 / 玩家 / 场景物体交互抽屉 (`type: "item"`)
struct EntityInteractionSheet: View {
    @Bindable var store: MudGameStore
    let detail: MudEntityDetail
    @Environment(\.dismiss) private var dismiss

    private var liveEntity: MudRoomEntity? {
        store.roomEntities.first(where: { $0.id == detail.id })
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var isMyQuestTarget: Bool {
        guard let live = liveEntity else { return false }
        return store.isMyQuestTarget(live)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isMyQuestTarget {
                        let isSectQuest = (liveEntity?.questTag == "师门")
                        HStack(spacing: 8) {
                            Image(systemName: "scope")
                                .font(.subheadline.weight(.black))
                                .foregroundStyle(.white)
                            Text(isSectQuest ? "师门除恶目标 · 此人正是本门指派你清剿的恶徒" : "海捕飞签目标 · 此人正是你奉命缉拿的要犯")
                                .font(WuxiaTheme.captionFont.weight(.bold))
                                .foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(MudRichText.parse(detail.rawName).attributed)
                                .font(WuxiaTheme.titleSerifFont)

                            if let live = liveEntity, !live.isGroundObject {
                                VitalsDualBar(
                                    hp: live.hp,
                                    maxHp: live.maxHp,
                                    mp: live.mp,
                                    maxMp: live.maxMp
                                )

                                if !live.buffs.isEmpty {
                                    TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                                        VStack(alignment: .leading, spacing: 6) {
                                            ForEach(live.buffs) { buff in
                                                let tint = buff.isDownside ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
                                                HStack(alignment: .top, spacing: 6) {
                                                    Text("\(buff.name)\(buff.count > 1 ? "×\(buff.count)" : "")")
                                                        .font(.caption.weight(.bold))
                                                        .foregroundStyle(tint)
                                                    if !buff.effectDesc.isEmpty {
                                                        Text(MudRichText.stripAllTags(buff.effectDesc))
                                                            .font(.caption)
                                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                                    }
                                                    Spacer(minLength: 4)
                                                    if let rem = buff.remainingSeconds(at: timeline.date) {
                                                        Text("\(Int(ceil(rem)))s")
                                                            .font(.system(.caption2, design: .monospaced, weight: .bold))
                                                            .foregroundStyle(tint)
                                                    }
                                                }
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 5)
                                                .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 7))
                                            }
                                        }
                                    }
                                    .onAppear {
                                        store.requestBuffDetailsSync(for: live.id)
                                    }
                                }
                            }

                            if !detail.rawDesc.isEmpty {
                                Divider()
                                Text(MudRichText.parse(detail.rawDesc).attributed)
                                    .font(WuxiaTheme.logBodyFont)
                                    .lineSpacing(4)
                            }

                            if let eqDesc = store.inspectedEntityEquipDesc, !eqDesc.isEmpty {
                                Divider()
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Label("穿戴装备详情", systemImage: "shield.lefthalf.filled")
                                            .font(WuxiaTheme.captionFont.weight(.bold))
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                        Spacer()
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.15)) {
                                                store.inspectedEntityEquipDesc = nil
                                            }
                                        } label: {
                                            Text("收起")
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(MudRichText.parse(eqDesc).attributed)
                                        .font(WuxiaTheme.logBodyFont)
                                        .lineSpacing(3)
                                }
                                .padding(10)
                                .background(
                                    WuxiaTheme.elevatedSlotBackground.opacity(0.8),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                            }
                        }
                    }

                    if isMyQuestTarget && !detail.id.isEmpty {
                        let isSectQuest = (liveEntity?.questTag == "师门")
                        Button {
                            WuxiaHaptics.heavySkillCast()
                            store.sendCommand("kill \(detail.id)")
                            dismiss()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "bolt.shield.fill")
                                    .font(.subheadline.weight(.bold))
                                Text(isSectQuest ? "拔刃除恶（立即击杀恶徒）" : "拔刃缉拿（立即击杀目标）")
                                    .font(WuxiaTheme.subheadlineFont.weight(.bold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .shadow(color: WuxiaTheme.cinnabarRed.opacity(0.35), radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                    }

                    if !detail.commands.isEmpty {
                        LazyVGrid(columns: gridColumns, spacing: 10) {
                            ForEach(detail.commands) { btn in
                                let isDanger = btn.cmd.hasPrefix("kill ") || btn.name.contains("杀")
                                let isGold = btn.cmd.hasPrefix("list ") || btn.cmd.hasPrefix("bai ") || btn.cmd.hasPrefix("xue ")
                                WuxiaActionChip(
                                    btn.name,
                                    style: isDanger ? .danger : (isGold ? .gold : .secondary)
                                ) {
                                    store.sendCommand(btn.cmd)
                                    dismiss()
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(detail.id.isEmpty || liveEntity?.isGroundObject == true ? "器物与场景察看" : "人物察看")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
