# AGENTS.md

This file is for coding agents and for people who change Topway. It lists the rules and the gotchas that keep the app working. [ARCHITECTURE.md](ARCHITECTURE.md) explains the code, [DESIGN.md](DESIGN.md) has the screen rules, and [CONTRIBUTING.md](CONTRIBUTING.md) has the code rules.

Topway is a native macOS menu bar app (SwiftUI) that talks directly to the Railway public GraphQL API. It has two builds: the Mac App Store build (`topway`) and the direct build (`topway-direct`), a notarized DMG with Sparkle updates. Both builds embed the widget extension `topway-widget`. The Xcode project has one local package, `Packages/TopwayCore`. The only third-party package is Sparkle, and only the direct build links it. [Direct build](#direct-build) tells why.

## Commands

```sh
# Build the App Store app and the direct app (with no signing; signing needs the certificate of team 7QNFW3929Z)
xcodebuild -project topway.xcodeproj -scheme topway -configuration Debug CODE_SIGNING_ALLOWED=NO build
xcodebuild -project topway.xcodeproj -scheme topway-direct -configuration Debug CODE_SIGNING_ALLOWED=NO build

# Build into a known location, then launch
xcodebuild -project topway.xcodeproj -scheme topway -configuration Debug \
  CODE_SIGNING_ALLOWED=NO -derivedDataPath build build
open build/Build/Products/Debug/topway.app

# Test the core (Swift Testing; run it here, not in Xcode)
swift test --package-path Packages/TopwayCore

# Format and lint
swift format --in-place --recursive topway topway-direct topway-widget Packages
swift format lint --recursive --strict topway topway-direct topway-widget Packages

# Make sure that the App Store archive has no Sparkle (CI runs it)
scripts/check-app-store-build.sh
```

Commits use `type(scope): brief description`, with no body. The types are `feat`, `fix`, `refactor`, `chore`, `docs`, `style` and `test`. Each commit has one purpose and must build.

## Platform

- The deployment target is macOS 26.2. The Liquid Glass APIs, such as `.buttonStyle(.glassProminent)`, need the macOS 26 SDK, so an older Xcode does not compile the app.
- Swift 6 with strict concurrency and `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`: each type in the app target is `@MainActor` unless it says otherwise. `TopwayCore` has no default isolation and uses `Sendable` types.
- Two app targets compile the `topway/` folder: `topway` for the Mac App Store, and `topway-direct` for the direct build, which also compiles `topway-direct/`. **The App Store build has no update code** (App Review Guideline 2.4.5). [Direct build](#direct-build) has the rules.
- The app is sandboxed (`topway/topway.entitlements`), with hardened runtime and only the `network.client` entitlement. The direct build adds two mach-lookup exceptions for Sparkle.
- Pass closure literals to SwiftUI APIs, for example `Button("Save") { save() }` and `set: { setValue($0) }`. Xcode 26.6 on CI crashes when a main-actor method reference is a `Button` action or a `Binding` setter.

## OAuth client ID

- Put `RAILWAY_OAUTH_CLIENT_ID = <id>` in `Config/OAuth.local.xcconfig`, which Git ignores. **Never commit `Config/OAuth.local.xcconfig` or a client ID**, and never put the ID in `Config/OAuth.xcconfig` (committed, with an empty value). [README.md](README.md#build-from-source) tells how to make a Native OAuth app.
- With no value (CI, a build from source), the app builds, but **Sign in with Railway** is not available. The start screen links to [docs/own-your-build.md](docs/own-your-build.md). To build with no client ID while the local file exists, add `RAILWAY_OAUTH_CLIENT_ID=` to the `xcodebuild` command.
- `Config/OAuth.xcconfig` includes the local file and is the base configuration of the app target. `topway/Info.plist` has `RailwayOAuthClientID = $(RAILWAY_OAUTH_CLIENT_ID)`. It merges with the generated Info.plist, and it is a membership exception of the synchronized folder.
- `RailwayOAuth.clientID(fromInfoValue:)` gives `nil` for an empty or not expanded value. Then `AppState.canSignIn` is `false`, and Topway does not read the saved sign-in.

## Sign-in callback

Keep these items in place, or the sign-in stops:

- The file `https://topway.pulgueta.com/.well-known/apple-app-site-association`. It names `7QNFW3929Z.com.pulgueta.topway` in `webcredentials`, and the server sends it as `application/json` with no redirect.
- The redirect URI `https://topway.pulgueta.com/oauth/callback` in the Railway OAuth app.
- The Associated Domains capability on the App ID, and `webcredentials:topway.pulgueta.com` in `topway/topway.entitlements` and `topway-direct/topway-direct.entitlements`.

Associated Domains give the redirect only to an app of team 7QNFW3929Z. Topway registers no URL scheme and runs no local server. This closes the custom-scheme risk (RFC 8252, section 8.6) only when the Railway OAuth app has no other redirect URI, so **remove `topway://oauth/callback` from the Railway OAuth app before the App Store release**.

## Sign in with Railway

Sign in with Railway is the only way to connect. There is no API token field and no Workspace ID field. The pure rules are in `TopwayCore/OAuth` (tested), and the app part is in `topway/SignIn`. [ARCHITECTURE.md](ARCHITECTURE.md#sign-in-with-railway) has the flow.

- Never send a client secret. Railway refuses a Native app that sends one.
- The scopes are `openid email profile offline_access workspace:admin` (`RailwayOAuth.scopes`), with `prompt=consent`. Railway gives a refresh token only with `prompt=consent`. Without `email` and `profile`, `me { workspaces }` is empty, and it has only the workspaces that the user selected on the consent page.
- `workspace:admin` is a maximum: Railway gives the role that the user has in each selected workspace. Topway deletes services and projects and reads billing, and only an admin can do that.
- `FormEncoding` encodes all values, also `+`.
- `AuthorizationCallback.code(in:state:)` checks the address, the state (also on an error), the `iss` value when it is there, and the code.
- The session is not ephemeral, so a user who is signed in to Railway in the browser sees only the consent page. A closed window is `OAuthError.cancelled` and shows no message.
- Token answers:

  | Answer | Result |
  |---|---|
  | 400 or 401 with `invalid_grant` (RFC 6749, 5.2) | `OAuthError.rejected`: the tokens are deleted, and the user signs in again. |
  | Another code, such as `invalid_client` | `requestRefused(code)`: the tokens stay, and the message gives the code. |
  | 429 or 5xx | `serverError`: the sign-in stays. |

- Never show the body of a token answer, only the code. Never log a token, and never put one in a URL.
- `OAuthTokens` is one Keychain item (`railwayOAuth`, JSON), so the two tokens change together. If the Keychain does not save renewed tokens after two writes, the tokens stay in memory, and `errorMessage` says that the next launch can need a new sign-in.
- Only one refresh runs at a time (`tokenRefresh`). Railway rotates refresh tokens, and a use of a rotated refresh token ends the whole authorization. When a refresh fails with a network error before the token expires, the request uses the current token.
- `SessionGeneration` (tested) stops late answers from crossing sessions:
  - A request from an earlier generation ends as `RailwayError.cancelled`, with no message and no retry (`permitsRetry`). It never sends a request again with the token of another account.
  - A refused refresh ends the sign-in only in the session where it started (`permitsSessionEnd`), so it does not close the window of **Sign in again**.
  - A refresh that succeeds while the same tokens stay is kept, also after **Sign in again** starts, because Railway can rotate the refresh token.
  - `endSession` stops a running confirmation action and closes the dialog. A log stream gets no token of a later session.
- Railway has no revocation endpoint (`/oauth/token/revocation` answers 404). **Sign out…** removes the Keychain item and the workspace choice, and its footer sends the user to the Apps page of the Railway account settings.

## AppState.init deletes data

`AppState.init` deletes the API token of earlier builds (the Keychain item and the `UserDefaults` key `railwayToken`). With no saved sign-in, it removes `workspaceId`, so an upgraded user sees the start screen. For this reason, the welcome window never makes an `AppState`.

## Keychain

- `KeychainStore` uses the data protection keychain (`kSecUseDataProtectionKeychain`, Apple TN3137). Its items belong to the access group of the app ID, `7QNFW3929Z.com.pulgueta.topway`. Thus the App Store build and the Developer ID build share the sign-in with no password prompt, and each build can delete it. The app ID entitlement gives this group, so `topway/topway.entitlements` has no `keychain-access-groups`.
- Earlier builds used the file-based keychain. There, only the code signature that made an item can delete it. `AppState.init` moves the sign-in one time (`KeychainMigration`, tested), then sets the `UserDefaults` key `keychainMoveDone`. **Never read the file-based keychain after the move**: an item of the other channel can stay there, and a sign-out would then bring it back at the next launch.
- A refused read (a locked keychain, or a user who denies the access) is not an absent item. Then the move is not done, and it tries again at the next launch. A successful sign-in, renewal or sign-out also sets `keychainMoveDone`, because the new session replaces the earlier item.
- `KeychainStore.delete` also tries to delete the file-based item, but its result comes only from the data protection keychain. Thus an item that stays does not stop **Sign out…**.
- A build with no signature (`CODE_SIGNING_ALLOWED=NO`) cannot use the data protection keychain (`errSecMissingEntitlement`), so it cannot save a sign-in. For the same reason, `swift test` has no tests for the real Keychain calls.

## Direct build

The direct build is a Developer ID app in a notarized DMG. Users download it from the website `topway.pulgueta.com`, the DMGs are in GitHub Releases, and Sparkle 2.10.1 gets the updates from `https://topway.pulgueta.com/appcast.xml`. It has the same bundle ID, team and sign-in as the App Store build. [ARCHITECTURE.md](ARCHITECTURE.md#distribution) explains the parts, and [docs/direct-distribution.md](docs/direct-distribution.md) is the release guide of the owner.

- Sparkle (through SPM) is the one exception to the rule of no third-party packages. App Review Guideline 2.4.5 does not permit update code in the App Store build, and Xcode links a package product to a target, not to a build configuration. Thus a second target is the standard way to keep Sparkle out of the App Store product, with no custom script phase.
- **Never import Sparkle or add update code in `topway/`.** Code for the direct build only goes in `topway-direct/`. Only the direct target defines `DIRECT_DISTRIBUTION`. Shared files use it only to make the `AppUpdater` (`TopwayApp`) and to show the Updates section (`SettingsView`).
- After a change to the project, a target or a package, run `scripts/check-app-store-build.sh`. It archives the `topway` scheme and fails if the product has the Sparkle framework, Sparkle symbols, Sparkle Info.plist keys or the `-spks` and `-spki` exceptions.
- The direct target has its own `topway-direct/Info.plist` (`SUFeedURL`, `SUPublicEDKey`, `SUEnableInstallerLauncherService`) and `topway-direct/topway-direct.entitlements`. The entitlements add the mach-lookup exceptions `$(PRODUCT_BUNDLE_IDENTIFIER)-spks` and `-spki`, which the Sparkle installer needs in the sandbox. **When you change `topway/Info.plist` or `topway/topway.entitlements`, make the same change in the direct files.**
- `Config/Direct.xcconfig` is the base configuration of the direct target. It includes `Config/OAuth.xcconfig` and sets `SPARKLE_PUBLIC_ED_KEY`, the public EdDSA key of Sparkle. With an empty key, `AppUpdater` does not start Sparkle and the Updates controls are off, as an empty OAuth client ID turns off the sign-in. The release script refuses an empty key. **Never commit the private key.**
- Both targets have the product name `topway`, so the executable and `CFBundleName` are `topway`. The direct target sets `WRAPPER_NAME = topway-direct.app` and `PRODUCT_MODULE_NAME = topway_direct`, so the products are `topway.app` and `topway-direct.app`. Do not use a custom `CONFIGURATION_BUILD_DIR` to keep the products apart: a custom folder broke the package imports. The release renames the direct app to `Topway.app`.
- Two copies of `com.pulgueta.topway` on one Mac, such as an unsigned build and the installed app, can stop the sign-in callback. [docs/direct-distribution.md](docs/direct-distribution.md#the-sign-in-does-not-come-back-to-the-app) tells how to remove the other copy.
- A version tag `v<MARKETING_VERSION>` makes a release: [`.github/workflows/release-direct.yml`](.github/workflows/release-direct.yml) runs [`scripts/release-direct.sh`](scripts/release-direct.sh). Sparkle compares the build number (`CFBundleVersion`), so each release needs a higher `CURRENT_PROJECT_VERSION` in the three targets. The widget must have the version and the build number of its app, and the release script stops if they are different.

## A rejected token must never trap the user

[ARCHITECTURE.md](ARCHITECTURE.md#failed-loads-and-a-rejected-token) tells how Topway finds a rejected token.

- A rejected token offers only **Sign in again**, and no retry. **Refresh** in the projects header is hidden, and **Refresh Projects** (Command-R) is not available.
- A failed **Sign in again** shows its message on the open screen, because the start screen does not show while the earlier sign-in stays. The message goes in `signInAgainError`, so the rejected state stays. A new `errorMessage` removes it.
- A "Not Authorized" answer to the spend request means no billing access, which Railway gives only to workspace admins. `AppState.fetchSpend` shows `Spend.failureMessage`, does not set `isTokenRejected` and does not refresh the token (`withAccessToken(retryingRejected: false)`).

## Railway API

- **User input always goes in GraphQL `variables`, never in the query text.** This prevents injection and escaping errors. `execute(query:variables:)` takes text values, and `execute(query:json:)` takes an input object or a `null`.
- `AppState` turns each thrown `RailwayError` into `errorMessage` and never throws to a view. A cancelled request is `RailwayError.cancelled` and shows no message.
- A new `AppState` action goes in an extension file, such as `AppState+DeploymentActions.swift`, and calls `run` or `runAction`, which report each failure in the same way. A new operation of `RailwayClient` also goes in an extension file.
- Use `environments.serviceInstances.latestDeployment`. Railway marks `Service.serviceInstances` as deprecated.
- Railway keeps sending soft-deleted projects with `deletedAt` set. `Workspace.projectList` and `Project.environmentList` filter them out.
- The public API cannot create a project, so **New project** opens the Railway dashboard.
- For a new subscription, use the WebSocket first. Check the document on the public endpoint with no token: a valid document answers "Not Authorized", "not found" or "Problem processing request", and a wrong one answers "Cannot query field".
- `RailwayDataSource.logs` asks its token provider at each connect and each poll, because a stream can run longer than one access token (`LogTokenTests`).
- `fetchVariables` sends `unrendered: true`, as the Railway CLI does. A reference then keeps its template, and a save does not replace it with the rendered value. Do not use `Variable.references`: it has no documented format.
- Never show or copy the value of a sealed variable. The editor cannot save an empty value over it (`EnvironmentVariable.permitsSave(of:as:sealedNames:)`). A reference link has names only: never add a value to its label.
- **Topway has no price table and calculates no cost.** Show only a cost that Railway gives.
- The incident request (`platformStatus`) and the database template request (`template(code:)`) send no token. Never add the token or a variable to the incident request: [PRIVACY.md](PRIVACY.md) says that it has none.
- **After Railway accepts a database deploy, never report the add as failed because a status request failed.** A network error, a GraphQL error or the end of the wait gives `DatabaseDeployResult.pending`, and the message tells the user not to add the database again.
- Railway has no branch in `ServiceInstanceUpdateInput`, so Topway does not change the source or the branch of a service.

[ARCHITECTURE.md](ARCHITECTURE.md#feature-notes) has the notes for each feature.

## Screens

Read [DESIGN.md](DESIGN.md) before you change a screen. The rules that matter most:

- Each action has a text label, and no action shows only on hover. The only icon-only buttons are back and close, with an accessibility label and `.help`.
- Each screen uses `ScreenLayout`, with `ScreenHeader` at the top and `ActionBar` at the bottom. Lists use `LazyVStack`, and sizes come from `Layout`.
- Liquid Glass is only in the bars (`.glass`, `.glassProminent`), in one `GlassEffectContainer` for each bar. Never on a list row.
- UI text is ASD-STE100 Simplified Technical English.

### Confirmations

Use `GlassConfirmationDialog` through `destructiveConfirmation(...)`. **Never use `alert` or `confirmationDialog`**: they show in a separate window, take the key focus, and close the `MenuBarExtra(.window)` popover. Call `appState.confirm(_:in:)` with a `ConfirmationRequest`, its `HarmLevel` and the window of the view (`@Environment(\.windowKind)`). The two windows share one `AppState`, so a view reads the dialog of its own window with `appState.pendingConfirmation(in:)`, also in `onExitCommand`:

| Level | Result | Actions |
|---|---|---|
| Low | No dialog. | Create a variable with a new name. Create an empty environment. |
| Medium | A dialog names the service and the environment. | Restart, redeploy, edit, overwrite or delete a variable. Copy an environment (its services deploy). Save service settings. Add or delete a domain. Add a database (Railway bills its usage). Cancel, roll back or remove a deployment. |
| High | The user types the exact name. | Delete a service, a project or an environment. |

### Accessibility

[docs/accessibility.md](docs/accessibility.md) has the App Store evaluation and the manual checks. Keep these rules:

- A button that shows in each row names its item in the accessibility label, and `accessibilityInputLabels` gives Voice Control the visible text.
- A status is never color only. Each custom animation and transition reads `accessibilityReduceMotion`.
- An error that shows away from the control posts an `AccessibilityNotification.Announcement`, but only while its window appears active. `appearsActive` is in the ID of the `.task` that posts, so a closed menu bar window says nothing, and the error is said when the window opens.
- Pure wording for a label, such as `HealthSummary.statusDescription`, goes in `TopwayCore` with tests.

## Topway window

[DESIGN.md](DESIGN.md#topway-window) has the layout, and [ARCHITECTURE.md](ARCHITECTURE.md#topway-window) has the scene and the selection rule.

- **Keep `LSUIElement = YES`, and do not change the activation policy for the window.** Topway has no Dock icon. `OpenWindowButton` activates the app, so the window comes to the front. Only `AppUpdater` changes the policy, while an update shows.
- The window and the menu bar window get the same `AppState`. Never make a second one.
- The detail area reuses the screens of the menu bar window. A screen there gets `onDismiss: nil` (no back button). It is at least 360 points wide and can be wider, so do not use a fixed width in a screen.
- `WindowSelection.reconciled` (`TopwayCore`, tested) clears the selection when a reload removes the service or its project.

## Refresh and alerts

- Auto-refresh is one cancellable `Task` loop in `AppState`. A change of the setting or the interval restarts it.
- `initializeAutoRefresh()` runs from the `.task` of `MenuBarLabel`, so the refresh starts at launch, not when the popover opens. It also loads the projects one time.
- Set `alertSnapshot = nil` when the sign-in or the workspace changes. A `nil` snapshot gives no alerts.
- The notification center keeps a weak reference to `NotificationPresenter`, so `TopwayApp` keeps it.
- Settings asks for notification permission only when the user turns alerts on. `LaunchAtLoginToggle` reads the system state of `SMAppService.mainApp` and keeps no copy.

## Welcome window

[DESIGN.md](DESIGN.md#welcome-window) has the pages, the keys, the colors and the contrast numbers.

- **Never make an `AppState` in the welcome window**, because `AppState.init` changes the Keychain and `UserDefaults`.
- Pages 1 to 3 show bundled images made from invented data: `WelcomeProjects`, `WelcomeHealth` and `WelcomeDeployments` in `topway/Assets.xcassets`, each with a light and a dark variant. **Never bundle images of a real account.**
- To make an image again, show the view with invented data in the welcome window through a temporary change that you do not commit. Commit `e9acda90` has the earlier copies (`ProjectsFragment`, `HealthFragment`, `DeploymentsFragment`). Then:
  1. Build the Debug app with `CODE_SIGNING_ALLOWED=NO`, and open it with the argument `-welcomeWindowShown NO`. Use a Retina display, and keep the window active: an inactive window dims the glass buttons.
  2. Capture the window with no shadow (`screencapture -o -l <window number>`, 1560 × 976 pixels), one time in the light appearance and one time in the dark appearance. Capture the two in the same minute if the view shows the time.
  3. Crop 768 × 840 pixels at x 792, y 136 (the stage area inside `stageInset`). Fill the transparent round corner of the window with the stage color, and save the PNG with the Display P3 profile.
  4. Open each image, and compare the window before and after the change.
- `WelcomeFragment` keeps each copy inert. Keep all three: `allowsHitTesting(false)` (no clicks), `focusable(false)` (Tab does not stop on its buttons), and one accessibility element with `children: .ignore` and `WelcomePage.pictureDescription`.
- `FragmentProjectsHeader` and `StartFragment` copy parts of `ProjectsHeader` and `StartView`, which read `AppState`. When you change the view, change the copy.
- To see the window again in development, delete the `UserDefaults` key `welcomeWindowShown` and launch. Give `defaults delete` the full path, because `defaults delete com.pulgueta.topway` changes the container file when it exists:
  - A signed build (sandboxed): `~/Library/Containers/com.pulgueta.topway/Data/Library/Preferences/com.pulgueta.topway.plist`
  - A build with `CODE_SIGNING_ALLOWED=NO` (not sandboxed): `~/Library/Preferences/com.pulgueta.topway.plist`

## Widget

[ARCHITECTURE.md](ARCHITECTURE.md#widget) has the data flow, and [DESIGN.md](DESIGN.md#widget) has the layout.

- **The widget never calls Railway and has no token.** It reads only the `WidgetSnapshot` that the app writes to the App Group defaults. Never add a token, an ID or a variable value to the snapshot. [PRIVACY.md](PRIVACY.md) lists its names.
- The App Group `7QNFW3929Z.com.pulgueta.topway` is in `topway/topway.entitlements`, `topway-direct/topway-direct.entitlements`, `topway-widget/topway-widget.entitlements` and `WidgetSnapshot.appGroupID`. Change them together. A macOS app group ID that starts with the Team ID needs no provisioning profile.
- The App Group ID is the same text as the Keychain access group of the sign-in. A macOS app gets the Keychain access group of an app group only when a provisioning profile validates all its entitlements. **Do not give the widget a provisioning profile**, so it cannot read the sign-in. The release script gives the profile only to the `.app`.
- Call `WidgetCenter.shared.reloadAllTimelines()` only when `WidgetSnapshot.needsReload(after:)` is `true`. WidgetKit limits the reloads, and by default auto-refresh loads every 30 seconds.
- The widget target has the default isolation `MainActor`, as the app. WidgetKit calls `TimelineProvider` outside the main actor, so `HealthTimelineProvider` and `HealthEntry` are `nonisolated`.
- The widget shows the symbols of the menu bar icon from `Health.symbolName`. Its words (`WidgetSnapshot.title`, `detail` and `moreFailingText`) are in `TopwayCore`, with tests.
- Check the widget with a signed build. A build with no signature (`CODE_SIGNING_ALLOWED=NO`) has no entitlements, so it has no App Group and no sandbox.

## Problem reports

Topway collects no data and has no crash SDK. Problem reports go only through GitHub Issues.

- **Settings > Help** opens the link from `IssueReportLink` (`TopwayCore/Reports`, tested). It fills the device fields of a form in `.github/ISSUE_TEMPLATE` from `DeviceDetails`.
- The query item names are the field IDs of the forms, so change them together. GitHub fills only text fields from a link, so the device fields are `input` fields, not dropdowns.
- The `architecture` field reads the hardware (`hw.optional.arm64` and `sysctl.proc_translated`), not `#if arch`, so an Intel build with Rosetta gives "Apple silicon (arm64) with Rosetta".
- **Never add a token, a Workspace ID or project data to the link.**
