#if canImport(UIKit)
import SwiftUI
import UIKit

/// The open book: one page fills the screen, and the next is reached by
/// turning it. The spine is at the left edge, so only the right-hand page of
/// the spread is ever seen.
///
/// The page-curl gestures are moved onto two strips at the edges of the page,
/// so a drag or a tap in the middle still belongs to the page itself (wiping
/// the dust, holding the paper).
struct PageCurlBook: UIViewControllerRepresentable {
    @Binding var screen: Screen
    let page: (Screen) -> AnyView

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> BookController {
        BookController(coordinator: context.coordinator)
    }

    func updateUIViewController(_ book: BookController, context: Context) {
        context.coordinator.parent = self
        context.coordinator.sync()
    }

    /// One side of a leaf. The front carries a screen; the back is bare paper,
    /// seen only while the leaf is turning.
    final class PageHost: UIHostingController<AnyView> {
        let screen: Screen
        let isBack: Bool

        init(screen: Screen, isBack: Bool = false, content: AnyView) {
            self.screen = screen
            self.isBack = isBack
            super.init(rootView: content)
            overrideUserInterfaceStyle = .dark
            view.backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.07, alpha: 1)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }
    }

    /// Passes touches through except in a strip along each side.
    final class EdgeStrips: UIView {
        static let width: CGFloat = 24

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            point.x < Self.width || point.x > bounds.width - Self.width
        }
    }

    final class BookController: UIViewController {
        let pages: UIPageViewController
        private let edges = EdgeStrips()

        init(coordinator: Coordinator) {
            pages = UIPageViewController(transitionStyle: .pageCurl, navigationOrientation: .horizontal,
                                         options: [.spineLocation: UIPageViewController.SpineLocation.min.rawValue])
            super.init(nibName: nil, bundle: nil)
            pages.isDoubleSided = true
            pages.dataSource = coordinator
            pages.delegate = coordinator
            coordinator.pages = pages
            pages.setViewControllers(coordinator.leaf(coordinator.parent.screen), direction: .forward, animated: false)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .black
            addChild(pages)
            pages.view.frame = view.bounds
            pages.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(pages.view)
            pages.didMove(toParent: self)

            edges.frame = view.bounds
            edges.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            edges.backgroundColor = .clear
            edges.isAccessibilityElement = false
            view.addSubview(edges)
            pages.gestureRecognizers.forEach(edges.addGestureRecognizer)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageCurlBook
        weak var pages: UIPageViewController?
        private var turning = false

        init(_ parent: PageCurlBook) { self.parent = parent }

        func host(_ screen: Screen) -> PageHost { PageHost(screen: screen, content: parent.page(screen)) }

        /// The reverse of `screen`'s leaf: the same paper, seen from behind.
        func back(_ screen: Screen) -> PageHost {
            PageHost(screen: screen, isBack: true, content: AnyView(PageSurface().scaleEffect(x: -1)))
        }

        /// What the page controller is handed to show a leaf: its front. With
        /// the spine at the edge it asks the data source for the back itself.
        func leaf(_ screen: Screen) -> [UIViewController] { [host(screen)] }

        private var shown: Screen? {
            (pages?.viewControllers?.first { !(($0 as? PageHost)?.isBack ?? true) } as? PageHost)?.screen
        }

        /// Turn to the page the app asked for, if it is not the one showing.
        func sync() {
            guard let pages, !turning, let shown, shown != parent.screen else { return }
            let target = parent.screen
            turning = true
            pages.view.isUserInteractionEnabled = false
            // An animated turn of a two-sided leaf wants the back as well: it
            // is what shows while the leaf is in the air.
            let animated = !UIAccessibility.isReduceMotionEnabled
            let forward = target.rawValue > shown.rawValue
            pages.setViewControllers(animated ? [host(target), back(forward ? shown : target)] : leaf(target),
                                     direction: forward ? .forward : .reverse,
                                     animated: animated) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.turning = false
                    self.pages?.view.isUserInteractionEnabled = true
                    self.sync()
                }
            }
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerBefore viewController: UIViewController) -> UIViewController? {
            guard let page = viewController as? PageHost else { return nil }
            return page.isBack ? host(page.screen) : page.screen.previous.map(back)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerAfter viewController: UIViewController) -> UIViewController? {
            guard let page = viewController as? PageHost else { return nil }
            if page.isBack { return page.screen.next.map(host) }
            return page.screen.next == nil ? nil : back(page.screen)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                willTransitionTo pendingViewControllers: [UIViewController]) {
            turning = true
        }

        func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            turning = false
            if completed, let shown, shown != parent.screen { parent.screen = shown }
        }
    }
}
#endif
