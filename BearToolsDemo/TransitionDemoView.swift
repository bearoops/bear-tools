//
//  TransitionDemoView.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/28.
//

import SwiftUI

// MARK: - 自定义转场修饰器

/// 缩放 + 旋转 + 透明度
private struct ScaleRotateFadeModifier: ViewModifier {
    let scale: CGFloat
    let rotation: Double
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotation))
            .opacity(opacity)
    }
}

/// 位移 + 缩放 + 透明度，用于非对称转场
private struct SlideFadeModifier: ViewModifier {
    let offsetY: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .offset(y: offsetY)
            .scaleEffect(scale)
            .opacity(opacity)
    }
}

/// 3D 翻转 + 透明度
private struct Flip3DModifier: ViewModifier {
    let angle: Double
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.6
            )
            .opacity(opacity)
    }
}

/// 模糊 + 淡入淡出 + 缩放
private struct BlurFadeModifier: ViewModifier {
    let opacity: Double
    let blur: CGFloat
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .scaleEffect(scale)
            .opacity(opacity)
    }
}

/// 圆角遮罩缩放（类似 Iris 展开）
private struct MaskRevealModifier: ViewModifier {
    let scale: CGFloat

    func body(content: Content) -> some View {
        content.mask(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .scaleEffect(scale)
        )
    }
}

// MARK: - 选项定义

enum DemoTransition: String, CaseIterable, Identifiable {
    case scaleRotate
    case bottomSlide
    case flip3D
    case blurFade
    case maskReveal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scaleRotate: return "缩放旋转淡入"
        case .bottomSlide: return "底部弹入 / 顶部收起"
        case .flip3D: return "3D 翻转"
        case .blurFade: return "模糊淡入"
        case .maskReveal: return "圆角遮罩展开"
        }
    }

    /// 通过 AnyTransition.modifier(active:identity:) 自定义转场效果
    var transition: AnyTransition {
        switch self {
        case .scaleRotate:
            return .modifier(
                active: ScaleRotateFadeModifier(scale: 0.3, rotation: -25, opacity: 0),
                identity: ScaleRotateFadeModifier(scale: 1, rotation: 0, opacity: 1)
            )
        case .bottomSlide:
            // 插入与移除使用不同效果，体现 asymmetric 的用法
            return .asymmetric(
                insertion: .modifier(
                    active: SlideFadeModifier(offsetY: 120, scale: 0.85, opacity: 0),
                    identity: SlideFadeModifier(offsetY: 0, scale: 1, opacity: 1)
                ),
                removal: .modifier(
                    active: SlideFadeModifier(offsetY: -100, scale: 0.8, opacity: 0),
                    identity: SlideFadeModifier(offsetY: 0, scale: 1, opacity: 1)
                )
            )
        case .flip3D:
            return .modifier(
                active: Flip3DModifier(angle: 90, opacity: 0),
                identity: Flip3DModifier(angle: 0, opacity: 1)
            )
        case .blurFade:
            return .modifier(
                active: BlurFadeModifier(opacity: 0, blur: 16, scale: 0.92),
                identity: BlurFadeModifier(opacity: 1, blur: 0, scale: 1)
            )
        case .maskReveal:
            return .modifier(
                active: MaskRevealModifier(scale: 0.15),
                identity: MaskRevealModifier(scale: 1)
            )
        }
    }
}

enum DemoAnimation: String, CaseIterable, Identifiable {
    case spring
    case easeInOut
    case bouncy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spring: return "弹簧"
        case .easeInOut: return "缓动"
        case .bouncy: return "弹性"
        }
    }

    var animation: Animation {
        switch self {
        case .spring:
            return .spring(response: 0.45, dampingFraction: 0.72)
        case .easeInOut:
            return .easeInOut(duration: 0.35)
        case .bouncy:
            return .interpolatingSpring(stiffness: 260, damping: 13)
        }
    }
}

// MARK: - 转场演示页

struct TransitionDemoView: View {
    @EnvironmentObject private var fullPageModel: FullPageDemoModel
    #if os(iOS)
    @StateObject private var router = FullPageRouter()
    #endif
    @State private var showCard = true
    @State private var transitionKind: DemoTransition = .scaleRotate
    @State private var animationKind: DemoAnimation = .spring
    @State private var replayTask: Task<Void, Never>?

    var body: some View {
        #if os(iOS)
        // iOS：UINavigationController + 自定义 animator 实现二级页 push / pop 转场，
        // 二级页显示时通过 SwiftUI 的 toolbar 隐藏 Tab 栏，让页面整页覆盖屏幕
        UIKitNavigationHost(
            router: router,
            rootView: pageContent
                .environmentObject(fullPageModel)
                .environmentObject(router)
        )
        .ignoresSafeArea()
        .toolbar(router.isDetailPushed ? .hidden : .visible, for: .tabBar)
        .onAppear {
            router.transitionProvider = { fullPageModel.transition }
            router.animationProvider = { fullPageModel.animation }
        }
        #else
        NavigationStack {
            pageContent
                .navigationTitle("转场动画")
        }
        #endif
    }

    private var pageContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                transitionStageSection
                fullPageSection
                sharedElementSection
                notesSection
            }
            .padding(16)
        }
    }

    // MARK: 自定义转场舞台

    private var transitionStageSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("自定义转场（AnyTransition.modifier）")

            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.secondary.opacity(0.08))
                if showCard {
                    demoCard
                        // 切换转场类型时更换身份，确保移除动画也用新转场（否则移除会沿用插入时缓存的旧转场）
                        .id(transitionKind)
                        .transition(transitionKind.transition)
                }
            }
            .frame(height: 220)

            HStack {
                Text("转场效果")
                    .font(.subheadline)
                Spacer()
                Picker("转场效果", selection: transitionBinding) {
                    ForEach(DemoTransition.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }

            HStack {
                Text("动画曲线")
                    .font(.subheadline)
                Spacer()
                Picker("动画曲线", selection: $animationKind) {
                    ForEach(DemoAnimation.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
                .labelsHidden()
            }

            HStack(spacing: 12) {
                Button {
                    replayTask?.cancel()
                    withAnimation(animationKind.animation) {
                        showCard.toggle()
                    }
                } label: {
                    Label(showCard ? "隐藏卡片" : "显示卡片", systemImage: showCard ? "eye.slash" : "eye")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    replay()
                } label: {
                    Label("重播", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var demoCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 32, weight: .semibold))
            Text("自定义转场")
                .font(.headline)
            Text(transitionKind.title)
                .font(.caption)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .frame(width: 220, height: 140)
        .background(
            LinearGradient(
                colors: [.blue, .purple],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
    }

    /// 切换转场效果时自动重播一次
    private var transitionBinding: Binding<DemoTransition> {
        Binding(
            get: { transitionKind },
            set: { newValue in
                replayTask?.cancel()
                // 更换身份时先关掉动画，避免切换瞬间同时触发旧转场移除
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    transitionKind = newValue
                }
                // 等新转场生效后的下一次渲染再重播，避免与 Picker 更新合并在同一事务里
                DispatchQueue.main.async {
                    replay()
                }
            }
        )
    }

    /// 先移除再重新插入，完整播放一次转场；用 Task 管理并取消上一次未完成的重播
    private func replay() {
        replayTask?.cancel()
        let animation = animationKind.animation
        replayTask = Task { @MainActor in
            withAnimation(animation) {
                showCard = false
            }
            // 等待移除动画基本结束，再执行插入动画
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(animation) {
                showCard = true
            }
        }
    }

    // MARK: 整页转场

    private var fullPageSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("整页转场（覆盖整个页面）")

            HStack {
                Text("页面转场")
                    .font(.subheadline)
                Spacer()
                Picker("页面转场", selection: $fullPageModel.transition) {
                    ForEach(FullPageTransition.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }

            HStack {
                Text("动画曲线")
                    .font(.subheadline)
                Spacer()
                Picker("动画曲线", selection: $fullPageModel.animation) {
                    ForEach(DemoAnimation.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
                .labelsHidden()
            }

            Button {
                openFullPage()
            } label: {
                Label("打开全屏页面", systemImage: "arrow.up.left.and.arrow.down.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            #if os(iOS)
            Text("iOS：UINavigationController + UIViewControllerAnimatedTransitioning 自定义 push / pop 转场，二级页通过 .toolbar(.hidden, for: .tabBar) 隐藏 Tab 栏；支持左边缘右滑的交互式返回。")
                .font(.caption)
                .foregroundStyle(.secondary)
            #else
            Text("macOS：系统没有公开的自定义导航转场 API，这里用根视图 ZStack 覆盖 TabView 的方式实现整页转场。")
                .font(.caption)
                .foregroundStyle(.secondary)
            #endif
        }
    }

    private func openFullPage() {
        #if os(iOS)
        router.push(
            FullPageDetailView()
                .environmentObject(fullPageModel)
                .environmentObject(router)
        )
        #else
        withAnimation(fullPageModel.animation.animation) {
            fullPageModel.isPresented = true
        }
        #endif
    }

    // MARK: 共享元素转场

    private var sharedElementSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("共享元素转场（matchedGeometryEffect）")
            SharedElementDemo()
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.secondary.opacity(0.08))
                )
            Text("点击小卡片展开为大卡片，再次点击收起；两个视图使用同一个 id 在 ZStack 中切换，由 matchedGeometryEffect 补齐位置与尺寸动画。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: 说明

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("说明")
            Label("自定义转场：通过 ViewModifier 描述「active（起始/结束）」与「identity（正常）」两种状态，再用 AnyTransition.modifier(active:identity:) 组合。", systemImage: "square.stack.3d.up")
            Label("非对称转场：AnyTransition.asymmetric(insertion:removal:) 可以分别定义插入和移除的动画效果。", systemImage: "arrow.left.arrow.right")
            Label("转场效果必须放在 withAnimation 或 .animation 中触发，否则状态切换不会产生动画。", systemImage: "wand.and.stars")
            Label("共享元素转场：matchedGeometryEffect(id:in:) 配合 @Namespace，在 if/else 切换的两个视图之间保持几何连续性。", systemImage: "rectangle.on.rectangle")
            Label("整页转场：iOS 用 UINavigationController + UIViewControllerAnimatedTransitioning 自定义 push / pop 动画；macOS 用根视图 ZStack 覆盖实现整页转场。", systemImage: "rectangle.portrait.on.rectangle.portrait")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.headline)
    }
}

// MARK: - 共享元素演示

private struct SharedElementDemo: View {
    @Namespace private var namespace
    @State private var selectedIndex: Int?

    private let items: [(title: String, color: Color, icon: String)] = [
        ("蓝色卡片", .blue, "drop.fill"),
        ("绿色卡片", .green, "leaf.fill"),
        ("橙色卡片", .orange, "flame.fill")
    ]

    var body: some View {
        ZStack {
            if let index = selectedIndex {
                expandedCard(index)
                    .matchedGeometryEffect(id: "card-\(index)", in: namespace)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                            selectedIndex = nil
                        }
                    }
            } else {
                HStack(spacing: 10) {
                    ForEach(items.indices, id: \.self) { index in
                        smallCard(index)
                            .matchedGeometryEffect(id: "card-\(index)", in: namespace)
                            .onTapGesture {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                                    selectedIndex = index
                                }
                            }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 170, maxHeight: 170)
    }

    private func smallCard(_ index: Int) -> some View {
        let item = items[index]
        return VStack(spacing: 8) {
            Image(systemName: item.icon)
                .font(.title2)
            Text(item.title)
                .font(.caption.bold())
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 140, maxHeight: 140)
        .background(
            item.color.gradient,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func expandedCard(_ index: Int) -> some View {
        let item = items[index]
        return VStack(spacing: 12) {
            Image(systemName: item.icon)
                .font(.system(size: 44))
            Text(item.title)
                .font(.title3.bold())
            Text("点击卡片收起")
                .font(.caption)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            item.color.gradient,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
