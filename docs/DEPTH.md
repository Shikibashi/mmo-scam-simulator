# Board Review and the deeper campaign rules

Run `.tooling/godot --path .` from the project directory. Choose **Open a studio → Board Review** for the 12-month scenario. New full campaigns use the same rules for 36 months, and the demo still covers six months. Existing saved campaigns continue with their original rules. The portable 1.0.1 archives describe the prior release.

## Decisions that carry forward

- **Promises.** Look up what was promised, to whom, for when, and how much money was assigned to it. A later date keeps the scope. A smaller version changes the acceptance target. A cancellation returns the outstanding assigned receipts and closes the related claims. Earlier terms and payments stay on record. A promise can be revised once, and a fully repaid pledge's unused game-copy entitlement can be withdrawn once.
- **Production.** Maintenance, player support, a showcase response and feature work draw from the same monthly team capacity. Support processes outstanding claims before launch and reduces churn once people are playing. When the support backlog clears and trust recovers, some former players return.
- **Launch.** Focused release needs Live Servers, The First Province, Combat and Talents, and Build and Support Tools. An expansive release also needs the remaining core work and a lower level of debt. Its higher revenue potential comes with continuing support and server costs. An unfinished public commitment stays open even after the studio ships.
- **Audiences and rivals.** Pledge receipts, game admissions and renewals have different sources. Creators reach particular audiences, and rivals can draw prospective customers away. The Creator network shows who joined, left or returned and why. Cash book entries link payments to their causes where applicable.
- **Case history.** The first showcase can create an open review with a deadline. Later options depend on the earlier commitment and what the studio can substantiate in the build. Evidence links lead back to the promise and earlier response, and the closing report records consequential amendments and follow-ups.

## Local evidence

- `tests/run.sh depth` exercises the new rules, future and legacy save behavior, both release scopes, the persistent showcase, a 12-month end-to-end strategy comparison, and the demo. A same-state comparison verifies that providing a playable showcase opens an option that screening the concept reel does not. The test also checks that simultaneous rival releases reach both the audiences and the news.
- `tests/run.sh acceptance` and `tests/run.sh endings` keep the previous rules under regression coverage. The earlier recorded balance study describes those rules. It does not qualify the updated economy.
- Fresh automated studio campaigns run through the source project. The comparison between passive and active policies is exploratory. Unfamiliar-player evaluation of the new choices remains open.
