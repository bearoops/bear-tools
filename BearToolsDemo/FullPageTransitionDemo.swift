//
//  FullPageTransitionDemo.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/28.
//

import SwiftUI
import Combine
#if os(iOS)
import UIKit
#endif

// MARK: - 整页转场修饰器（macOS 的 SwiftUI 覆盖方案使用）

/// 整页缩放 + 淡入淡出
private struct PageScaleFadeModifier: ViewModifier {
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .opacity(opacity)
    }
}

/// 整页 3D 翻页，以左侧为轴
private struct PageFlip3DModifier: ViewModifier {
    let angle: Double
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.5
            )
            .opacity(opacity)
    }
}

/// 整页模糊 + 淡入淡出 + 轻微缩放
private struct PageBlurFadeModifier: ViewModifier {
    let blur: CGFloat
    let opacity: Double
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .opacity(opacity)
            .scaleEffect(scale)
    }
}

// MARK: - 整页转场类型与状态

enum FullPageTransition: String, CaseIterable, Identifiable {
    case slideFromTrailing
    case slideFromBottom
    case scaleFade
    case flip3D
    case blurFade

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slideFromTrailing: return "右侧推入"
        case .slideFromBottom: return "底部弹入"
        case .scaleFade: return "缩放淡入"
        case .flip3D: return "3D 翻页"
        case .blurFade: return "模糊淡入"
        }
    }

    /// macOS 上 SwiftUI 覆盖方案使用的转场（iOS 上由 UIKit animator 实现同名效果）
    var transition: AnyTransition {
        switch self {
        case .slideFromTrailing:
            return .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .trailing).combined(with: .opacity)
            )
        case .slideFromBottom:
            return .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            )
        case .scaleFade:
            return .modifier(
                active: PageScaleFadeModifier(scale: 0.85, opacity: 0),
                identity: PageScaleFadeModifier(scale: 1, opacity: 1)
            )
        case .flip3D:
            return .modifier(
                active: PageFlip3DModifier(angle: -90, opacity: 0),
                identity: PageFlip3DModifier(angle: 0, opacity: 1)
            )
        case .blurFade:
            return .modifier(
                active: PageBlurFadeModifier(blur: 20, opacity: 0, scale: 1.04),
                identity: PageBlurFadeModifier(blur: 0, opacity: 1, scale: 1)
            )
        }
    }
}

/// 整页转场的共享状态：iOS 由 UIKit 导航容器使用，macOS 由根视图覆盖层使用
final class FullPageDemoModel: ObservableObject {
    @Published var isPresented = false
    @Published var transition: FullPageTransition = .slideFromTrailing
    @Published var animation: DemoAnimation = .spring
}

// MARK: - 全屏页面内容

struct FullPageDetailView: View {
    @EnvironmentObject private var model: FullPageDemoModel
    #if os(iOS)
    @EnvironmentObject private var router: FullPageRouter
    #endif

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.indigo, .purple, .pink],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 56, weight: .semibold))
                Text("全屏页面")
                    .font(.largeTitle.bold())
                Text(model.transition.title)
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.2), in: Capsule())
                Text("该页面是导航栈的二级页面，进入与退出均使用所选的自定义整页转场。")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                #if os(iOS)
                Text("从屏幕左边缘向右滑动可交互式返回")
                    .font(.caption)
                    .opacity(0.85)
                #endif
                Spacer()
                Button {
                    closePage()
                } label: {
                    Label("关闭页面", systemImage: "xmark.circle.fill")
                        .frame(maxWidth: 220)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.indigo)
                .padding(.bottom, 24)
            }
            .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func closePage() {
        #if os(iOS)
        // iOS：pop 回上一页，由 UINavigationControllerDelegate 返回的自定义 animator 播放退出转场
        router.pop()
        #else
        withAnimation(model.animation.animation) {
            model.isPresented = false
        }
        #endif
    }
}

// MARK: - iOS：UIKit 自定义导航转场（方案二）

#if os(iOS)

/// 负责把 SwiftUI 页面推入 / 弹出 UINavigationController，并向导航代理提供自定义 animator
final class FullPageRouter: ObservableObject {
    weak var navigationController: UINavigationController?
    var transitionProvider: () -> FullPageTransition = { .slideFromTrailing }
    var animationProvider: () -> DemoAnimation = { .spring }
    /// 是否处于二级页面：由外层 SwiftUI 页面监听，用 .toolbar(.hidden, for: .tabBar) 隐藏 Tab 栏
    @Published var isDetailPushed = false
    /// 交互式返回（左边缘右滑）使用的进度驱动转场
    private var interactivePop: UIPercentDrivenInteractiveTransition?

    func animator(for operation: UINavigationController.Operation) -> UIViewControllerAnimatedTransitioning? {
        guard operation == .push || operation == .pop else { return nil }
        return FullPageTransitionAnimator(
            isPush: operation == .push,
            transition: transitionProvider(),
            animation: animationProvider()
        )
    }

    /// 返回给导航代理的交互控制器：仅交互式 pop 时非空
    var interactionController: UIViewControllerInteractiveTransitioning? {
        interactivePop
    }

    func push<V: View>(_ view: V) {
        guard let navigationController else { return }
        isDetailPushed = true
        let host = UIHostingController(rootView: view)
        navigationController.pushViewController(host, animated: true)
    }

    func pop() {
        navigationController?.popViewController(animated: true)
    }

    // MARK: 交互式 pop

    func beginInteractivePop() {
        guard let navigationController,
              navigationController.viewControllers.count > 1,
              interactivePop == nil else { return }
        let interaction = UIPercentDrivenInteractiveTransition()
        interaction.completionCurve = .easeOut
        interactivePop = interaction
        // 触发 pop，导航代理会同时拿到 animator 和 interactivePop
        navigationController.popViewController(animated: true)
    }

    func updateInteractivePop(percent: CGFloat) {
        interactivePop?.update(percent)
    }

    func finishInteractivePop() {
        interactivePop?.finish()
    }

    func cancelInteractivePop() {
        interactivePop?.cancel()
    }

    func interactivePopDidFinish() {
        interactivePop = nil
    }
}

/// 用 UIKit 自定义 animator 实现的整页 push / pop 转场
final class FullPageTransitionAnimator: NSObject, UIViewControllerAnimatedTransitioning {
    private let isPush: Bool
    private let transition: FullPageTransition
    private let animation: DemoAnimation

    init(isPush: Bool, transition: FullPageTransition, animation: DemoAnimation) {
        self.isPush = isPush
        self.transition = transition
        self.animation = animation
    }

    func transitionDuration(using ctx: UIViewControllerContextTransitioning?) -> TimeInterval {
        switch animation {
        case .spring: return 0.45
        case .easeInOut: return 0.35
        case .bouncy: return 0.55
        }
    }

    func animateTransition(using ctx: UIViewControllerContextTransitioning) {
        guard let fromVC = ctx.viewController(forKey: .from),
              let toVC = ctx.viewController(forKey: .to) else {
            ctx.completeTransition(false)
            return
        }

        let container = ctx.containerView
        let fromView = fromVC.view!
        let toView = toVC.view!
        let width = container.bounds.width
        let height = container.bounds.height
        let duration = transitionDuration(using: ctx)
        var blurView: UIVisualEffectView?

        toView.frame = container.bounds

        if isPush {
            container.addSubview(toView)
            switch transition {
            case .slideFromTrailing:
                toView.transform = CGAffineTransform(translationX: width, y: 0)
            case .slideFromBottom:
                toView.transform = CGAffineTransform(translationX: 0, y: height)
            case .scaleFade:
                toView.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
                toView.alpha = 0
            case .flip3D:
                toView.layer.transform = Self.rotation3D(angle: -90)
                toView.alpha = 0
            case .blurFade:
                toView.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
                toView.alpha = 0
                let blur = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
                blur.frame = container.bounds
                blur.alpha = 0
                container.insertSubview(blur, belowSubview: toView)
                blurView = blur
            }
        } else {
            // pop 时上一页在下面，先把 toView 放到 fromView 下方
            container.insertSubview(toView, belowSubview: fromView)
            switch transition {
            case .slideFromTrailing:
                toView.transform = CGAffineTransform(translationX: -width * 0.3, y: 0)
            case .slideFromBottom:
                toView.transform = .identity
            case .scaleFade:
                toView.transform = .identity
            case .flip3D:
                toView.layer.transform = CATransform3DIdentity
            case .blurFade:
                let blur = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
                blur.frame = container.bounds
                blur.alpha = 0
                container.insertSubview(blur, belowSubview: fromView)
                blurView = blur
            }
        }

        let animations = {
            switch self.transition {
            case .slideFromTrailing:
                if self.isPush {
                    toView.transform = .identity
                    fromView.transform = CGAffineTransform(translationX: -width * 0.3, y: 0)
                } else {
                    fromView.transform = CGAffineTransform(translationX: width, y: 0)
                    toView.transform = .identity
                }
            case .slideFromBottom:
                if self.isPush {
                    toView.transform = .identity
                } else {
                    fromView.transform = CGAffineTransform(translationX: 0, y: height)
                }
            case .scaleFade:
                if self.isPush {
                    toView.transform = .identity
                    toView.alpha = 1
                } else {
                    fromView.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
                    fromView.alpha = 0
                }
            case .flip3D:
                if self.isPush {
                    toView.layer.transform = CATransform3DIdentity
                    toView.alpha = 1
                } else {
                    fromView.layer.transform = Self.rotation3D(angle: -90)
                    fromView.alpha = 0
                }
            case .blurFade:
                blurView?.alpha = 1
                if self.isPush {
                    toView.transform = .identity
                    toView.alpha = 1
                } else {
                    fromView.alpha = 0
                    fromView.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
                }
            }
        }

        let completion: (Bool) -> Void = { _ in
            blurView?.removeFromSuperview()
            fromView.transform = .identity
            fromView.alpha = 1
            fromView.layer.transform = CATransform3DIdentity
            toView.transform = .identity
            toView.alpha = 1
            toView.layer.transform = CATransform3DIdentity
            ctx.completeTransition(!ctx.transitionWasCancelled)
        }

        if ctx.isInteractive {
            // UIPercentDrivenInteractiveTransition 无法正确接管弹簧动画（取消后不回调 completion），
            // 交互式转场统一改用可被进度驱动的缓动曲线，由手指进度控制
            UIView.animate(
                withDuration: duration,
                delay: 0,
                options: [.curveEaseOut, .allowUserInteraction],
                animations: animations,
                completion: completion
            )
            return
        }

        switch animation {
        case .spring:
            UIView.animate(
                withDuration: duration,
                delay: 0,
                usingSpringWithDamping: 0.82,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction],
                animations: animations,
                completion: completion
            )
        case .bouncy:
            UIView.animate(
                withDuration: duration,
                delay: 0,
                usingSpringWithDamping: 0.62,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction],
                animations: animations,
                completion: completion
            )
        case .easeInOut:
            UIView.animate(
                withDuration: duration,
                delay: 0,
                options: [.curveEaseInOut, .allowUserInteraction],
                animations: animations,
                completion: completion
            )
        }
    }

    private static func rotation3D(angle: CGFloat) -> CATransform3D {
        var t = CATransform3DIdentity
        t.m34 = -1.0 / 800
        t = CATransform3DRotate(t, angle * .pi / 180, 0, 1, 0)
        return t
    }
}

/// 承载 SwiftUI 页面的 UIKit 导航容器：UINavigationController + 自定义 animator
struct UIKitNavigationHost<Root: View>: UIViewControllerRepresentable {
    let router: FullPageRouter
    let rootView: Root

    func makeCoordinator() -> Coordinator {
        Coordinator(router: router)
    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let host = UIHostingController(rootView: rootView)
        host.navigationItem.title = "转场动画"
        host.navigationItem.largeTitleDisplayMode = .always

        let nav = UINavigationController(rootViewController: host)
        nav.navigationBar.prefersLargeTitles = true
        nav.delegate = context.coordinator
        router.navigationController = nav

        // 左边缘右滑手势：驱动交互式 pop 转场
        let edgePan = UIScreenEdgePanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleEdgePan(_:))
        )
        edgePan.edges = .left
        edgePan.delegate = context.coordinator
        nav.view.addGestureRecognizer(edgePan)
        // 系统自带的边缘返回手势与自定义转场冲突，关闭它，改用上面的自定义手势
        nav.interactivePopGestureRecognizer?.isEnabled = false

        return nav
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {
        // 把 SwiftUI 的最新内容同步给根页面
        if let host = uiViewController.viewControllers.first as? UIHostingController<Root> {
            host.rootView = rootView
        }
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIGestureRecognizerDelegate {
        let router: FullPageRouter

        init(router: FullPageRouter) {
            self.router = router
        }

        func navigationController(
            _ navigationController: UINavigationController,
            animationControllerFor operation: UINavigationController.Operation,
            from fromVC: UIViewController,
            to toVC: UIViewController
        ) -> UIViewControllerAnimatedTransitioning? {
            router.animator(for: operation)
        }

        func navigationController(
            _ navigationController: UINavigationController,
            interactionControllerFor animationController: UIViewControllerAnimatedTransitioning
        ) -> UIViewControllerInteractiveTransitioning? {
            router.interactionController
        }

        func navigationController(
            _ navigationController: UINavigationController,
            willShow viewController: UIViewController,
            animated: Bool
        ) {
            // 根页面显示导航栏与大标题，二级页隐藏导航栏
            let isRoot = viewController === navigationController.viewControllers.first
            navigationController.setNavigationBarHidden(!isRoot, animated: animated)
        }

        func navigationController(
            _ navigationController: UINavigationController,
            didShow viewController: UIViewController,
            animated: Bool
        ) {
            router.interactivePopDidFinish()
            router.isDetailPushed = navigationController.viewControllers.count > 1
        }

        // MARK: 交互式返回手势

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let nav = router.navigationController else { return false }
            // 只有二级页存在且没有其他转场在进行时才响应边缘返回
            return nav.viewControllers.count > 1 && nav.transitionCoordinator == nil
        }

        @objc func handleEdgePan(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard let nav = router.navigationController else { return }
            let translation = gesture.translation(in: nav.view)
            let width = max(nav.view.bounds.width, 1)
            let progress = min(max(translation.x / width, 0), 1)

            switch gesture.state {
            case .began:
                router.beginInteractivePop()
            case .changed:
                router.updateInteractivePop(percent: progress)
            case .ended, .cancelled:
                let velocity = gesture.velocity(in: nav.view)
                let shouldFinish = gesture.state == .ended && (progress > 0.35 || velocity.x > 500)
                if shouldFinish {
                    router.finishInteractivePop()
                } else {
                    router.cancelInteractivePop()
                }
            default:
                break
            }
        }
    }
}

#endif
