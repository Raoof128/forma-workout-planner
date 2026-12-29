import FORMACore
import XCTest

@testable import FORMA

final class PhoneWatchImportTests: XCTestCase {
  private let member = AccountProfile(id: "member-a", name: "A", email: "a@example.test")
  private let plain = WorkoutSession(name: "Phone", startedAt: 1)
  private let recorded = WorkoutSession(
    name: "Watch", startedAt: 2, watch: WorkoutWatchSummary(elapsedSeconds: 60))

  private func review(_ phone: Workspace, generation: Int = 1) -> PhoneWatchImport {
    PhoneWatchImport(phone: phone, profile: member, member: member.id, generation: generation)
  }

  func testNoWatchDataNeedsOnlyTheExistingBackupAndAcknowledgement() {
    let plainReview = review(Workspace(history: [plain]))
    XCTAssertEqual(plainReview.count, 0)
    XCTAssertNil(plainReview.consentText)
    XCTAssertNotNil(
      plainReview.missingRequirement(copyReady: false, acknowledged: true, approval: nil))
    XCTAssertNotNil(
      plainReview.missingRequirement(copyReady: true, acknowledged: false, approval: nil))
    XCTAssertNil(plainReview.missingRequirement(copyReady: true, acknowledged: true, approval: nil))
  }

  func testOnlyRecordedSummariesCountAndClearingConsentBlocksTheImportAgain() {
    let second = WorkoutSession(
      name: "Another", startedAt: 3,
      watch: WorkoutWatchSummary(elapsedSeconds: 90, averageHeartRate: 95))
    let phone = Workspace(history: [recorded, plain, second])
    let request = review(phone)
    XCTAssertEqual(request.summaryCount, "2 Apple Watch summaries")
    XCTAssertEqual(
      request.consentText,
      "I agree to send 2 Apple Watch summaries to my FORMA account (a@example.test) for my workout history and progress."
    )
    var approval: PhoneWatchImport?
    XCTAssertNotNil(
      request.missingRequirement(copyReady: true, acknowledged: true, approval: approval))
    approval = request
    XCTAssertNil(
      request.missingRequirement(copyReady: true, acknowledged: true, approval: approval))
    XCTAssertNotNil(
      request.missingRequirement(copyReady: false, acknowledged: true, approval: approval))
    XCTAssertNotNil(
      request.missingRequirement(copyReady: true, acknowledged: false, approval: approval))
    approval = nil
    XCTAssertNotNil(
      request.missingRequirement(copyReady: true, acknowledged: true, approval: approval))
  }

  func testConsentIsBoundToTheReviewedRevisionAndDestinationSession() {
    let phone = Workspace(revision: 4, history: [recorded])
    let approval = review(phone)
    XCTAssertEqual(approval.summaryCount, "1 Apple Watch summary")
    let other = AccountProfile(id: "member-b", name: "B", email: "b@example.test")
    let second = WorkoutSession(name: "Second", startedAt: 3, watch: recorded.watch)
    let changed = [
      review(Workspace(revision: 4, history: [recorded, second])),
      review(Workspace(revision: 5, history: [recorded])),
      review(phone, generation: 2),
      PhoneWatchImport(phone: phone, profile: other, member: other.id, generation: 1),
    ]
    for request in changed {
      XCTAssertNotNil(
        request.missingRequirement(copyReady: true, acknowledged: true, approval: approval))
    }
    let mismatched = PhoneWatchImport(
      phone: phone, profile: member, member: other.id, generation: 1)
    XCTAssertNil(mismatched.consentText)
    XCTAssertNotNil(
      mismatched.missingRequirement(copyReady: true, acknowledged: true, approval: mismatched))
  }
}
