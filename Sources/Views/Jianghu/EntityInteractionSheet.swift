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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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
                            }

                            if !detail.rawDesc.isEmpty {
                                Divider()
                                Text(MudRichText.parse(detail.rawDesc).attributed)
                                    .font(WuxiaTheme.logBodyFont)
                                    .lineSpacing(4)
                            }
                        }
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
