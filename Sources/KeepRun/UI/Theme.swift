import SwiftUI

public enum Theme {
    public static let cardBackground = Color(nsColor: .controlBackgroundColor).opacity(0.65)
    public static let subtleBorder = Color.primary.opacity(0.08)
    public static let accentGreen = Color(red: 0.16, green: 0.75, blue: 0.45)
    public static let accentAmber = Color(red: 0.95, green: 0.62, blue: 0.12)
    public static let accentRed = Color(red: 0.92, green: 0.28, blue: 0.28)
    public static let accentBlue = Color.accentColor

    public static func color(for level: ModuleStatusLevel) -> Color {
        switch level {
        case .idle: return .secondary
        case .active: return accentGreen
        case .warning: return accentAmber
        case .error: return accentRed
        }
    }
}

public struct SectionCard<Content: View>: View {
    private let title: String?
    private let symbol: String?
    private let trailing: AnyView?
    private let content: Content

    public init(
        title: String? = nil,
        symbol: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbol = symbol
        self.trailing = nil
        self.content = content()
    }

    public init<Trailing: View>(
        title: String,
        symbol: String? = nil,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbol = symbol
        self.trailing = AnyView(trailing())
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                HStack(spacing: 6) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let trailing {
                        trailing
                    }
                }
            }
            content
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.subtleBorder, lineWidth: 1)
        )
    }
}

public struct SettingToggleRow: View {
    public let title: String
    public let subtitle: String?
    public let symbol: String
    @Binding public var isOn: Bool
    public var onChange: ((Bool) -> Void)?

    public init(
        title: String,
        subtitle: String? = nil,
        symbol: String,
        isOn: Binding<Bool>,
        onChange: ((Bool) -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self._isOn = isOn
        self.onChange = onChange
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isOn ? Theme.accentBlue : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            Toggle("", isOn: Binding(
                get: { isOn },
                set: { newValue in
                    isOn = newValue
                    onChange?(newValue)
                }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }
}

public struct PressableButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.97) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.72 : 1.0)
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

public struct StatusPill: View {
    public let text: String
    public let color: Color
    public let isPulsing: Bool

    public init(text: String, color: Color, isPulsing: Bool = false) {
        self.text = text
        self.color = color
        self.isPulsing = isPulsing
    }

    public var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6.5, height: 6.5)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(0.14))
        )
    }
}
