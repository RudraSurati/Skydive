import SwiftUI
import AppKit

struct ContentView: View {
    private let cloudSize: CGFloat = 72
    private let coreSize: CGFloat = 36
    private let windowSize = NSSize(width: 272, height: 142)
    private let anchorWindowSize = NSSize(width: 272, height: 124)

    // [x, y] in global screen points where [0, 0] is the top-left corner (Apple logo)
    @State private var xInput = "0"
    @State private var yInput = "0"
    @State private var commandInput = ""
    @State private var isExecutingFunctioners = false
    @State private var functionerStatus: String?
    @State private var theme = CustomGradientTheme()
    @State private var inputMonitoringPermissionGranted = false
    @State private var accessibilityPermissionGranted = false
    @State private var isDetachedOutside = false
    @State private var isProgrammaticUpdate = false
    @State private var cursorIsSetup = false

    private var functionerHandlers: [String: FunctionerHandler] {
        FunctionerCatalog.makeHandlers(
            moveCursor: { x, y in
                await self.setCursorCoordinates(x: x, y: y)
            }
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            // 1. Symmetrical Cloud Enclosure (Draggable)
            CloudTrapView(
                cloudSize: cloudSize,
                theme: theme,
                onDragChanged: {
                    if let window = FloatingCursorController.shared.mainWindow,
                       let currentEvent = NSApp.currentEvent {
                        window.performDrag(with: currentEvent)
                    }
                },
                onCenterInWindowChanged: { centerInWindow in
                    let controller = FloatingCursorController.shared
                    controller.updateCloudCenterInWindow(centerInWindow)

                    guard let center = controller.currentCloudCenter else { return }

                    if !cursorIsSetup {
                        configureCursorIfNeeded(at: center)
                    } else if !isDetachedOutside {
                        syncTextFields(to: center)
                        controller.moveCursor(toTopLeftPoint: center, animated: false)
                    }
                }
            )

            // 2. Floating X / Y Controller + Action Buttons
            CoordinateControlBar(
                xInput: $xInput,
                yInput: $yInput,
                isProgrammaticUpdate: isProgrammaticUpdate,
                onCoordinateInput: handleUserCoordinateInput,
                onRecall: recallCursorToTrapBox,
                theme: $theme,
                commandInput: $commandInput,
                isExecutingFunctioners: isExecutingFunctioners,
                functionerStatus: functionerStatus,
                onSubmitFunctioners: submitCommand,
                inputMonitoringGranted: inputMonitoringPermissionGranted,
                accessibilityGranted: accessibilityPermissionGranted,
                onRefreshPermissions: refreshPermissionStatus,
                onOpenPrivacySettings: { pane in
                    Task { @MainActor in
                        AppPermissions.openPrivacySettings(pane)
                    }
                }
            )
        }
        .padding(.vertical, 6)
        .frame(width: windowSize.width, height: windowSize.height)
        .onAppear {
            InputTargetTracker.shared.start()
            refreshPermissionStatus()
        }
        .onChange(of: theme) { _, newTheme in
            FloatingCursorController.shared.updateTheme(newTheme)
        }
        .background(
            ScreenCoordinateWindowManager(
                windowSize: windowSize,
                anchorWindowSize: anchorWindowSize,
                onCloudCenterMoved: { cloudCenter in
                    if !isDetachedOutside {
                        syncTextFields(to: cloudCenter)
                        FloatingCursorController.shared.moveCursor(toTopLeftPoint: cloudCenter, animated: false)
                    }
                },
                onInitialCenterReady: { initialCloudCenter in
                    configureCursorIfNeeded(at: initialCloudCenter)
                }
            )
        )
    }

    private func recallCursorToTrapBox() {
        guard let targetCenter = FloatingCursorController.shared.currentCloudCenter else { return }
        syncTextFields(to: targetCenter)
        isDetachedOutside = false
        FloatingCursorController.shared.setAttachedToCloud(false)
        FloatingCursorController.shared.moveCursor(toTopLeftPoint: targetCenter, animated: true) {
            FloatingCursorController.shared.setAttachedToCloud(true)
        }
    }

    private func configureCursorIfNeeded(at center: CGPoint) {
        guard !cursorIsSetup else { return }
        cursorIsSetup = true
        syncTextFields(to: center)

        FloatingCursorController.shared.setup(
            coreSize: coreSize,
            initialCenter: center,
            initialTheme: theme,
            onCursorDragged: { draggedCenter in
                syncTextFields(to: draggedCenter)
                updateDetachedState(for: draggedCenter)
            }
        )
    }

    private func submitCommand() {
        let input = commandInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty, !isExecutingFunctioners else { return }

        let runner = FunctionerRunner(handlers: functionerHandlers)
        do {
            let prepared = try runner.prepare(input)
            commandInput = ""
            isExecutingFunctioners = true
            functionerStatus = nil

            Task { @MainActor in
                _ = await runner.run(prepared) { status in
                    self.functionerStatus = status
                }
                self.isExecutingFunctioners = false
            }
        } catch {
            functionerStatus = error.localizedDescription
        }
    }

    private func setCursorCoordinates(x: Double, y: Double) async -> String {
        let controller = FloatingCursorController.shared
        guard cursorIsSetup, controller.currentCursorCenter != nil || controller.currentCloudCenter != nil else {
            return "The cursor isn't ready to move yet."
        }

        let targetPoint = CGPoint(x: x, y: y)
        syncTextFields(to: targetPoint)
        controller.setAttachedToCloud(false)
        updateDetachedState(for: targetPoint)

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            controller.moveCursor(toTopLeftPoint: targetPoint, animated: true) {
                continuation.resume()
            }
        }

        return "Moved cursor to (\(Int(round(targetPoint.x))), \(Int(round(targetPoint.y))))."
    }

    private func refreshPermissionStatus() {
        inputMonitoringPermissionGranted = AppPermissions.hasInputMonitoring
        accessibilityPermissionGranted = AppPermissions.hasAccessibility
    }

    private func handleUserCoordinateInput(xText: String, yText: String) {
        let trimmedX = xText.trimmingCharacters(in: .whitespaces)
        let trimmedY = yText.trimmingCharacters(in: .whitespaces)
        guard let parsedX = Double(trimmedX), let parsedY = Double(trimmedY) else { return }

        let targetPoint = CGPoint(x: parsedX, y: parsedY)
        FloatingCursorController.shared.setAttachedToCloud(false)
        updateDetachedState(for: targetPoint)

        FloatingCursorController.shared.moveCursor(toTopLeftPoint: targetPoint, animated: true) {
            if !isDetachedOutside {
                FloatingCursorController.shared.setAttachedToCloud(true)
            }
        }
    }

    private func updateDetachedState(for point: CGPoint) {
        if let currentCloudCenter = FloatingCursorController.shared.currentCloudCenter {
            let distance = hypot(point.x - currentCloudCenter.x, point.y - currentCloudCenter.y)
            let outside = distance > (cloudSize / 2.0)
            isDetachedOutside = outside
            FloatingCursorController.shared.setAttachedToCloud(!outside)
        } else {
            isDetachedOutside = true
            FloatingCursorController.shared.setAttachedToCloud(false)
        }
    }

    private func syncTextFields(to point: CGPoint) {
        isProgrammaticUpdate = true
        xInput = String(Int(round(point.x)))
        yInput = String(Int(round(point.y)))

        Task { @MainActor in
            isProgrammaticUpdate = false
        }
    }
}

#Preview {
    ContentView()
}
