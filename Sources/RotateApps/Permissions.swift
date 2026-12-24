import AppKit
import ApplicationServices
import CoreGraphics

enum Permissions {
    static func requestAccessibilityIfNeeded(prompt: Bool = false) {
        let trusted = AXIsProcessTrusted()
        guard prompt || !trusted else { return }
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static var hasScreenRecording: Bool {
        CGPreflightScreenCaptureAccess()
    }

    static func requestScreenRecordingIfNeeded(prompt: Bool = false) {
        guard prompt || !hasScreenRecording else { return }
        _ = CGRequestScreenCaptureAccess()
    }
}

/// Asks for Accessibility first and moves on to Screen Recording as soon as that is granted, so
/// both can be approved in one run. macOS sends no notification for the grant, hence the polling.
final class PermissionFlow {
    var isAccessibilityGranted: () -> Bool = { AXIsProcessTrusted() }
    var requestAccessibility: () -> Void = { Permissions.requestAccessibilityIfNeeded(prompt: true) }
    var requestScreenRecording: () -> Void = { Permissions.requestScreenRecordingIfNeeded(prompt: true) }
    var pollInterval: TimeInterval = 0.5

    private var timer: Timer?

    /// - Parameter needsScreenRecording: false skips the second request.
    func start(needsScreenRecording: Bool, onAccessibilityGranted: @escaping () -> Void = {}) {
        timer?.invalidate()
        timer = nil

        if isAccessibilityGranted() {
            if needsScreenRecording { requestScreenRecording() }
            return
        }

        requestAccessibility()
        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] timer in
            guard let self, self.isAccessibilityGranted() else { return }
            timer.invalidate()
            self.timer = nil
            onAccessibilityGranted()
            if needsScreenRecording { self.requestScreenRecording() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
