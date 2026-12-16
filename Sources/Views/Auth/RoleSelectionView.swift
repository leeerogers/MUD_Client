import SwiftUI

/// 角色名录选择与先天四维（总和 80、单项 15~30）创角工坊
struct RoleSelectionView: View {
    @Bindable var store: MudGameStore

    @State private var roleName: String = ""
    @State private var gender: Int = 1 // 1 男 2 女
    @State private var strStat: Int = 20
    @State private var conStat: Int = 20
    @State private var dexStat: Int = 20
    @State private var intStat: Int = 20
    @State private var rolePendingDelete: MudRoleSummary?

    private static let sampleSurnames = ["令狐", "独孤", "慕容", "宇文", "苏", "沈", "陆", "顾", "叶", "萧", "林", "楚"]
    private static let sampleGivenNames = ["无忌", "云飞", "清扬", "长风", "惊鸿", "知秋", "若雪", "凌霜", "听雨", "星河", "玄策", "子衿"]

    private var totalStats: Int {
        strStat + conStat + dexStat + intStat
    }

    private var remainingPoints: Int {
        80 - totalStats
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // 已有角色列表
                    if !store.availableRoles.isEmpty {
                        WuxiaCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("麾下侠客")
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)

                                ForEach(store.availableRoles) { role in
                                    HStack(spacing: 12) {
                                        SealStatusBadge(String(role.name.prefix(1)))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(role.name)
                                                .font(WuxiaTheme.titleSerifFont)
                                                .foregroundStyle(WuxiaTheme.primaryInk)
                                            Text(role.title)
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                        }
                                        Spacer()
                                        WuxiaActionChip("入世", systemImage: "arrow.right.circle.fill", style: .primary) {
                                            store.enterWorld(with: role)
                                        }
                                        Button {
                                            rolePendingDelete = role
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(WuxiaTheme.mutedInk)
                                                .frame(width: 44, height: 44)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("删除角色 \(role.name)")
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }

                    // 创立新角色卡片
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("创立新侠客")
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                Spacer()
                                Text("余点：\(remainingPoints)")
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(remainingPoints == 0 ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)
                            }

                            HStack(spacing: 10) {
                                TextField("侠客名号（2~5个汉字）", text: $roleName)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 46)
                                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                                WuxiaActionChip("随机名号", systemImage: "dice", style: .gold) {
                                    let s = Self.sampleSurnames.randomElement() ?? "萧"
                                    let g = Self.sampleGivenNames.randomElement() ?? "长风"
                                    roleName = String((s + g).prefix(4))
                                }
                            }

                            Picker("性别", selection: $gender) {
                                Text("男性侠客").tag(1)
                                Text("女性侠客").tag(2)
                            }
                            .pickerStyle(.segmented)

                            // 四大流派一键配点模板
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    presetChip("均衡侠客", s: 20, c: 20, d: 20, i: 20)
                                    presetChip("剑宗敏攻", s: 22, c: 17, d: 26, i: 15)
                                    presetChip("内家高悟", s: 15, c: 22, d: 15, i: 28)
                                    presetChip("金刚体魄", s: 26, c: 24, d: 15, i: 15)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)

                            statRow(title: "先天臂力", desc: "影响攻击力与招架", value: $strStat)
                            statRow(title: "先天根骨", desc: "影响气血上限、内力与防御", value: $conStat)
                            statRow(title: "先天身法", desc: "影响命中、躲闪与出招攻速", value: $dexStat)
                            statRow(title: "先天悟性", desc: "影响读书、请教与练习效率", value: $intStat)

                            if let err = store.roleCreationError {
                                Label(err, systemImage: "exclamationmark.triangle.fill")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                            }

                            Button {
                                WuxiaHaptics.mediumImpact()
                                store.createRole(
                                    name: roleName,
                                    gender: gender,
                                    str: strStat,
                                    con: conStat,
                                    dex: dexStat,
                                    intStat: intStat
                                )
                            } label: {
                                Text(remainingPoints == 0 ? "铸就侠名 · 踏入江湖" : "请将 80 点先天禀赋分配完毕（差 \(remainingPoints) 点）")
                                    .font(.system(.subheadline, design: .serif, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity, minHeight: 50)
                                    .background(
                                        remainingPoints == 0 ? WuxiaTheme.cinnabarRed : WuxiaTheme.mutedInk,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(remainingPoints != 0)
                        }
                    }
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("选择侠客")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("切换账号") {
                        store.logoutToAuth()
                    }
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                }
            }
            .alert("确认隐退删号？", isPresented: Binding(
                get: { rolePendingDelete != nil },
                set: { if !$0 { rolePendingDelete = nil } }
            )) {
                Button("取消", role: .cancel) { rolePendingDelete = nil }
                Button("确认删除", role: .destructive) {
                    if let role = rolePendingDelete {
                        store.sendCommand("deleterole \(role.id)", fromAutomation: true)
                    }
                    rolePendingDelete = nil
                }
            } message: {
                Text("删除角色「\(rolePendingDelete?.name ?? "")」后将移入备份库且无法在客户端恢复。")
            }
        }
    }

    private func presetChip(_ label: String, s: Int, c: Int, d: Int, i: Int) -> some View {
        WuxiaActionChip(label, style: .secondary) {
            strStat = s; conStat = c; dexStat = d; intStat = i
        }
    }

    private func statRow(title: String, desc: String, value: Binding<Int>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(WuxiaTheme.subheadlineFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                Text(desc)
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.secondaryInk)
            }
            Spacer()
            HStack(spacing: 6) {
                Button {
                    if value.wrappedValue > 15 {
                        WuxiaHaptics.lightTap()
                        value.wrappedValue -= 1
                    }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(value.wrappedValue > 15 ? WuxiaTheme.primaryInk : WuxiaTheme.mutedInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)

                Text("\(value.wrappedValue)")
                    .font(WuxiaTheme.monoNumberFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .frame(width: 30, alignment: .center)

                Button {
                    if value.wrappedValue < 30 && remainingPoints > 0 {
                        WuxiaHaptics.lightTap()
                        value.wrappedValue += 1
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle((value.wrappedValue < 30 && remainingPoints > 0) ? WuxiaTheme.cinnabarRed : WuxiaTheme.mutedInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
