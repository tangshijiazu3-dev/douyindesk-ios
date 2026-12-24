import SwiftUI

struct ContentView: View {
    @StateObject private var model = BrowserModel()
    @State private var chromeVisible = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // 全屏网页（电脑版抖音）
            WebViewContainer(model: model)
                .ignoresSafeArea()

            // 顶部悬浮工具条
            VStack(spacing: 0) {
                if chromeVisible {
                    toolbar
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
            }
            .animation(.easeInOut(duration: 0.2), value: chromeVisible)

            // 操作提示（如 “缩放 78%” “下一条”）
            if let hint = model.hint {
                Text(hint)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.65), in: Capsule())
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            // 工具条收起后，右侧边缘的小把手，点一下重新展开
            if !chromeVisible {
                HStack {
                    Spacer()
                    Button {
                        chromeVisible = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 58)
                            .background(.black.opacity(0.35), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 6)
                }
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 4) {
            navButtons
            divider
            feedButtons
            divider
            zoomButtons
            divider
            ToolButton(icon: "xmark") { chromeVisible = false }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.black.opacity(0.55), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1))
        .padding(.top, 6)
    }

    private var navButtons: some View {
        HStack(spacing: 4) {
            ToolButton(icon: "house.fill") { model.loadHome() }
            ToolButton(icon: "chevron.left", enabled: model.canGoBack) { model.goBack() }
            ToolButton(icon: "chevron.right", enabled: model.canGoForward) { model.goForward() }
            ToolButton(icon: "arrow.clockwise") { model.reload() }
        }
    }

    private var feedButtons: some View {
        HStack(spacing: 4) {
            ToolButton(icon: "arrow.up") { model.feed(direction: -1) }
            ToolButton(icon: "arrow.down") { model.feed(direction: 1) }
        }
    }

    private var zoomButtons: some View {
        HStack(spacing: 4) {
            ToolButton(icon: "minus.magnifyingglass") { model.zoomOut() }
            Text("\(Int((model.zoom * 100).rounded()))%")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 42)
            ToolButton(icon: "plus.magnifyingglass") { model.zoomIn() }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(.white.opacity(0.18))
            .frame(width: 1, height: 18)
            .padding(.horizontal, 3)
    }
}

struct ToolButton: View {
    let icon: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.3))
                .frame(width: 38, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}