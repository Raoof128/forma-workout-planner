# Build 3 Apple compliance

Reviewed 4 December 2026. Apple's current upload minimum is Xcode 26 with the
iOS/watchOS 26 SDKs since 28 April 2026. The iOS upload deployment floor is
iOS 13 since 9 September 2026. Starting April 2027, Apple lists iOS/watchOS
27 SDKs and iOS 15 deployment for uploads. The local 27.2 SDKs and the project
iOS 17.0/watchOS 10.0 floors fit both published timeframes.
[Requirements](https://developer.apple.com/support/upcoming-requirements/) ·
[Submitting](https://developer.apple.com/app-store/submitting/) ·
[Xcode system requirements](https://developer.apple.com/xcode/system-requirements/)

| Clause       | Source review and still-required evidence                                                                                                                            |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1.4, 2.3     | General lifting technique and training log. Apple accepted the screenshot set. Regional declarations and remaining device evidence are open. |
| 2.1, 4.2     | Native guest training, history and progress are available. A fresh sign-in verified the dedicated reviewer account on the live service. The physical end-to-end journey remains open. |
| 2.5          | The distribution package passed the final bundle, signature and privacy manifest checks. Background workout and paired Watch device verification remain open. |
| 3.1          | Free app with no in-app purchases in the reviewed scope. Confirm the store offer.                                                                                    |
| 4.8          | First-party email, password and optional MFA. The third-party/social-login alternative requirement does not apply.                                                   |
| 5.1.1, 5.1.2 | In-app deletion uses password and email confirmation. The seven-category App Privacy label was published after owner attestation. Physical account and prior health consent evidence remain open. |
| 5.1.3        | Watch purpose strings and limited health types declared. Validate grant, denial, revocation, save/discard and synced boundaries.                                     |
| 5.2          | App Store Connect displays the owner’s third-party rights declaration. Existing guide attribution and the Terms exception are documented. The underlying distribution-rights review remains open. |

The source-level findings use Apple's
[review guidelines](https://developer.apple.com/app-store/review/guidelines/),
[account deletion guidance](https://developer.apple.com/support/offering-account-deletion-in-your-app/),
[App Privacy details](https://developer.apple.com/app-store/app-privacy-details/)
and [third-party SDK requirements](https://developer.apple.com/support/third-party-SDK-requirements/).
Required-reason API declarations have been required since 1 May 2024.
The reviewed native package uses first-party Swift and Apple frameworks.
[Required-reason APIs](https://developer.apple.com/support/upcoming-requirements/requirement-20240501a)

App Information displayed Health & Fitness and age rating 9+. Verify remaining
entity, DSA, storefront, export and regulated-medical-device details where
required for release. FORMA's reviewed use is general fitness.
[App Store Connect](https://developer.apple.com/help/app-store-connect/) ·
[DSA](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/) ·
[Medical-device declaration](https://developer.apple.com/news/?id=nyqbfz1y) ·
[OAIC Australian Privacy Principles](https://www.oaic.gov.au/privacy/australian-privacy-principles)
