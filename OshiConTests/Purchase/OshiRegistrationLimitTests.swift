//
//  OshiRegistrationLimitTests.swift
//  OshiConTests
//

@testable import OshiCon
import Testing

struct OshiRegistrationLimitTests {
    @Test("無料で登録できるのは 5 人まで。6 人目から Plus が要る")
    func limit() {
        #expect(OshiRegistrationLimit.freeLimit == 5)
        #expect(OshiRegistrationLimit.firstPlusOnlyPosition == 6)
    }

    @Test(
        "無料では、推しが 5 人未満のときだけ新しく登録できる",
        arguments: [(0, true), (4, true), (5, false), (6, false), (10, false)]
    )
    func free(registeredCount: Int, canRegister: Bool) {
        #expect(OshiRegistrationLimit.canRegister(registeredCount: registeredCount, isPlusUnlocked: false) == canRegister)
    }

    @Test("Plus なら、何人いても新しく登録できる", arguments: [0, 4, 5, 6, 10])
    func plus(registeredCount: Int) {
        #expect(OshiRegistrationLimit.canRegister(registeredCount: registeredCount, isPlusUnlocked: true))
    }
}
