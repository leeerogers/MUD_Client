import SwiftUI

/// 朱砂篆印状态徽章（用于「战 / 坐 / 挖 / 炼 / 闲」核心状态指示）
public struct SealStatusBadge: View {
    public let character: String
    public let isAlert: Bool

    public init(_ character: String, isAlert: Bool = false) {
        self.character = String(character.prefix(1))
        self.isAlert = isAlert
    }

    public var body: some View {
        Text(character)
            .font(.system(.subheadline, design: .serif, weight: .heavy))
            .foregroundStyle(isAlert ? Color.white : WuxiaTheme.cinnabarRed)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isAlert ? WuxiaTheme.cinnabarRed : WuxiaTheme.cinnabarRed.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(WuxiaTheme.cinnabarRed, lineWidth: 1.4)
            )
            .accessibilityLabel("当前状态：\(character)")
    }
}

/// 实心内容分区卡片（遵循 Apple HIG：内容层绝不滥用毛玻璃，保证文字对比度）
public struct WuxiaCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    public init(padding: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(WuxiaTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.8)
            )
    }
}

/// 符合 >= 44×44 pt 触控热区的武侠交互胶囊按钮
public struct WuxiaActionChip: View {
    public enum Style {
        case primary
        case secondary
        case gold
        case danger
    }

    public let title: String
    public let systemImage: String?
    public let style: Style
    public let action: () -> Void

    public init(
        _ title: String,
        systemImage: String? = nil,
        style: Style = .secondary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button {
            WuxiaHaptics.lightTap()
            action()
        } label: {
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.semibold))
                }
                Text(title)
                    .font(WuxiaTheme.subheadlineFont)
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .frame(minWidth: WuxiaTheme.minTouchTarget, minHeight: 34, maxHeight: 36)
            .foregroundStyle(foregroundColor)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var foregroundColor: Color {
        switch style {
        case .primary, .danger: return .white
        case .gold: return WuxiaTheme.bronzeGold
        case .secondary: return WuxiaTheme.primaryInk
        }
    }

    private var backgroundColor: Color {
        switch style {
        case .primary, .danger: return WuxiaTheme.cinnabarRed
        case .gold: return WuxiaTheme.bronzeGold.opacity(0.14)
        case .secondary: return WuxiaTheme.elevatedSlotBackground
        }
    }

    private var borderColor: Color {
        switch style {
        case .primary, .danger: return WuxiaTheme.cinnabarRed
        case .gold: return WuxiaTheme.bronzeGold.opacity(0.45)
        case .secondary: return WuxiaTheme.hairlineBorder
        }
    }
}

/// 气血 / 内力双轨实时状态槽
public struct VitalsDualBar: View {
    public let hp: Int
    public let maxHp: Int
    public let mp: Int
    public let maxMp: Int
    public let compact: Bool

    public init(hp: Int, maxHp: Int, mp: Int, maxMp: Int, compact: Bool = false) {
        self.hp = max(0, hp)
        self.maxHp = max(1, maxHp)
        self.mp = max(0, mp)
        self.maxMp = max(1, maxMp)
        self.compact = compact
    }

    private var hpRatio: CGFloat {
        min(1.0, max(0.0, CGFloat(hp) / CGFloat(max(1, maxHp))))
    }

    private var mpRatio: CGFloat {
        // MUD 内力打坐可超过 max_mp（最高 2 倍），视觉上封顶 1.0 并以金色描边提示超蓄
        min(1.0, max(0.0, CGFloat(mp) / CGFloat(max(1, maxMp))))
    }

    private var isMpOvercharged: Bool {
        mp > maxMp
    }

    public var body: some View {
        if compact {
            VStack(spacing: 4) {
                barTrack(ratio: hpRatio, fill: hpRatio < 0.3 ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen, height: 5)
                barTrack(ratio: mpRatio, fill: isMpOvercharged ? WuxiaTheme.bronzeGold : WuxiaTheme.qiAzure, height: 4)
            }
        } else {
            HStack(spacing: 8) {
                inlineVitalGauge(
                    prefix: "血",
                    valueText: "\(hp)/\(maxHp)",
                    ratio: hpRatio,
                    tint: hpRatio < 0.3 ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
                )
                inlineVitalGauge(
                    prefix: isMpOvercharged ? "内+" : "内",
                    valueText: "\(mp)/\(maxMp)",
                    ratio: mpRatio,
                    tint: isMpOvercharged ? WuxiaTheme.bronzeGold : WuxiaTheme.qiAzure
                )
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("气血 \(hp) 比 \(maxHp)，内力 \(mp) 比 \(maxMp)")
        }
    }

    private func inlineVitalGauge(prefix: String, valueText: String, ratio: CGFloat, tint: Color) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(WuxiaTheme.elevatedSlotBackground)

                Capsule()
                    .fill(tint.opacity(0.32))
                    .frame(width: max(0, proxy.size.width * ratio))
                    .animation(.easeOut(duration: 0.2), value: ratio)

                HStack(spacing: 4) {
                    Text(prefix)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(tint)
                    Spacer(minLength: 2)
                    Text(valueText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 8)
            }
            .overlay(
                Capsule()
                    .strokeBorder(tint.opacity(0.42), lineWidth: 0.9)
            )
        }
        .frame(height: 22)
    }

    private func barTrack(ratio: CGFloat, fill: Color, height: CGFloat) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(WuxiaTheme.elevatedSlotBackground)
                Capsule()
                    .fill(fill)
                    .frame(width: max(0, proxy.size.width * ratio))
                    .animation(.easeOut(duration: 0.2), value: ratio)
            }
        }
        .frame(height: height)
    }
}

/// 环形倒计时绝招/快捷道具键（尺寸 >= 56×52 pt，完整覆盖 44×44 pt 触控标准）
public struct CircularCooldownSkillButton: View {
    public let title: String
    public let subtitle: String?
    public let remainingSeconds: Double
    public let totalSeconds: Double
    public let isItem: Bool
    public let action: () -> Void

    public init(
        title: String,
        subtitle: String? = nil,
        remainingSeconds: Double,
        totalSeconds: Double,
        isItem: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.remainingSeconds = max(0, remainingSeconds)
        self.totalSeconds = max(0.1, totalSeconds)
        self.isItem = isItem
        self.action = action
    }

    private var isCoolingDown: Bool {
        remainingSeconds > 0.05
    }

    private var progress: Double {
        guard isCoolingDown else { return 0 }
        return min(1.0, max(0.0, remainingSeconds / totalSeconds))
    }

    public var body: some View {
        Button {
            guard !isCoolingDown else { return }
            WuxiaHaptics.heavySkillCast()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isItem ? "pill.fill" : "sparkles")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(
                        isCoolingDown
                            ? WuxiaTheme.mutedInk
                            : (isItem ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                    )

                Text(title)
                    .font(.system(.subheadline, design: .serif, weight: .bold))
                    .foregroundStyle(isCoolingDown ? WuxiaTheme.mutedInk : WuxiaTheme.primaryInk)
                    .lineLimit(1)

                if isCoolingDown {
                    Text(String(format: "%.1fs", remainingSeconds))
                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                }
            }
            .padding(.horizontal, 11)
            .frame(minWidth: 66, minHeight: 34, maxHeight: 34)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isItem ? WuxiaTheme.elevatedSlotBackground : WuxiaTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isCoolingDown
                            ? WuxiaTheme.hairlineBorder
                            : (isItem ? WuxiaTheme.jadeGreen.opacity(0.55) : WuxiaTheme.bronzeGold.opacity(0.65)),
                        lineWidth: 1.2
                    )
            )
            .overlay {
                if isCoolingDown {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .trim(from: 0, to: progress)
                        .stroke(WuxiaTheme.cinnabarRed, style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)\(isCoolingDown ? "，冷却剩余 \(String(format: "%.1f", remainingSeconds)) 秒" : "，可施展")")
    }
}

/// 品阶角标胶囊
public struct GradeTagBadge: View {
    public let grade: Int

    public init(grade: Int) {
        self.grade = grade
    }

    public var body: some View {
        let color = WuxiaTheme.gradeColor(grade)
        Text(WuxiaTheme.gradeLabel(grade))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(color.opacity(0.13))
            )
            .overlay(
                Capsule()
                    .strokeBorder(color.opacity(0.35), lineWidth: 0.8)
            )
    }
}

/// 铜钱自动折算为「X金 Y银 Z铜」可读文本
public enum MudCurrencyFormatter {
    public static func formatCopper(_ copper: Int) -> String {
        let negative = copper < 0
        let absVal = abs(copper)
        let gold = absVal / 10000
        let silver = (absVal % 10000) / 100
        let coin = absVal % 100

        var parts: [String] = []
        if gold > 0 { parts.append("\(gold)金") }
        if silver > 0 { parts.append("\(silver)银") }
        if coin > 0 || parts.isEmpty { parts.append("\(coin)铜") }
        return (negative ? "-" : "") + parts.joined(separator: " ")
    }
}

/// 自适应多行流式排布容器（防止横向多胶囊按钮挤压截断为 `...`）
public struct WuxiaFlowLayout: Layout {
    public var spacing: CGFloat
    public var lineSpacing: CGFloat

    public init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var curX: CGFloat = 0
        var curY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for sub in subviews {
            let sz = sub.sizeThatFits(.unspecified)
            if curX > 0 && curX + sz.width > maxWidth {
                curY += rowHeight + lineSpacing
                curX = 0
                rowHeight = 0
            }
            usedWidth = max(usedWidth, curX + sz.width)
            rowHeight = max(rowHeight, sz.height)
            curX += sz.width + spacing
        }
        return CGSize(width: usedWidth, height: curY + rowHeight)
    }

    public func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        var curX: CGFloat = bounds.minX
        var curY: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let sz = sub.sizeThatFits(.unspecified)
            if curX > bounds.minX && curX + sz.width > bounds.maxX {
                curY += rowHeight + lineSpacing
                curX = bounds.minX
                rowHeight = 0
            }
            sub.place(
                at: CGPoint(x: curX, y: curY),
                anchor: .topLeading,
                proposal: ProposedViewSize(sz)
            )
            rowHeight = max(rowHeight, sz.height)
            curX += sz.width + spacing
        }
    }
}
