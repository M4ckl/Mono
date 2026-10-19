import Testing
@testable import Mono

struct LayoutModeTests {

    @Test(arguments: [false, true])
    func wideLargeDisplayIsTwoPane(hasBlocks: Bool) {
        #expect(LayoutMode.resolve(isRegularWidth: true, isWiderThanTall: true, hasBlocks: hasBlocks) == .twoPane)
    }

    @Test(arguments: [(true, false), (false, true), (false, false)])
    func otherwiseSingleWithBlocks(size: (isRegularWidth: Bool, isWiderThanTall: Bool)) {
        #expect(LayoutMode.resolve(isRegularWidth: size.isRegularWidth, isWiderThanTall: size.isWiderThanTall, hasBlocks: true) == .single)
    }

    @Test(arguments: [(true, false), (false, true), (false, false)])
    func otherwiseCreateOnlyWithoutBlocks(size: (isRegularWidth: Bool, isWiderThanTall: Bool)) {
        #expect(LayoutMode.resolve(isRegularWidth: size.isRegularWidth, isWiderThanTall: size.isWiderThanTall, hasBlocks: false) == .createOnly)
    }
}
