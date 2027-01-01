import SwiftUI
import UIKit

/// 行のない所を左右に払う操作。行の上では、行のスワイプを優先して何もしない
struct BlankSwipe: UIGestureRecognizerRepresentable {
    /// 左へ払うと -1、右へ払うと 1
    let action: (Int) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = false
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        guard pan.state == .ended else { return }
        let move = pan.translation(in: pan.view)
        guard abs(move.x) > 50, abs(move.x) > abs(move.y) * 1.5 else { return }
        action(move.x < 0 ? -1 : 1)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UICollectionViewCell || current is UITableViewCell { return false }
                view = current.superview
            }
            return true
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// タブバーの左のタブ(やりたい)の長押しを受け取る。SwiftUI には用意がないので、タブバーに直接付ける
struct FirstTabLongPress: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) { view.action = action }

    final class Probe: UIView, UIGestureRecognizerDelegate {
        var action: () -> Void = {}
        private weak var bar: UITabBar?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attach(retries: 20)
        }

        private func attach(retries: Int) {
            guard bar == nil, let window else { return }
            guard let found = Self.tabBar(in: window.rootViewController) else {
                if retries > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.attach(retries: retries - 1) }
                }
                return
            }
            let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed))
            press.minimumPressDuration = 0.5
            press.delegate = self
            found.addGestureRecognizer(press)
            bar = found
        }

        private static func tabBar(in controller: UIViewController?) -> UITabBar? {
            guard let controller else { return nil }
            if let tabs = controller as? UITabBarController { return tabs.tabBar }
            return controller.children.lazy.compactMap { tabBar(in: $0) }.first
        }

        @objc private func pressed(_ press: UILongPressGestureRecognizer) {
            guard press.state == .began, let bar, press.location(in: bar).x < bar.bounds.midX else { return }
            action()
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
