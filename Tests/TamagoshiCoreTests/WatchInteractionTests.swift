import XCTest
@testable import TamagoshiCore

final class WatchInteractionTests: XCTestCase {
    /// 38 mm and 42 mm Series 3, landscape and portrait.
    private let screens: [(Double, Double)] = [(170, 136), (195, 156), (136, 170), (156, 195)]

    func testDockHeaderAndPetFitOnEverySeries3Screen() {
        for (width, height) in screens {
            let layout = WatchStageLayout(width: width, height: height)
            XCTAssertEqual(WatchStageLayout.headerHeight + layout.stageHeight + layout.dockTouchHeight, height, accuracy: 0.001)
            XCTAssertLessThan(layout.dockWidth, width)
            XCTAssertGreaterThan(WatchStageLayout.dockBottomInset, 0)
            XCTAssertLessThanOrEqual(layout.petSize, layout.stageHeight)
            XCTAssertGreaterThanOrEqual(layout.petSize, 80)
            let grown = layout.petSize * layout.fittedPetScale(1.32)
            XCTAssertLessThanOrEqual(grown, layout.stageHeight + WatchStageLayout.headerHeight + 0.001)
        }
    }

    private func touch(_ x: Double, dx: Double = 0, dy: Double = 0, selected: Int, width: Double = 154) -> DockTouchResult {
        return DockTouchResolver.resolve(locationX: x, translationX: dx, translationY: dy,
                                         dockWidth: width, selectedIndex: selected, count: 7)
    }

    func testTapStartsTheIconUnderTheFinger() {
        for selected in 0..<7 {
            XCTAssertEqual(touch(77, selected: selected), .activate(index: selected))
            XCTAssertEqual(touch(77 + 48, selected: selected), selected < 6 ? .activate(index: selected + 1) : .none)
            XCTAssertEqual(touch(77 - 48, selected: selected), selected > 0 ? .activate(index: selected - 1) : .none)
        }
        // A finger that shakes a little still taps.
        XCTAssertEqual(touch(77, dx: 6, dy: -7, selected: 6), .activate(index: 6))
    }

    func testSwipeOnlyScrollsAndNeverStartsAnAction() {
        for selected in 0..<7 {
            for dx in stride(from: -200.0, through: 200.0, by: 7.0) where abs(dx) > DockTouchResolver.tapSlop {
                guard case .scroll(let index) = touch(77, dx: dx, selected: selected) else {
                    return XCTFail("swipe \(dx) did not scroll")
                }
                XCTAssertTrue((0..<7).contains(index))
            }
        }
        XCTAssertEqual(touch(77, dx: -20, selected: 2), .scroll(toIndex: 3))
        XCTAssertEqual(touch(77, dx: 20, selected: 2), .scroll(toIndex: 1))
        XCTAssertEqual(touch(77, dx: -100, selected: 2), .scroll(toIndex: 4))
        XCTAssertEqual(touch(77, dx: 2, dy: -40, selected: 2), .none)
    }

    func testSettingsCanBeReachedWithTwoSwipesAndOneTap() {
        var selected = 0
        for _ in 0..<2 {
            guard case .scroll(let index) = touch(140, dx: -140, selected: selected) else { return XCTFail("no scroll") }
            selected = index
        }
        XCTAssertEqual(WatchCarouselAction(rawValue: selected), .settings)
        XCTAssertEqual(touch(77, selected: selected), .activate(index: WatchCarouselAction.settings.rawValue))
    }

    func testTouchZonesCoverThePet() {
        XCTAssertEqual(PetTouchZone.zone(atX: 20, y: 10, petSize: 80), .leftEar)
        XCTAssertEqual(PetTouchZone.zone(atX: 60, y: 10, petSize: 80), .rightEar)
        XCTAssertEqual(PetTouchZone.zone(atX: 40, y: 45, petSize: 80), .nose)
        XCTAssertEqual(PetTouchZone.zone(atX: 5, y: 45, petSize: 80), .leftEar)
        XCTAssertEqual(PetTouchZone.zone(atX: 75, y: 45, petSize: 80), .rightEar)
        XCTAssertEqual(PetTouchZone.zone(atX: 40, y: 70, petSize: 80), .tummy)
        XCTAssertEqual(PetTouchZone.zone(atX: 0, y: 0, petSize: 0), .tummy)
    }

    func testEveryMovementEndsCalmAndStaysSoft() {
        let animations: [PetVisualAnimation] = [
            .idle, .blinking, .petting, .hugging, .eating, .bathing, .knocking, .sendingHearts, .sleeping,
            .scratchLeftEar, .scratchRightEar, .sneezing, .dizzy, .loving, .yawning
        ]
        var motions: [PetMotion] = animations.map { .reaction($0) }
        motions += [.hop, .settle, .curiousTilt(left: true), .curiousTilt(left: false), .poke(nil)]
        motions += PetTouchZone.allCases.map { .poke($0) }
        for motion in motions {
            let frames = motion.keyframes
            XCTAssertEqual(frames.first?.time, 0, "\(motion)")
            XCTAssertEqual(frames.last?.pose, .neutral, "\(motion)")
            XCTAssertLessThan(frames.last?.time ?? 99, 2.5, "\(motion)")
            for (a, b) in zip(frames, frames.dropFirst()) {
                XCTAssertGreaterThanOrEqual(b.time - a.time, 0.1, "\(motion)")
            }
            for frame in frames {
                XCTAssertTrue((0.85...1.15).contains(frame.pose.squashX), "\(motion)")
                XCTAssertTrue((0.85...1.15).contains(frame.pose.squashY), "\(motion)")
                XCTAssertLessThanOrEqual(abs(frame.pose.tilt), 13, "\(motion)")
                XCTAssertTrue((-9.0...3.0).contains(frame.pose.bounceY), "\(motion)")
            }
        }
    }

    func testEarScratchLeansTowardsTheFinger() {
        XCTAssertTrue(PetMotion.reaction(.scratchLeftEar).keyframes.dropLast().allSatisfy { $0.pose.tilt < 0 })
        XCTAssertTrue(PetMotion.reaction(.scratchRightEar).keyframes.dropLast().allSatisfy { $0.pose.tilt > 0 })
    }

    func testRubbingPoseIsLimited() {
        let pose = PetPose.following(translationX: 500, translationY: -500)
        XCTAssertLessThanOrEqual(pose.tilt, 13)
        XCTAssertLessThanOrEqual(pose.squashY, 1.12)
        XCTAssertEqual(PetPose.following(translationX: 0, translationY: 0), .neutral)
    }

    func testPhoneConfigDoesNotUndoNewerWatchChoices() {
        let sent = Date(timeIntervalSince1970: 1_000)
        let phone = AIConfig(geminiAPIKey: "G", grokAPIKey: "X", ttsEnabled: true, petSpecies: .bunny, updatedAt: sent)
        var watch = AIConfig(ttsEnabled: false, orientationMode: .portrait, petSpecies: .kitty)
        watch.applyPreset(.grok)

        let kept = watch.merging(phoneConfig: phone, watchChangedAt: sent.addingTimeInterval(60))
        XCTAssertEqual(kept.petSpecies, .kitty)
        XCTAssertFalse(kept.ttsEnabled)
        XCTAssertEqual(kept.orientationMode, .portrait)
        XCTAssertEqual(kept.trimmedAPIKey, "X")
        XCTAssertEqual(kept.trimmedGeminiKey, "G")

        XCTAssertEqual(watch.merging(phoneConfig: phone, watchChangedAt: sent.addingTimeInterval(-60)), phone)
        XCTAssertEqual(watch.merging(phoneConfig: phone, watchChangedAt: nil), phone)
    }
}
