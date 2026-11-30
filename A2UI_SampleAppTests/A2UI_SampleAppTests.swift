import XCTest
import A2UICore
@testable import A2UI_SampleApp

@MainActor
final class A2UI_SampleAppTests: XCTestCase {
    func testBundledExamplesCreateRenderableSurfaces() throws {
        for example in EmbeddedA2UIExample.allCases {
            let store = try A2UISurfaceStore(json: example.messages())
            XCTAssertFalse(store.processor.surfaceGroupModel.surfacesMap.isEmpty, example.title)
            XCTAssertTrue(store.processor.surfaceGroupModel.surfacesMap.values.allSatisfy { $0.rootNode != nil }, example.title)
        }
    }

    func testInvalidComponentsDoNotAppearAsASuccessfulSurface() throws {
        let invalid = """
        [{"version":"1.0","createSurface":{"surfaceId":"test","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"}},{"version":"1.0","updateComponents":{"surfaceId":"test","components":[{"id":"root","component":"Text","text":"Title","variant":"h2"}]}}]
        """
        XCTAssertThrowsError(try A2UISurfaceStore(json: invalid))
    }
}
