import Foundation
import XCTest

@testable import FORMACore

/// App Review 5.1.1(v): an iPhone-only member finishes deletion by pasting the
/// emailed link or code; the app posts it to delete-user with its own session.
final class AccountDeletionWireTests: XCTestCase {
  private let origin = URL(string: "https://forma.example.test")!
  private let token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6"

  func testReadsTheTokenFromTheCodeTheWebsiteLinkAndTheCallbackLink() {
    for pasted in [
      token,
      "  \(token)\n",
      "https://forma.example.test/#delete-account?token=\(token)",
      "https://forma.example.test#delete-account?token=\(token)",
      "\nhttps://forma.example.test/#delete-account?token=\(token)  ",
      "https://FORMA.example.test/api/auth/delete-user/callback?token=\(token)&callbackURL=%2F",
    ] {
      XCTAssertEqual(AccountWire.deletionToken(from: pasted, origin: origin), token, pasted)
    }
  }

  func testRefusesLinksToAnotherPlaceAndMalformedCodes() {
    for pasted in [
      "",
      "   ",
      "https://attacker.example/#delete-account?token=\(token)",
      "http://forma.example.test/#delete-account?token=\(token)",
      "https://forma.example.test:8443/#delete-account?token=\(token)",
      "https://user@forma.example.test/#delete-account?token=\(token)",
      "https://forma.example.test/#account?token=\(token)",
      "https://forma.example.test/other#delete-account?token=\(token)",
      "https://forma.example.test/api/auth/verify-email?token=\(token)",
      "https://forma.example.test/#delete-account?token=",
      "https://forma.example.test/#delete-account",
      "a<b",
      "two words",
      String(repeating: "a", count: 257),
    ] {
      XCTAssertNil(AccountWire.deletionToken(from: pasted, origin: origin), pasted)
    }
  }

  func testTheConfirmationPostsOnlyTheTokenToDeleteUser() throws {
    let request = AccountWire.confirmAccountDeletion(token: token)
    XCTAssertEqual(request.method, "POST")
    XCTAssertEqual(request.path, "/api/auth/delete-user")
    let body = try XCTUnwrap(request.body)
    let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String])
    XCTAssertEqual(object, ["token": token])
  }

  func testASpentOrForeignTokenIsExplainedInFormaWords() {
    let body = Data(#"{"code":"INVALID_TOKEN","message":"Invalid token"}"#.utf8)
    let failure = AccountWire.deletionFailure(status: 404, body: body)
    XCTAssertEqual(failure.kind, .rejected)
    XCTAssertFalse(failure.endsSession)
    XCTAssertTrue(failure.message.contains("expired, was already used"))
    let ended = AccountWire.deletionFailure(
      status: 401, body: Data(#"{"code":"UNAUTHORIZED"}"#.utf8))
    XCTAssertTrue(ended.endsSession)
    let changed = AccountWire.deletionFailure(
      status: 409, body: Data(#"{"error":"account_changed"}"#.utf8))
    XCTAssertEqual(changed.kind, .accountChanged)
  }

  func testOnlyTheAccountsDeletedAnswerCountsAsADeletion() {
    XCTAssertTrue(
      AccountWire.confirmsDeletion(Data(#"{"success":true,"message":"User deleted"}"#.utf8)))
    for body in [
      #"{"success":true,"message":"Verification email sent"}"#, #"{"success":false}"#, "null", "",
      #"{"message":"User deleted"}"#,
    ] {
      XCTAssertFalse(AccountWire.confirmsDeletion(Data(body.utf8)), body)
    }
  }

  func testOnlyAnOtpauthLinkOpensTheAuthenticator() {
    func enrollment(_ uri: String) -> TwoFactorEnrollment {
      TwoFactorEnrollment(totpURI: uri, secret: "SECRET", backupCodes: [])
    }
    XCTAssertEqual(
      enrollment("otpauth://totp/FORMA:me?secret=ABC&issuer=FORMA").authenticatorURL?.scheme,
      "otpauth")
    XCTAssertNotNil(enrollment("OTPAUTH://totp/FORMA:me?secret=ABC").authenticatorURL)
    for uri in [
      "https://attacker.example/otpauth", "javascript:alert(1)", "tel:123", "", "otpauth-evil://x",
    ] {
      XCTAssertNil(enrollment(uri).authenticatorURL, uri)
    }
  }
}
