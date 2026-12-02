import DesignSystem
import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("SuccessIconTitle VoiceOver Tests")
struct SuccessIconTitleViewTests {
    // Literal keys with no catalogue entry resolve to themselves, so the
    // component is tested independently of any screen's copy.
    private func makeViewModel(
        accessibilityTraits: UIAccessibilityTraits = .header
    ) -> SuccessIconTitleViewModel {
        SuccessIconTitleViewModel(
            icon: GDSImageViewModel(
                image: UIImage(systemName: "checkmark.circle") ?? UIImage(),
                accessibilityIdentifier: "test-icon"
            ),
            title: GDSTextViewModel(
                title: "Test title",
                accessibilityTraits: .header,
                accessibilityIdentifier: "test-title"
            ),
            accessibilityPrefix: "Success",
            accessibilityTitle: "Test title",
            accessibilityIdentifier: "test-icon-title",
            accessibilityTraits: accessibilityTraits
        )
    }

    private func makeStack(
        _ viewModel: SuccessIconTitleViewModel
    ) throws -> UIStackView {
        let view = try #require(viewModel.createUIView() as? SuccessIconTitleView)
        #expect(view.subviews.count == 1)
        return try #require(view.subviews.first as? UIStackView)
    }

    @Test("Accessibility label is '<prefix>: <title>'")
    func accessibilityLabelFormat() throws {
        let viewModel = makeViewModel()
        #expect(viewModel.accessibilityLabel == "Success: Test title")

        let stack = try makeStack(viewModel)
        #expect(stack.accessibilityLabel == "Success: Test title")
    }

    @Test("Icon and title are exposed as a single grouped accessibility element")
    func groupedElement() throws {
        let stack = try makeStack(makeViewModel())
        #expect(stack.isAccessibilityElement)
        #expect(stack.shouldGroupAccessibilityChildren)
        #expect(stack.accessibilityIdentifier == "test-icon-title")
    }

    @Test("Group uses the header trait by default")
    func defaultHeaderTrait() throws {
        let stack = try makeStack(makeViewModel())
        #expect(stack.accessibilityTraits == .header)
    }

    @Test("Group uses custom traits when provided")
    func customTraits() throws {
        let stack = try makeStack(makeViewModel(accessibilityTraits: .staticText))
        #expect(stack.accessibilityTraits == .staticText)
    }

    @Test("Icon is hidden from VoiceOver so it is never read or image-described on its own")
    func iconHidden() throws {
        let stack = try makeStack(makeViewModel())
        #expect(stack.arrangedSubviews.count == 2)

        let icon = stack.arrangedSubviews[0]
        #expect(icon.accessibilityIdentifier == "test-icon")
        #expect(icon.isAccessibilityElement == false)
        #expect(icon.accessibilityElementsHidden)
        #expect(icon.accessibilityTraits == .none)
    }

    @Test("Title is not a separate accessibility element, so it is not read twice")
    func titleNotSeparateElement() throws {
        let stack = try makeStack(makeViewModel())
        let title = stack.arrangedSubviews[1]
        #expect(title.accessibilityIdentifier == "test-title")
        #expect(title.isAccessibilityElement == false)
    }

    @Test("Icon and title are stacked vertically with 16pt spacing")
    func layout() throws {
        let stack = try makeStack(makeViewModel())
        #expect(stack.axis == .vertical)
        #expect(stack.spacing == CGFloat(DesignSystem.Spacing.default))
    }
}
