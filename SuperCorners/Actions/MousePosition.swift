//
//  MousePosition.swift
//  SuperCorners
//
//  Created by Daniyal Master on 2025-05-24.
//

import SwiftUI

private var lastCorner: CornerPosition.Corner?

@MainActor
func getCornerMousePosition(actionSet: ActionSet) {
    @AppStorage("delayTimer") var delayTimer = 0.0
    @AppStorage("cornerTriggerSensitivity") var cornerTriggerSensitivity = 5.0
    @AppStorage("zoneTriggerSensitivity") var zoneTriggerSensitivity = 5.0

    @AppStorage("playSoundEffect") var playSoundEffect = false
    @AppStorage("selectedSoundEffect") var selectedSound: SoundEffect = .purr

    enum SoundEffect: String, CaseIterable, Identifiable {
        case basso = "Basso"
        case blow = "Blow"
        case bottle = "Bottle"
        case frog = "Frog"
        case funk = "Funk"
        case glass = "Glass"
        case hero = "Hero"
        case morse = "Morse"
        case ping = "Ping"
        case pop = "Pop"
        case purr = "Purr"
        case sosumi = "Sosumi"
        case submarine = "Submarine"
        case tink = "Tink"

        var id: String { self.rawValue }

        func play() {
            NSSound(named: NSSound.Name(self.rawValue))?.play()
        }
    }

    let mousePosition: NSPoint = NSEvent.mouseLocation

    for screen in NSScreen.screens {
        let corners: [CornerPosition.Corner] = [.topLeft, .topRight, .bottomLeft, .bottomRight, .top, .left, .right, .bottom]

        for corner in corners {
            let position = CornerPosition(screen: screen, corner: corner)
            let cornerPoint = position.coordinate

            let sensitivity: CGFloat = {
                switch corner {
                case .topLeft, .topRight, .bottomLeft, .bottomRight:
                    return cornerTriggerSensitivity
                case .top, .right, .left, .bottom:
                    return zoneTriggerSensitivity
                }
            }()

            let tolerance: CGFloat = sensitivity * 10
            let zoneSize = sensitivity * 100

            let hitZone: CGRect = {
                switch corner {
                case .topLeft, .topRight, .bottomLeft, .bottomRight:
                    return CGRect(
                        x: cornerPoint.x - tolerance / 2,
                        y: cornerPoint.y - tolerance / 2,
                        width: tolerance,
                        height: tolerance
                    )

                case .top, .bottom:
                    return CGRect(
                        x: cornerPoint.x - zoneSize / 2,
                        y: cornerPoint.y - tolerance / 2,
                        width: zoneSize,
                        height: tolerance
                    )

                case .left, .right:
                    return CGRect(
                        x: cornerPoint.x - tolerance / 2,
                        y: cornerPoint.y - zoneSize / 2,
                        width: tolerance,
                        height: zoneSize
                    )
                }
            }()

            if hitZone.contains(mousePosition) {
                if corner != lastCorner {
                    lastCorner = corner

                    if !isFrontmostAppIgnored() {
                        if actionSet.actionAssignment(for: corner).actionID != "doNothing" {
                            Task { @MainActor in
                                VisualOverlayManager.shared.show(in: hitZone)
                            }
                        }
                    }

                    if !isFrontmostAppIgnored() {
                        if delayTimer > 0.0 {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delayTimer) {
                                let currentMousePosition = NSEvent.mouseLocation

                                guard hitZone.contains(currentMousePosition),
                                      !isFrontmostAppIgnored()
                                else {
                                    return
                                }

                                triggerCornerAction(
                                    for: corner,
                                    actionSet: actionSet
                                )

                                if playSoundEffect {
                                    NSSound(named: NSSound.Name(selectedSound.rawValue))?.play()
                                }
                            }
                        } else {
                            triggerCornerAction(
                                for: corner,
                                actionSet: actionSet
                            )

                            if playSoundEffect {
                                NSSound(named: NSSound.Name(selectedSound.rawValue))?.play()
                            }
                        }
                    }
                }
                return
            }
        }
    }

    // Only hide when leaving a zone, not on every mouse move.
    guard lastCorner != nil else {
        return
    }

    lastCorner = nil

    Task { @MainActor in
        VisualOverlayManager.shared.hide()
    }
}

private func isFrontmostAppIgnored() -> Bool {
    guard let frontmostAppPath = NSWorkspace.shared.frontmostApplication?.bundleURL?.path else {
        return false
    }

    @AppStorage("ignoredAppPaths") var ignoredAppPathsData: Data = .init()

    let ignoredAppPaths = (try? JSONDecoder().decode(
        [String].self,
        from: ignoredAppPathsData
    )) ?? []

    return ignoredAppPaths.contains(frontmostAppPath)
}
