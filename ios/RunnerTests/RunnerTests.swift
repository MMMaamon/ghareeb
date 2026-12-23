import XCTest

final class RunnerTests: XCTestCase {
  func testCommunityBundle() throws {
    let info = try XCTUnwrap(Bundle.main.infoDictionary)
    XCTAssertEqual(info["CFBundleDisplayName"] as? String, "غريب")
    XCTAssertNil(info["CFBundleURLTypes"])
    XCTAssertNil(info["NSCameraUsageDescription"])
    XCTAssertNil(info["NSMicrophoneUsageDescription"])
    XCTAssertNil(info["NSPhotoLibraryUsageDescription"])
    XCTAssertNil(info["NSContactsUsageDescription"])
  }
}
