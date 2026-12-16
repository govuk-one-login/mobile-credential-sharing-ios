/// The predefined steps of the sharing walkthrough.
@MainActor
enum SharingWalkthroughConfiguration {
    static let steps: [WalkthroughStep] = [
        .step(
            imageName: "sharingWalkthroughStep1Image",
            imageDescriptionKey: "sharingWalkthroughStep1ImageDescription",
            titleKey: "sharingWalkthroughStep1Title",
            textKey: "sharingWalkthroughStep1Body"),
        .step(
            imageName: "sharingWalkthroughStep2Image",
            imageDescriptionKey: "sharingWalkthroughStep2ImageDescription",
            titleKey: "sharingWalkthroughStep2Title",
            textKey: "sharingWalkthroughStep2Body"),
        .step(
            imageName: "sharingWalkthroughStep3Image",
            imageDescriptionKey: "sharingWalkthroughStep3ImageDescription",
            titleKey: "sharingWalkthroughStep3Title",
            textKey: "sharingWalkthroughStep3Body")
    ]
}
