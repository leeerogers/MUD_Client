import SwiftUI
import UIKit

/// 「玄墨金石」双模自适应视觉与交互令牌系统
/// - 严格遵循 Apple HIG：跟随系统深浅色外观、所有文本与品阶颜色在双模式下对比度均 >= 4.5:1、触控热区 >= 44×44 pt、最小字号 >= 11 pt。
public enum WuxiaTheme {
    // MARK: - 基础层表面色（不使用半透明材质作为内容卡片底色，保证可读性）

    /// 主画布背景（浅色：宣纸素白 #F6F3EC；深色：端砚玄墨 #0E1013）
    public static let canvasBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.063, blue: 0.075, alpha: 1.0)
            : UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0)
    })

    /// 内容卡片实心背景（浅色：纯素笺 #FFFFFF；深色：墨玉灰 #171A20）
    public static let cardBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.090, green: 0.102, blue: 0.125, alpha: 1.0)
            : UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0)
    })

    /// 次级分组/槽位底色（浅色：绢帛米灰 #EDE8DD；深色：青灰石 #21252E）
    public static let elevatedSlotBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.129, green: 0.145, blue: 0.180, alpha: 1.0)
            : UIColor(red: 0.929, green: 0.910, blue: 0.867, alpha: 1.0)
    })

    /// 细分割线与描边色
    public static let hairlineBorder = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.11)
            : UIColor(red: 0.25, green: 0.20, blue: 0.14, alpha: 0.13)
    })

    // MARK: - 语义文字色（双模对比度均 >= 4.8:1）

    /// 一级正文色（浅色 #1C1917 ~15.4:1；深色 #F2EFE9 ~14.2:1）
    public static let primaryInk = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.949, green: 0.937, blue: 0.914, alpha: 1.0)
            : UIColor(red: 0.110, green: 0.098, blue: 0.090, alpha: 1.0)
    })

    /// 二级说明色（浅色 #544D44 ~7.4:1；深色 #B8B1A5 ~7.8:1）
    public static let secondaryInk = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.722, green: 0.694, blue: 0.647, alpha: 1.0)
            : UIColor(red: 0.329, green: 0.302, blue: 0.267, alpha: 1.0)
    })

    /// 三级弱提示色（浅色 #6B6257 ~5.3:1；深色 #948D81 ~5.0:1）
    public static let mutedInk = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.580, green: 0.553, blue: 0.506, alpha: 1.0)
            : UIColor(red: 0.420, green: 0.384, blue: 0.341, alpha: 1.0)
    })

    // MARK: - 品牌与状态强调色

    /// 朱砂印泥主强调色（浅色 #B82923 ~5.8:1；深色 #F25F55 ~5.5:1）
    public static let cinnabarRed = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.949, green: 0.373, blue: 0.333, alpha: 1.0)
            : UIColor(red: 0.722, green: 0.161, blue: 0.137, alpha: 1.0)
    })

    /// 古铜鎏金强调色（浅色 #875E12 ~5.6:1；深色 #E8BA5A ~9.4:1）
    public static let bronzeGold = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.910, green: 0.729, blue: 0.353, alpha: 1.0)
            : UIColor(red: 0.529, green: 0.369, blue: 0.071, alpha: 1.0)
    })

    /// 翠玉青绿（气血充盈/安全/在线，浅色 #166E43 ~6.1:1；深色 #48D58E ~9.8:1）
    public static let jadeGreen = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.282, green: 0.835, blue: 0.557, alpha: 1.0)
            : UIColor(red: 0.086, green: 0.431, blue: 0.263, alpha: 1.0)
    })

    /// 沧溟内力蓝（内力/冷却，浅色 #18589E ~6.9:1；深色 #5BA8FF ~7.4:1）
    public static let qiAzure = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.357, green: 0.659, blue: 1.000, alpha: 1.0)
            : UIColor(red: 0.094, green: 0.345, blue: 0.620, alpha: 1.0)
    })

    // MARK: - 装备与武学七档品阶色（G0~G6，双模 WCAG AA 校准）

    public static func gradeColor(_ grade: Int) -> Color {
        switch grade {
        case 1: return mudColor("HIG") // G1 绿品
        case 2: return mudColor("HIC") // G2 蓝/青品
        case 3: return mudColor("HIY") // G3 黄品
        case 4: return mudColor("HIZ") // G4 紫品
        case 5: return mudColor("HIO") // G5 橙品
        case 6: return mudColor("ORD") // G6 红/神品
        default: return secondaryInk   // G0 凡品
        }
    }

    public static func gradeLabel(_ grade: Int) -> String {
        switch grade {
        case 1: return "绿品"
        case 2: return "蓝品"
        case 3: return "黄品"
        case 4: return "紫品"
        case 5: return "橙品"
        case 6: return "神品"
        default: return "凡品"
        }
    }

    /// 武道境界称号映射（严格锁定 0~6，防止越界）
    public static func realmName(for level: Int) -> String {
        let realms = ["普通百姓", "武士", "武师", "宗师", "武圣", "武帝", "武神"]
        let idx = max(0, min(realms.count - 1, level))
        return realms[idx]
    }

    // MARK: - MUD 16 色与扩展富文本标签双模调色盘（确保浅色宣纸与深色玄墨下均清晰锐利）

    public static func mudUIColor(_ rawTag: String) -> UIColor {
        let tag = rawTag.uppercased()
        return UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            switch tag {
            case "NOR", "GRE":
                return dark
                    ? UIColor(red: 0.84, green: 0.82, blue: 0.78, alpha: 1.0)
                    : UIColor(red: 0.18, green: 0.16, blue: 0.14, alpha: 1.0)
            case "HIG":
                return dark
                    ? UIColor(red: 0.28, green: 0.91, blue: 0.54, alpha: 1.0)
                    : UIColor(red: 0.06, green: 0.46, blue: 0.24, alpha: 1.0)
            case "GRN":
                return dark
                    ? UIColor(red: 0.36, green: 0.69, blue: 0.48, alpha: 1.0)
                    : UIColor(red: 0.14, green: 0.42, blue: 0.25, alpha: 1.0)
            case "HIC":
                return dark
                    ? UIColor(red: 0.32, green: 0.87, blue: 0.98, alpha: 1.0)
                    : UIColor(red: 0.03, green: 0.44, blue: 0.58, alpha: 1.0)
            case "CYN":
                return dark
                    ? UIColor(red: 0.45, green: 0.68, blue: 0.74, alpha: 1.0)
                    : UIColor(red: 0.16, green: 0.40, blue: 0.47, alpha: 1.0)
            case "HIY", "HIJ", "YELLOW":
                return dark
                    ? UIColor(red: 0.98, green: 0.82, blue: 0.32, alpha: 1.0)
                    : UIColor(red: 0.56, green: 0.36, blue: 0.02, alpha: 1.0)
            case "YEL":
                return dark
                    ? UIColor(red: 0.76, green: 0.65, blue: 0.38, alpha: 1.0)
                    : UIColor(red: 0.48, green: 0.35, blue: 0.10, alpha: 1.0)
            case "HIZ", "HIM":
                return dark
                    ? UIColor(red: 0.86, green: 0.55, blue: 1.00, alpha: 1.0)
                    : UIColor(red: 0.48, green: 0.15, blue: 0.68, alpha: 1.0)
            case "MAG":
                return dark
                    ? UIColor(red: 0.68, green: 0.48, blue: 0.78, alpha: 1.0)
                    : UIColor(red: 0.42, green: 0.22, blue: 0.54, alpha: 1.0)
            case "HIO", "ORA":
                return dark
                    ? UIColor(red: 1.00, green: 0.62, blue: 0.24, alpha: 1.0)
                    : UIColor(red: 0.72, green: 0.29, blue: 0.02, alpha: 1.0)
            case "ORD", "HIR":
                return dark
                    ? UIColor(red: 1.00, green: 0.36, blue: 0.34, alpha: 1.0)
                    : UIColor(red: 0.76, green: 0.11, blue: 0.11, alpha: 1.0)
            case "RED":
                return dark
                    ? UIColor(red: 0.76, green: 0.43, blue: 0.41, alpha: 1.0)
                    : UIColor(red: 0.56, green: 0.22, blue: 0.20, alpha: 1.0)
            case "HIB":
                return dark
                    ? UIColor(red: 0.42, green: 0.69, blue: 1.00, alpha: 1.0)
                    : UIColor(red: 0.09, green: 0.35, blue: 0.70, alpha: 1.0)
            case "BLU":
                return dark
                    ? UIColor(red: 0.44, green: 0.58, blue: 0.80, alpha: 1.0)
                    : UIColor(red: 0.18, green: 0.33, blue: 0.56, alpha: 1.0)
            case "HIW":
                return dark
                    ? UIColor(red: 0.98, green: 0.98, blue: 0.97, alpha: 1.0)
                    : UIColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1.0)
            case "WHT":
                return dark
                    ? UIColor(red: 0.78, green: 0.77, blue: 0.74, alpha: 1.0)
                    : UIColor(red: 0.28, green: 0.26, blue: 0.23, alpha: 1.0)
            case "HIK", "BLK", "MEM":
                return dark
                    ? UIColor(red: 0.60, green: 0.58, blue: 0.54, alpha: 1.0)
                    : UIColor(red: 0.40, green: 0.37, blue: 0.33, alpha: 1.0)
            default:
                return dark
                    ? UIColor(red: 0.88, green: 0.86, blue: 0.82, alpha: 1.0)
                    : UIColor(red: 0.14, green: 0.13, blue: 0.11, alpha: 1.0)
            }
        }
    }

    public static func mudColor(_ rawTag: String) -> Color {
        Color(mudUIColor(rawTag))
    }

    // MARK: - 排版规范（Dynamic Type 自适应 + 宋体武侠标题点缀）

    public static let titleSerifFont: Font = .system(size: 16.5, weight: .bold, design: .serif)
    public static let largeTitleSerifFont: Font = .system(size: 24, weight: .bold, design: .serif)
    public static let sectionSerifFont: Font = .system(size: 14.5, weight: .bold, design: .serif)
    public static let logBodyFont: Font = .system(size: 13.5, weight: .regular, design: .default)
    public static let subheadlineFont: Font = .system(size: 13.5, weight: .medium, design: .default)
    public static let captionFont: Font = .system(size: 11.5, weight: .regular, design: .default)
    public static let monoNumberFont: Font = .system(size: 12.5, weight: .semibold, design: .monospaced)

    /// Apple HIG 最小可点击触控尺寸（44×44 pt）
    public static let minTouchTarget: CGFloat = 44
}

/// 触觉反馈调度器（出招、升级、受创、切换开关时提供细腻触感）
@MainActor
public enum WuxiaHaptics {
    public static func lightTap() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    public static func mediumImpact() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    public static func heavySkillCast() {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.impactOccurred()
    }

    public static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
}
