//
//  CustomIconKeeperTests.swift
//  LiftoffTests
//
//  更新後保留自訂圖示的判斷：被更新蓋掉才貼回，使用者自己移除就忘掉，別的路徑（Debug 版）不碰。
//

import Testing
@testable import Liftoff

struct CustomIconKeeperTests {
    private let app = "/Applications/Liftoff.app"

    @Test func savesWheneverCustomIconExists() {
        #expect(CustomIconKeeper.action(hasCustomIcon: true, saved: nil, current: ("20", app)) == .save)
        #expect(CustomIconKeeper.action(hasCustomIcon: true, saved: ("19", app), current: ("20", app)) == .save)
    }

    @Test func restoresAfterUpdateWipedIt() {
        #expect(CustomIconKeeper.action(hasCustomIcon: false, saved: ("20", app), current: ("21", app)) == .restore)
    }

    @Test func forgetsWhenUserRemovedItWithoutUpdating() {
        #expect(CustomIconKeeper.action(hasCustomIcon: false, saved: ("20", app), current: ("20", app)) == .forget)
    }

    @Test func ignoresOtherCopiesSharingPreferences() {
        let debug = "/Users/x/liftoff/build/Build/Products/Debug/Liftoff.app"
        #expect(CustomIconKeeper.action(hasCustomIcon: false, saved: ("20", app), current: ("20", debug)) == .none)
        #expect(CustomIconKeeper.action(hasCustomIcon: false, saved: nil, current: ("20", app)) == .none)
    }
}
