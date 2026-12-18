import SwiftUI
import KBHintCore

struct HUDView: View {
    @ObservedObject var store: HUDStore

    private let unit: CGFloat = 52
    private let gap: CGFloat = 5
    private let capHeight: CGFloat = 46

    private let modes: [VimMode] = [.off, .normal, .insert, .visual, .replace]
    private let accent = Color(red: 0.48, green: 0.67, blue: 1.0)

    var body: some View {
        VStack(spacing: 9) {
            header
            keyboard
            footer
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 880)
        .background(card)
        .preferredColorScheme(.dark)
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color(red: 0.062, green: 0.068, blue: 0.086))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.09), lineWidth: 1)
            )
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("kbhint")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
            Text("ZED")
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .foregroundStyle(.white.opacity(0.5))

            Spacer(minLength: 8)

            ForEach(modes, id: \.self) { mode in
                modePill(mode)
            }
            autoBadge
        }
        .frame(height: 24)
    }

    private func modePill(_ mode: VimMode) -> some View {
        let selected = mode == .off
            ? !store.layer.vimEnabled
            : (store.layer.vimEnabled && store.layer.mode == mode)
        return Button {
            store.setMode(mode)
        } label: {
            Text(mode.shortTitle)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(selected ? accent : Color.white.opacity(0.07)))
                .foregroundStyle(selected ? Color.black.opacity(0.85) : Color.white.opacity(0.6))
        }
        .buttonStyle(.plain)
        .help(mode.title)
    }

    private var autoBadge: some View {
        let live = store.layer.autoMode && store.layer.permissions.inputMonitoring
        return HStack(spacing: 4) {
            Circle()
                .fill(live ? Color.green.opacity(0.9) : Color.white.opacity(0.25))
                .frame(width: 5, height: 5)
            Text(live ? "AUTO" : "MANUAL")
                .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(live ? 0.7 : 0.4))
        }
        .padding(.leading, 2)
    }

    private var keyboard: some View {
        let rows = store.layout?.rows ?? []
        return VStack(spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: gap) {
                    ForEach(row, id: \.code) { key in
                        let cap = store.cap(for: key.code)
                        let modifier = HUDStore.modifier(for: key.code)
                        KeyCapView(
                            layoutKey: key,
                            cap: cap,
                            pressed: store.isPressed(key.code),
                            modifierActive: modifier.map { store.isModifierActive($0) } ?? false,
                            showOnlyMapped: store.showOnlyMapped,
                            hover: false
                        ) {
                            store.activate(cap ?? KeyCap(code: key.code))
                        }
                        .frame(width: width(for: key.width), height: capHeight)
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text(store.layer.mode.title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
            if !store.layer.modifiers.isEmpty {
                Text(store.layer.modifiers.sorted { $0.sortOrder < $1.sortOrder }.map(\.symbol).joined())
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            if !store.layer.prefix.isEmpty {
                Text(store.layer.prefix.map(\.display).joined(separator: " → "))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.orange.opacity(0.9))
            }
            if !store.layer.zedActive {
                Text("Zed 未激活")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.3))
            }

            Spacer(minLength: 10)

            if let message = store.message {
                Text(message)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            }

            if !store.layer.permissions.inputMonitoring {
                Text("输入监听未授权")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange.opacity(0.85))
                    .onTapGesture { store.openInputMonitoringSettings() }
            } else if !store.layer.permissions.accessibility {
                Text("点击执行需辅助功能权限")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange.opacity(0.7))
                    .onTapGesture { store.openAccessibilitySettings() }
            }

            Text(store.statsLine)
                .font(.system(size: 8.5))
                .foregroundStyle(.white.opacity(0.28))
                .lineLimit(1)

            Text("⌥⌘K")
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.25))
        }
        .frame(height: 16)
    }

    private func width(for units: Double) -> CGFloat {
        CGFloat(units) * unit + CGFloat(max(0, units - 1)) * gap
    }
}

private struct KeyCapView: View {
    let layoutKey: LayoutKey
    let cap: KBHintCore.KeyCap?
    let pressed: Bool
    let modifierActive: Bool
    let showOnlyMapped: Bool
    let hover: Bool
    let action: () -> Void

    @State private var isHovering = false

    private var isMapped: Bool { cap != nil }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(fill)

            Text(layoutKey.legend)
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .foregroundStyle(legendColor)
                .padding(.leading, 5)
                .padding(.top, 4)

            if let sublegend = layoutKey.sublegend, !isMapped {
                Text(sublegend)
                    .font(.system(size: 7.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.22))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 5)
                    .padding(.top, 5)
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                if let cap {
                    Text(cap.label ?? "…")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(hintColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 3)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)

            if let cap, cap.count > 1 {
                Text("\(cap.count)")
                    .font(.system(size: 7, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.8))
                    .padding(.horizontal, 3)
                    .padding(.vertical, 0.5)
                    .background(Capsule().fill(Color(red: 0.55, green: 0.75, blue: 0.95).opacity(0.9)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(3)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(
                    isHovering ? Color.white.opacity(0.38) : Color.white.opacity(0.05),
                    lineWidth: 1
                )
        )
        .opacity(!isMapped && showOnlyMapped ? 0.4 : 1)
        .onHover { hovering in isHovering = hovering }
        .onTapGesture(perform: action)
        .help(tooltip)
    }

    private var tooltip: String {
        if let cap, let tooltip = cap.tooltip { return tooltip }
        return "\(layoutKey.legend) · 当前层无映射"
    }

    private var fill: LinearGradient {
        if pressed {
            return LinearGradient(
                colors: [Color(red: 0.96, green: 0.79, blue: 0.36), Color(red: 0.91, green: 0.7, blue: 0.25)],
                startPoint: .top, endPoint: .bottom
            )
        }
        if modifierActive {
            return LinearGradient(
                colors: [Color(red: 0.4, green: 0.34, blue: 0.62), Color(red: 0.31, green: 0.26, blue: 0.5)],
                startPoint: .top, endPoint: .bottom
            )
        }
        if isMapped {
            return LinearGradient(
                colors: [Color(red: 0.17, green: 0.21, blue: 0.29), Color(red: 0.13, green: 0.16, blue: 0.22)],
                startPoint: .top, endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [Color(red: 0.12, green: 0.125, blue: 0.145), Color(red: 0.09, green: 0.095, blue: 0.115)],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var legendColor: Color {
        pressed ? .black.opacity(0.55) : .white.opacity(isMapped ? 0.5 : 0.3)
    }

    private var hintColor: Color {
        pressed ? .black.opacity(0.85) : .white.opacity(0.9)
    }
}
