import Testing
@testable import VaneCore

@Test func versionIsPresent() {
    #expect(!VaneCore.version.isEmpty)
}
