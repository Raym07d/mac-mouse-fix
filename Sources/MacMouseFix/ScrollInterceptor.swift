import AppKit
import ApplicationServices
import CoreFoundation

final class ScrollInterceptor {
    private let gestureEventType = UInt32(NSEvent.EventType.gesture.rawValue)
    private let trackpadWindow: UInt64 = 222_000_000
    private let mouseWindow: UInt64 = 333_000_000

    private var activeTap: CFMachPort?
    private var activeSource: CFRunLoopSource?
    private var passiveTap: CFMachPort?
    private var passiveSource: CFRunLoopSource?

    private var lastTouchTime: UInt64 = 0
    private var touchingCount = 0
    private var lastSource: ScrollSource = .mouse

    var isRunning: Bool {
        activeTap != nil && activeSource != nil && passiveTap != nil && passiveSource != nil
    }

    func start() -> Bool {
        guard !isRunning else { return true }

        stop()
        lastTouchTime = 0
        touchingCount = 0
        lastSource = .mouse

        let gestureMask = CGEventMask(1 << gestureEventType)
        let scrollMask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)

        passiveTap = makeTap(
            tap: .cgSessionEventTap,
            options: .listenOnly,
            mask: gestureMask,
            handler: { _, type, event, userInfo in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }

                let interceptor = Unmanaged<ScrollInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
                return interceptor.handlePassiveEvent(type: type, event: event)
            }
        )

        activeTap = makeTap(
            tap: .cgSessionEventTap,
            options: .defaultTap,
            mask: scrollMask,
            handler: { _, type, event, userInfo in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }

                let interceptor = Unmanaged<ScrollInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
                return interceptor.handleActiveEvent(type: type, event: event)
            }
        )

        guard let passiveTap, let activeTap else {
            NSLog("Failed to create scroll event taps. Check Accessibility and Input Monitoring permissions.")
            stop()
            return false
        }

        let passiveSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, passiveTap, 0)
        let activeSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, activeTap, 0)

        self.passiveSource = passiveSource
        self.activeSource = activeSource

        CFRunLoopAddSource(CFRunLoopGetMain(), passiveSource, .commonModes)
        CFRunLoopAddSource(CFRunLoopGetMain(), activeSource, .commonModes)

        CGEvent.tapEnable(tap: passiveTap, enable: true)
        CGEvent.tapEnable(tap: activeTap, enable: true)
        return true
    }

    func stop() {
        if let source = activeSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let source = passiveSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap = activeTap {
            CFMachPortInvalidate(tap)
        }
        if let tap = passiveTap {
            CFMachPortInvalidate(tap)
        }

        activeSource = nil
        passiveSource = nil
        activeTap = nil
        passiveTap = nil
    }

    deinit {
        stop()
    }

    private func handlePassiveEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if isTapDisabled(type) {
            enableTaps()
            return Unmanaged.passUnretained(event)
        }

        guard type.rawValue == gestureEventType,
              let nsEvent = NSEvent(cgEvent: event) else {
            return Unmanaged.passUnretained(event)
        }

        let touching = nsEvent.touches(matching: .touching, in: nil).count
        if touching >= 2 {
            lastTouchTime = DispatchTime.now().uptimeNanoseconds
            touchingCount = max(touchingCount, touching)
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleActiveEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if isTapDisabled(type) {
            enableTaps()
            return Unmanaged.passUnretained(event)
        }

        guard type == .scrollWheel else {
            return Unmanaged.passUnretained(event)
        }

        let continuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
        let axis1 = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let axis2 = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        let pointAxis1 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let pointAxis2 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
        let fixedAxis1 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let fixedAxis2 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)

        let source = classifySource(for: event, continuous: continuous)
        if source != .mouse {
            return Unmanaged.passUnretained(event)
        }

        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: -axis1)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: -axis2)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: -fixedAxis1)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: -fixedAxis2)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: -pointAxis1)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: -pointAxis2)

        return Unmanaged.passUnretained(event)
    }

    private func classifySource(for event: CGEvent, continuous: Bool) -> ScrollSource {
        if !continuous {
            lastSource = .mouse
            touchingCount = 0
            return .mouse
        }

        let now = DispatchTime.now().uptimeNanoseconds
        let touchElapsed = lastTouchTime == 0 ? UInt64.max : now - lastTouchTime
        let touches = touchingCount
        touchingCount = 0

        let source: ScrollSource
        if touches >= 2 && touchElapsed < trackpadWindow {
            source = .trackpad
        } else if let nsEvent = NSEvent(cgEvent: event),
                  nsEvent.phase == [] &&
                  nsEvent.momentumPhase == [] &&
                  touchElapsed > mouseWindow {
            source = .mouse
        } else {
            source = lastSource
        }

        lastSource = source
        return source
    }

    private func isTapDisabled(_ type: CGEventType) -> Bool {
        type == .tapDisabledByTimeout || type == .tapDisabledByUserInput
    }

    private func enableTaps() {
        if let passiveTap {
            CGEvent.tapEnable(tap: passiveTap, enable: true)
        }
        if let activeTap {
            CGEvent.tapEnable(tap: activeTap, enable: true)
        }
    }

    private func makeTap(
        tap: CGEventTapLocation,
        options: CGEventTapOptions,
        mask: CGEventMask,
        handler: @escaping CGEventTapCallBack
    ) -> CFMachPort? {
        CGEvent.tapCreate(
            tap: tap,
            place: .tailAppendEventTap,
            options: options,
            eventsOfInterest: mask,
            callback: handler,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
    }
}

private enum ScrollSource {
    case mouse
    case trackpad
}
