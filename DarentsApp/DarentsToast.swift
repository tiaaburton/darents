import SwiftUI

public struct DarentsToast: Identifiable, Equatable {
    public let id: UUID
    public var title: String
    public var subtitle: String?
    public var icon: String?
    public var style: DarentsToastStyle
    public var duration: TimeInterval

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String? = nil,
        icon: String? = nil,
        style: DarentsToastStyle,
        duration: TimeInterval = 1.8
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.style = style
        self.duration = duration
    }

    public static func == (lhs: DarentsToast, rhs: DarentsToast) -> Bool {
        lhs.id == rhs.id
    }
}

public enum DarentsToastStyle: Sendable {
    case success, warning, error, info
}

private struct ToastBanner: View {
    let toast: DarentsToast

    private var backgroundColor: Color {
        switch toast.style {
        case .success: return Color.green.opacity(0.95)
        case .warning: return Color.orange.opacity(0.95)
        case .error: return Color.red.opacity(0.95)
        case .info: return Color.blue.opacity(0.95)
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let icon = toast.icon {
                Image(systemName: icon)
                    .foregroundColor(.white)
                    .font(.title3.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title)
                    .font(.qHeadline)
                    .foregroundColor(.white)
                    .lineLimit(1)
                if let subtitle = toast.subtitle {
                    Text(subtitle)
                        .font(.qSubheadline)
                        .foregroundColor(.white.opacity(0.85))
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(backgroundColor)
                .blur(radius: 4)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: backgroundColor.opacity(0.6), radius: 8, x: 0, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

public extension View {
    func darentsToast(toast: Binding<DarentsToast?>) -> some View {
        self.modifier(DarentsToastModifier(toast: toast))
    }
}

private struct DarentsToastModifier: ViewModifier {
    @Binding var toast: DarentsToast?
    @State private var isVisible: Bool = false

    func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content
            if isVisible, let toast = toast {
                ToastBanner(toast: toast)
                    .padding(.top, 8)
                    .padding(.horizontal)
                    .transition(
                        AnyTransition
                            .move(edge: .top)
                            .combined(with: .opacity)
                    )
                    .zIndex(1)
            }
        }
        .onChange(of: toast) { newValue in
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                isVisible = newValue != nil
            }
            scheduleDismissal()
        }
        .onAppear {
            isVisible = toast != nil
            scheduleDismissal()
        }
    }

    private func scheduleDismissal() {
        guard let duration = toast?.duration else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                toast = nil
                isVisible = false
            }
        }
    }
}
