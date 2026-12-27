import AppCore
import AppKit
import Carbon.HIToolbox
import Testing

@testable import GlassUI

@MainActor
@Suite struct OnboardingViewTests {
    private static let optionSpace = Shortcut(keyCode: UInt32(kVK_Space), modifiers: .option)

    @Test func theStepsFollowThePageAndBackIsOnlyPastTheFirst() {
        let view = OnboardingView()
        let page = NSView()
        view.show(page, step: 0, title: "Hotkey", detail: "Pick a key")
        #expect(view.steps.states == [.current, .pending, .pending, .pending])
        #expect(view.back.isHidden)
        #expect(view.page === page)
        #expect(view.title.stringValue == "Hotkey")

        let next = NSView()
        view.show(next, step: 1, title: "Modules", detail: "")
        #expect(view.steps.states == [.done, .current, .pending, .pending])
        #expect(!view.back.isHidden)
        #expect(unsafe page.superview == nil)
        #expect(view.page === next)
    }

    @Test func theButtonsReportBackAndContinue() {
        let view = OnboardingView()
        var events: [String] = []
        view.onBack = { events.append("back") }
        view.onContinue = { events.append("continue") }
        view.back.performClick(nil)
        view.next.performClick(nil)
        #expect(events == ["back", "continue"])
        #expect(view.next.keyEquivalent == "\r")
    }

    @Test func theHotKeyStepMarksTheKeyInUse() {
        let step = HotKeyStepView()
        step.show(Self.optionSpace, usesCommandSpace: true)
        #expect(step.commandSpace.isSelected)
        #expect(!step.another.isSelected)
        #expect(step.key.shortcut == nil)

        step.show(Self.optionSpace, usesCommandSpace: false)
        #expect(!step.commandSpace.isSelected)
        #expect(step.another.isSelected)
        #expect(step.key.shortcut == Self.optionSpace)
        #expect(step.another.accessibilityValue() as? Bool == true)
    }

    @Test func pressingACardAsksForThatKey() {
        let step = HotKeyStepView()
        var events: [String] = []
        step.onCommandSpace = { events.append("command space") }
        step.onRecord = { anchor in events.append(anchor === step.key ? "record" : "elsewhere") }
        #expect(step.commandSpace.accessibilityPerformPress())
        #expect(step.another.accessibilityPerformPress())
        #expect(step.key.accessibilityPerformPress())
        #expect(events == ["command space", "record", "record"])
    }

    @Test func spaceChoosesTheFocusedCard() throws {
        let step = HotKeyStepView()
        var chosen = 0
        step.onCommandSpace = { chosen += 1 }
        let space = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: 0, context: nil, characters: " ", charactersIgnoringModifiers: " ",
                isARepeat: false, keyCode: UInt16(kVK_Space)))
        #expect(step.commandSpace.acceptsFirstResponder)
        #expect(step.commandSpace.canBecomeKeyView)
        step.commandSpace.keyDown(with: space)
        #expect(chosen == 1)
    }
}
