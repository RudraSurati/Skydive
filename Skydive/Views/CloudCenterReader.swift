import AppKit
import SwiftUI

struct CloudCenterReader: NSViewRepresentable {
    let onCenterInWindowChanged: (NSPoint) -> Void

    func makeNSView(context: Context) -> CloudCenterReportingView {
        let view = CloudCenterReportingView()
        view.onCenterInWindowChanged = onCenterInWindowChanged
        return view
    }

    func updateNSView(_ nsView: CloudCenterReportingView, context: Context) {
        nsView.onCenterInWindowChanged = onCenterInWindowChanged
        nsView.reportCenterIfNeeded()
    }
}

final class CloudCenterReportingView: NSView {
    var onCenterInWindowChanged: ((NSPoint) -> Void)?
    private var lastReportedCenter: NSPoint?

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        reportCenterIfNeeded()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        reportCenterIfNeeded()
    }

    func reportCenterIfNeeded() {
        guard window != nil else { return }
        let center = convert(NSPoint(x: bounds.midX, y: bounds.midY), to: nil)
        guard center != lastReportedCenter else { return }
        lastReportedCenter = center

        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil else { return }
            self.onCenterInWindowChanged?(center)
        }
    }
}
