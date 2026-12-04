# Architecture

This page tells you where the Topway code goes and how data moves through the app.

## Layers

| Part | Location | What it does |
|---|---|---|
| Core | `Packages/TopwayCore` | Sends requests to Railway, and keeps the models and the rules. It does not use SwiftUI. |
| App | `topway` | Shows the screens, and keeps the app state in `AppState`. |
| Direct build | `topway-direct` | The Sparkle updater and the Updates setting. Only the direct build compiles it. See [Distribution](#distribution). |
| Widget | `topway-widget` | The WidgetKit extension. It shows the health that the app writes to the App Group. See [Widget](#widget). |

The app and the widget import the core. The core never imports them.

### Core folders

| Folder | Contents |
|---|---|
| `API` | `RailwayDataSource`, `RailwayClient`, `RailwayError`, the GraphQL types and the WebSocket client (`GraphQLWebSocket`, `GraphQLSubscription`). |
| `API/Responses` | Internal types that decode Railway responses. |
| `MCP` | Railway AI: `RailwayMCPClient`, the JSON-RPC and server-sent event types, `MCPToolResult`, `DeploymentDiagnosis`, `AgentRequest`, `AgentReply`, `AgentConversation` and `PendingProjectReload`. See [Railway AI](#railway-ai). |
| `Models` | `Project`, `Service`, `Deployment` and the other types that the app uses. |
| `OAuth` | Sign in with Railway: `PKCE`, `AuthorizationRequest`, `AuthorizationCallback`, `RailwayOAuthClient`, `OAuthTokens`, `WorkspaceChoice` and `SessionGeneration`. |
| `Storage` | `KeychainStore`, which keeps the tokens in the data protection keychain, and `KeychainMigration`, which moves the sign-in of earlier builds from the file-based keychain one time. |
| `Health` | `HealthSummary`, `Health`, `AlertSnapshot`, `HealthAlert` and `AlertKind`. |
| `Logs` | `LogLine`, `LogKind`, `LogEvent`, `LogConnection`, `LogBuffer` and the reconnect and polling rules. |
| `Confirmation` | `HarmLevel` and `ConfirmationRules`. |
| `Recovery` | `RecoveryAction` and `RecoveryRules`: the actions after a failed load. |
| `Reports` | `IssueReportLink`: the link to a GitHub issue form, with the `DeviceDetails` filled in. It has no token and no project data. |
| `References` | Variable references, reference completion and the service graph. |
| `Window` | `WindowSelection`: the item in the sidebar of the Topway window, and its rule after a reload. |
| `Widget` | `WidgetSnapshot`: the health that the widget shows, its storage in the App Group, its words and the reload rule. |
| `Environments`, `Settings`, `Domains`, `Databases`, `Metrics`, `Spend`, `Status` | The rules of the feature with the same name. `Settings` is for service settings, and `Status` is for the Railway incident banner. See [Feature notes](#feature-notes). |

### App folders

Each folder has the name of a feature.

| Folder | Contents |
|---|---|
| `App` | The entry point, `AppState` and its extensions, `MainView`, navigation, `StartView` and `IncidentBanner`. |
| `App/Welcome` | The welcome window. See [Welcome window](#welcome-window). |
| `AI` | Railway AI: `ExplainFailureView`, `AskRailwayView`, `AgentEntryView`, `AIConsentView`, `TurnOnAIButton` and `RailwayAIText`. See [Railway AI](#railway-ai). |
| `App/Window` | The Topway window: `TopwayWindow`, `WindowSidebar`, `WindowDetail` and `OpenWindowButton`. See [Topway window](#topway-window). |
| `Health` | `MenuBarLabel`, `AlertNotifier` and `NotificationPresenter`. |
| `Projects` | The projects screen, its top bar, the project rows and the project **Manage** menu. |
| `Services` | The service screen and its tabs, the service **Manage** menu, the service rows, service settings and add service. |
| `Deployments`, `Logs`, `Variables`, `Metrics`, `Domains`, `Environments`, `ServiceLinks`, `Spend` | The screens and rows of each feature. |
| `SignIn` | `WebSignIn` (the `ASWebAuthenticationSession` window), `SignInButton` and the workspace list. |
| `Settings` | The Settings window: Account, Alerts, Railway AI, launch at login and Help. |
| `Shared` | The screen layout, the bars, button styles, state views, the confirmation dialog and `openAppSettings`. |

## Scenes

`TopwayApp` has four scenes.

| Scene | What it shows |
|---|---|
| `MenuBarExtra` (style `.window`) | The menu bar icon (`MenuBarLabel`) and the menu bar window (`MainView`). |
| `Window` (`id: "welcome"`) | The welcome window (`WelcomeView`), only at the first launch. |
| `Window` (`id: "topway"`) | The Topway window (`TopwayWindow`), with a sidebar. It opens from **Open window** or Command-0. |
| `Settings` | The native Settings window. |

### Welcome window

Topway has no Dock icon (`LSUIElement`), so the welcome window shows a new user where the menu bar icon is.

- `defaultLaunchBehavior` is `.presented` until the `UserDefaults` key `welcomeWindowShown` is set, and `.suppressed` after. `WelcomeView` sets the key when it appears, and activates the app so the window comes to the front. No setting shows the window again.
- `restorationBehavior(.disabled)` keeps the window closed at the next launch. `windowResizability(.contentSize)` gives it a fixed size.
- Pages 1 to 3 show bundled images from `Assets.xcassets`. Page 4 shows a copy of the start screen, made with the views of the app. The window reads no data. It never makes an `AppState`, because `AppState.init` changes the Keychain and `UserDefaults`.

[DESIGN.md](DESIGN.md#welcome-window) has the pages, the sizes, the colors and the accessibility rules.

### Topway window

The Topway window shows the projects in a `NavigationSplitView`. [DESIGN.md](DESIGN.md#topway-window) has the layout and the copy.

- The menu bar window and the Topway window get the same `AppState`. The data, the loads and the errors are the same in the two windows.
- `defaultLaunchBehavior(.suppressed)` and `restorationBehavior(.disabled)`: the window never opens at launch. `LSUIElement` stays, and the activation policy does not change, so Topway has no Dock icon. `OpenWindowButton` calls `openWindow(id:)`, then `NSApp.activate()`, so the window comes to the front. The command **Open Window** (Command-0) uses the same button.
- The sidebar selects one `WindowSelection`: `.usage` or `.service(projectId:serviceId:)`. After each project load, `WindowSelection.reconciled` keeps the selection only when its project still has the service. Else it gives `nil`, and the detail area shows the empty state. The usage belongs to the workspace, so it stays. A new workspace, a sign-out and a new sign-in clear the selection.
- The detail area shows `ServiceView` or `SpendView` with `onDismiss: nil`: `ScreenHeader` then has no back button. `.id(selection)` gives each service its own tab, environment and steps.
- With no sign-in, no workspace, a rejected token or a failed first load, `TopwayWindow` shows `StartView`, `WorkspacePickerView` or `ErrorStateView`, as the menu bar window does.

## Screens and navigation

- There is no `NavigationStack`. `MainView` shows one `NavigationDestination`: the projects, usage, add service, environments, service links or one service.
- `ServiceView` shows one `ServiceDestination`: the overview, the variable editor, the logs, the settings, the domains, the diagnosis of a failed deployment (`explainFailure`) or Ask Railway (`askRailway`). The overview has the tabs **Variables**, **Deployments** and **Metrics** (`ServiceTab`).
- Escape goes back one step. `ServiceView` handles its own steps first, then `MainView` handles the others.
- The Topway window has a `NavigationSplitView`. Its sidebar selects one `WindowSelection`, and the detail area shows `ServiceView` or `SpendView`. See [Topway window](#topway-window).

Follow [DESIGN.md](DESIGN.md) when you add or change a screen.

## Data flow

1. A view calls a method on `AppState`, which calls `RailwayClient` through the `RailwayDataSource` protocol.
2. `RailwayClient` sends a GraphQL request. All user input goes in `variables`. Never put user input in the query text.
3. The data source returns a value or throws a `RailwayError`.
4. `AppState` updates its properties. Most write methods then call `loadProjects()`. When an action fails, `AppState` sets `errorMessage`, and `ErrorBanner` or `ErrorStateView` shows it.

## Sign in with Railway

Sign in with Railway is the only way to connect. Topway is a Railway OAuth app of the type Native (Public), with PKCE S256 and no client secret.

1. **Sign in with Railway** calls `AppState.signIn()`. `WebSignIn` opens the Railway page in an `ASWebAuthenticationSession` window, with the HTTPS callback `https://topway.pulgueta.com/oauth/callback` (Associated Domains `webcredentials`).
2. `AuthorizationCallback.code(in:state:)` checks the callback. `RailwayOAuthClient.exchange` sends the code, the client ID and the PKCE verifier. Topway saves `OAuthTokens` as one item in the data protection keychain. The item belongs to the access group of the app ID, so the App Store build and the Developer ID build share it. At launch, `AppState` moves the item of earlier builds from the file-based keychain one time (`KeychainMigration`).
3. `AppState.loadAccount()` reads the name, the email and the shared workspaces. `WorkspaceChoice` selects the saved workspace or the only one. With several, the projects screen shows the workspace list.
4. `AppState.withAccessToken` gives each request a token. It refreshes the token 5 minutes before it expires, and one time after a "Not Authorized" answer. Only one refresh runs at a time.
5. `SessionGeneration` changes on a new sign-in and a sign-out, but not on a refresh. A late answer from an earlier generation changes nothing, and a sign-out closes the sign-in window.

The client ID comes from the build (see [AGENTS.md](AGENTS.md#oauth-client-id)). With no value, **Sign in with Railway** is not available, and the start screen links to [docs/own-your-build.md](docs/own-your-build.md). At launch, `AppState` removes the API token of earlier builds and does not use it.

## Railway AI

Railway AI uses two tools of the Railway MCP server, with the access token of Sign in with Railway. The scopes of the sign-in do not change: a test on 2026-12-03 showed that the MCP server accepts the token. The token is opaque, so Topway does not decode it. [DESIGN.md](DESIGN.md#railway-ai) has the screens and the copy, and [PRIVACY.md](PRIVACY.md#railway-ai) tells the user what goes to Railway.

| Feature | Tool | Arguments | Changes data |
|---|---|---|---|
| **Explain this failure** | `get-deployment-diagnosis` | `projectId`, `deploymentId` | No |
| **Ask Railway** | `railway-agent` | `projectId`, `environmentId`, `serviceId`, `message`, `threadId` (a follow-up only) | Yes. The agent acts as the user. |

### Consent

- `AppState.isAIEnabled` (`UserDefaults` key `aiEnabled`) is `false` by default. While it is `false`, `explainFailure` and `askAgent` send nothing, and the two screens show `AIConsentView` with **Turn on Railway AI**. The setting is also in **Settings > Railway AI**.
- The consent is content of the screen, not a sheet, because a sheet closes the menu bar window.

### MCP client

`RailwayMCPClient` (an actor) uses the Streamable HTTP transport of MCP, protocol `2025-06-18`, at `https://mcp.railway.com/mcp`.

1. Each message is a JSON-RPC 2.0 POST with `Content-Type: application/json`, `Accept: application/json, text/event-stream` and `Authorization: Bearer <access token>`.
2. The first call opens a session: `initialize` (with `clientInfo` "Topway" and the app version), then the notification `notifications/initialized` (202). The response to `initialize` gives the `Mcp-Session-Id` header. Later requests send it and `MCP-Protocol-Version`.
3. `tools/call` sends `{"name", "arguments"}`. The result is `MCPToolResult`: the text items and `isError`.
4. The server answers with JSON or with server-sent events (`ServerSentEvents`). In an event stream, `MCPResponseBody` reads only the response with the ID of the request. It skips the notifications and the requests of the server.

| Answer | Result |
|---|---|
| 401 | `RailwayError.unauthorized`. `AppState.withAccessToken` refreshes the token and calls one more time. A second 401 gives the rejected-token state, with **Sign in again**. |
| 404, or 400 with a message about the session, in a session | The session opens again one time, then the call goes again. This is also true during the handshake (`notifications/initialized`). A second time gives `RailwayError.httpStatus`. |
| 429 | `RailwayError.rateLimited`, with `Retry-After`. |
| A JSON-RPC error | `RailwayError.graphQLError` with the message: "Railway sent an error: …". |
| No response with the ID of the request, in a JSON body or in the event stream | `RailwayError.unknown`. A message with a `method` is not a response. |
| A tool result with `isError` | A result, not an error. The screen shows the text of Railway. |

- A session belongs to the token that opened it (`MCPSession`). A refreshed token or the token of another account opens a new session, so a session never crosses accounts. The server did not run a request that it refused, so a retry cannot repeat an action of the agent.
- Timeouts (the seconds that a request can wait for data): 30 for the handshake, 60 for a diagnosis, and 300 for the agent, because the agent works for up to 4 minutes before it answers.
- The event stream can start with one byte order mark (U+FEFF). `ServerSentEvents` removes it.
- Topway never logs a token, a question, an answer or an ID.

### Results

- `DeploymentDiagnosis`: `available(text)`, or `unavailable(message:)` for a tool error or no text. Railway makes a diagnosis when a deployment fails, so it can be missing for a short time or for a crash. The screen then tells the user to read the logs.
- `AgentReply`: the text, `isError` and `threadId`. When the agent works for more than 4 minutes, it answers early with a thread. The format of the thread is not documented, so `AgentReply` reads it from `structuredContent.threadId`, then from text that is a JSON object, then from a line such as "threadId: abc". A line with "null", "none", "nil" or "undefined" gives no thread.
- `AgentConversation` keeps the entries (question, answer, problem, failure, note), the last thread and `isWaiting`. `fail(_:)` adds the error of a failed request as a failure. `Entry.announcement` is the VoiceOver text of an answer, a problem or a failure. A follow-up uses the last thread. `needsChangeWarning` is `true` before the first message. `replyCount` counts the answers and the problems.

### App

- `AppState+AI` sends each request through `run`, so the token, the refresh and the errors are the same as for the GraphQL API. `mcpClient` is one `RailwayMCPClient`, which the two windows share.
- `ExplainFailureView` loads the diagnosis when it opens, and keeps it while the view stays.
- The conversations are in `AppState.agentConversations`, one for each `AgentScope` (project, environment and service), in memory only. The request of a conversation runs in a task of `AppState` (`agentTasks`), so it continues when the screen or the window closes, and the two windows show the same conversation. **Stop waiting** cancels the request in Topway only: the agent can continue on Railway.
- A failed request adds a failure to its conversation, so the user sees the error when the screen opens again, and no other screen shows it. Only a rejected token stays in the shared `errorMessage`, so each screen offers **Sign in again**.
- No Railway AI request starts while the token is rejected, because `run` clears the rejected state and a retry sends the rejected token again. `explainFailure` and `askAgent` return at once, **Send** is off, and `ServiceView` does not load the variables again after an answer.
- The agent can change the variables and deploy. When the `replyCount` of the selected environment increases, `ServiceView` loads the variables and the deployments again, also while Ask Railway shows. The settings and the domains load each time they open. After an answer, `AppState.askAgent` also loads the projects again, so the sidebar and the environment picker show services and environments that the agent added or removed. The agent can remove the environment or the service of the open conversation, and the reload then closes its screen with the answer. So while an Ask Railway screen is open in a window, the reload waits (`PendingProjectReload`), and it runs one time when the last one closes. A screen closes when the user leaves it, or when the window shows another service. A closed menu bar window keeps its screen, so closing it does not count. Closing the Topway window counts. The reload does not run while the token is rejected.
- `endAgentConversations()` cancels the requests and removes the conversations on a sign-out, a new sign-in and when Railway AI is turned off.

## Failed loads and a rejected token

`ErrorStateView` shows a failed load. Its buttons come from `RecoveryRules.actions(isTokenRejected:)`, through `AppState.recoveryActions`:

| State | Buttons |
|---|---|
| Railway did not accept the token | **Sign in again**. No retry, because the same token fails again. |
| Other failures | **Try again** and **Open Settings**. |

- Railway answers a request with a bad token with status 200 and the GraphQL error "Not Authorized". `RailwayError.init(graphQLErrors:)` makes `unauthorized` from that message, for HTTP requests and for the socket. An HTTP 401 also gives `unauthorized`, and `RailwayError.isTokenRejected` is `true` only for it.
- `AppState.isTokenRejected` is `true` while `errorMessage` comes from that error, after one refresh did not help.
- When Railway does not accept the refresh token, the sign-in ends, and the start screen shows why.
- **Settings > Account > Sign out…** calls `AppState.signOut()`. It deletes the tokens from the Keychain, removes the workspace choice and the projects, and stops the refresh. `isConfigured` is then `false`, so `MainView` shows the start screen.

## Health and alerts

The projects query gets the latest deployment of each service in each environment (`environments.serviceInstances.latestDeployment`). Do not use `Service.serviceInstances`: Railway marks it as deprecated. `Project.serviceStatuses` gives one `ServiceStatus` for each service and environment that has a deployment. It leaves out environments and service instances that have `deletedAt` set.

`HealthSummary` gives one health for all projects:

| Health | Latest statuses |
|---|---|
| Failing | One or more `FAILED` or `CRASHED`. |
| In progress | No failing status, and one or more `BUILDING`, `DEPLOYING`, `INITIALIZING`, `NEEDS_APPROVAL`, `QUEUED`, `REMOVING` or `WAITING`. |
| Healthy | All other statuses, for example `SUCCESS`, `REMOVED`, `SKIPPED`, `SLEEPING` or an unknown status. No services also gives healthy. |

`MenuBarLabel` shows the health in the menu bar, with an accessibility label such as "Topway, 2 services failing" (`HealthSummary.statusDescription`).

`AlertSnapshot` keeps the last settled state (deployment ID and status) of each service in each environment. A status is settled when it is not in progress. An in-progress status does not replace the settled state, so a fix that builds first still gives a recovery alert. After each project load, `AppState` updates the snapshot:

| Change in the settled state | Alert |
|---|---|
| To `FAILED`, or a new `FAILED` deployment | Deployment failed |
| To `CRASHED`, or a new `CRASHED` deployment | Service crashed |
| From `FAILED` or `CRASHED` to `SUCCESS` | Service recovered |

There is no alert for the first load, for the same deployment with the same status, for a new or a removed service, or for a muted project. `AppState` clears the snapshot when the sign-in or the workspace changes, so the first load after a change gives no alerts.

- `AlertNotifier` shows a local notification for each alert, only when **Send alerts** is on and the user gave permission. The notification names the service, the environment and the project.
- `NotificationPresenter` is the notification center delegate. `TopwayApp` sets it at launch, so alerts show as banners also while the menu bar window is open.
- `UserDefaults` keeps `alertsEnabled` (off by default) and `mutedProjectIds`.
- Launch at login uses `SMAppService.mainApp`. The system keeps that state, so Settings reads it each time.

## Widget

The widget extension `topway-widget` (`com.pulgueta.topway.widget`) is in `Contents/PlugIns` of both apps. It is sandboxed, with the App Group `7QNFW3929Z.com.pulgueta.topway` and no network entitlement. It never calls Railway and has no token. [DESIGN.md](DESIGN.md#widget) has the layout and the words.

1. After each project load, `AppState.updateWidget(for:)` makes a `WidgetSnapshot`: the health, the number of services, the names of the failing services and their projects, the workspace name and the time. It writes the snapshot as JSON to `UserDefaults(suiteName: WidgetSnapshot.appGroupID)`, key `widgetSnapshot`.
2. It calls `WidgetCenter.shared.reloadAllTimelines()` only when `needsReload(after:)` is `true`: for the first snapshot after launch, and when the health, the number of services, the failing services or the workspace change. A new time alone does not reload the widget, because WidgetKit limits the reloads.
3. `HealthTimelineProvider` reads the snapshot. Its timeline asks again after 15 minutes, so the "Updated" time stays near when the health does not change. A failed load writes nothing, so the time shows the age of the data.
4. A sign-out, an end of the sign-in and a launch with no sign-in remove the snapshot and reload the widget. The widget then tells the user to sign in.

A click on the widget opens Topway. Topway registers no URL scheme, so the widget does not open the Topway window.

## Logs

### WebSocket client

`GraphQLWebSocket` sends one subscription with the `graphql-transport-ws` protocol to `wss://backboard.railway.com/graphql/v2`. It moves text frames through `MessageTransport`, so tests use scripted frames (`ScriptedTransport`, `ScriptedConnector`) and an injected sleep, with no network.

- Railway reads the token from the `Authorization: Bearer` header of the upgrade request, as the Railway CLI does. `connection_init` has no payload.
- `GraphQLSubscription` keeps the protocol rules and has no network code, so tests use it directly. A GraphQL error in `error` or `next` gives `RailwayError.graphQLError`.
- A refused upgrade with status 401, the close codes 4401 and 4403, and the message "Not Authorized" give `RailwayError.unauthorized`, the same error as an HTTP 401.
- The socket accepts messages up to 16 MiB (`maximumMessageSize`), because one message can hold many log lines.
- `SocketKeepalive` finds a half-open socket. Every 20 seconds, it checks for a message from the server since the last check. If there is one, it sends a protocol `ping`. If there is none, it drops the socket, and the stream connects again. So a dead socket drops at most 40 seconds after its last message.
- The keepalive uses the protocol `ping`, not `URLSessionWebSocketTask.sendPing`. The GraphQL server sends the protocol `pong`, but a proxy can answer a WebSocket ping frame.

### Log streams

`RailwayDataSource.logs(_:deploymentId:token:)` gives an `AsyncThrowingStream` of `LogEvent`: new lines, or a change of the connection (`live`, `reconnecting`, `polling`). The subscription and the query are `deploymentLogs` and `buildLogs`, with `limit: 500` and the alias `lines`.

| Socket result | Next step |
|---|---|
| A live socket drops, or a reconnect fails | Connect again with a backoff: 2, 4, 8, 16, then 30 seconds. A payload resets the backoff. The state is `reconnecting`. After 5 reconnects in a row that do not connect, poll. |
| A live socket fails 3 times in a row before it gives a payload | A network error: poll. Bad data (`decodingError`, `unknown`): stop the stream with the error. |
| The socket never connected in this stream | Poll the matching query every 5 seconds. The state is `polling`. |
| Railway sends an error, or does not accept the token | Stop the stream with the error. Polling gets the same answer. |

`LogRecovery` keeps these rules and has no network code. While the stream polls, a network error does not stop it, and every 60 seconds (12 polls) it tries the socket again. The build log query also reads the deployment status: when the build is finished (the status is not `BUILDING`, `QUEUED`, `WAITING`, `INITIALIZING` or `NEEDS_APPROVAL`), the log ends.

A server `complete` ends the stream, with no polling. In one hour, a polling stream sends at most 720 polls and 60 socket tries. A socket that connects, gives a line and drops each time resets the backoff, so a stream can connect up to 1,800 times in one hour.

`LogDeduplicator` removes lines that a reconnect or a poll gives again. A line is a duplicate when its timestamp, message and severity are equal to one of the last 1,000 lines. It does not compare times, because Railway can add a line with an earlier timestamp.

### Logs screen

- `LogsView` opens on **Build** when the deployment status is `BUILDING`, `QUEUED`, `WAITING`, `INITIALIZING`, `NEEDS_APPROVAL` or `FAILED` (`Deployment.defaultLogKind`), and on **Deploy** for all other statuses.
- The **Build** and **Deploy** tabs each start a new stream. The stream stops when the screen closes or the tab changes.
- `LogBuffer` keeps the newest 1,000 lines in memory.
- The screen follows new lines until the user scrolls up. `LogScrollMetrics` checks the bottom first, so a bounce at the bottom keeps follow on.

## Feature notes

Each feature keeps its pure rules in a `TopwayCore` folder, with tests.

### Metrics

- `fetchMetrics` reads the `metrics` query for one service in one environment. `MetricWindow` gives the start date and `sampleRateSeconds` (30, 60 or 240, as the Railway CLI does).
- `MetricsView` loads on open, on a new time range and on **Refresh**. It does not poll.

### Environments and service settings

- `environmentCreate` takes `projectId`, `name` and an optional `sourceEnvironmentId`. With a source, Railway copies its services, variables and settings.
- `ServiceSettings.changes(from:)` sends only the changed values: `serviceUpdate` for a new name (all environments), and `serviceInstanceUpdate` for the other settings (one environment). An empty field goes as `null`.
- To add a service setting, add a case to `ServiceSetting` (the raw value is the field name on Railway) and to the response type.

### Domains

- A service gets one Railway domain in an environment (`DomainRules.canAddRailwayDomain`). `CustomDomainStatus.records` gives the records of Railway, then a TXT record `railway-verify=<token>` at `verificationDnsHost` until `verified` is true, as the Railway CLI shows them.
- Topway shows a domain as text and does not open it.

### Databases

- The raw values of `DatabaseTemplate` (`postgres`, `mysql`, `redis`, `mongo`) are the template codes on Railway.
- `deployDatabase` reads the public template, gives each variable its default (`TemplateConfig.filled`), and sends `templateDeployV2`. A variable with no default that is not optional stops the deploy (`TemplateConfigProblem`), because Topway has no screen to ask for it.
- `waitForDatabase` asks `workflowStatus` each 2 seconds, at most 30 times and 60 seconds, with a 10-second limit for each request. `Complete` ends the wait, `Error` throws, and all other answers wait.

### Variables and references

- A value can hold `${{api.VAR}}` (a service), `${{shared.VAR}}` (a shared variable) and `${{VAR}}` (the same service), with spaces inside the braces. A service name follows the rule of the Railway CLI (`auto_wrap_reference`). Malformed text, such as `secret(32)`, gives no target.
- `fetchProjectVariables` reads the shared variables and the variables of each service in one request, with the aliases `s0`, `s1`…
- A sealed variable shows "Sealed" with a lock. **Copy all** gives a `#` comment line with its name only. A save replaces the value, and Railway keeps it sealed.

### Service links

- `ServiceGraph` makes one edge for each pair of services, with the sorted names of the variables. A reference to the same service gives no edge.
- When a reload removes the selected environment, `EnvironmentSelection.reconciled` selects the first one. `ServiceView` uses the same rule: it goes back to its overview and closes an open dialog. With no environment, it shows "No environments" and disables **Settings**, **Domains** and **Redeploy**.

### Deployments

`Deployment.availableActions` gives the **Manage** menu: cancel for a build or a deploy in progress, roll back when Railway gives `canRollback: true`, and remove for a deployment that runs, crashed or sleeps.

### Spend

`workspace.customer` gives `currentUsage` (Railway calculates it in US dollars and keeps it in a cache), `billingPeriod` and `usageLimit`. A `softLimit` of 0 is not set. Then `usage`, with `includeDeleted: true` as the Railway CLI does, gives the totals of each `UsageKind`.

### Incident banner

- An incident is open when its status is not `RESOLVED`. `PlatformIncident.link` opens only an HTTPS page on railway.com, or else `https://status.railway.com`.
- `IncidentCheck.isDue` permits one request in 5 minutes. A failed check keeps the last answer and shows no error. VoiceOver says each incident one time.
- Topway does not use the JSON of the status page, because it is about 570 KB for each request and has no schema.

## Confirmations

Each action that changes data has a `HarmLevel`. [AGENTS.md](AGENTS.md#confirmations) lists the levels and the actions. A production environment shows a red label in the dialog.

To ask for a confirmation, make a `ConfirmationRequest` and call `appState.confirm(_:in:)` with the window of the view (`@Environment(\.windowKind)`). `MainView` and `TopwayWindow` each show `GlassConfirmationDialog` above all screens, with `destructiveConfirmation(...)` and `appState.pendingConfirmation(in:)`. Thus the dialog shows only in the window where the user acted. While a dialog runs its action, a request from the other window shows an error and no dialog. Do not use `alert` or `confirmationDialog`, because they close the menu bar window. Return confirms only an action that is not destructive.

The Settings window is a separate window, so **Sign out…** asks for its confirmation in the Settings form.

## Distribution

Topway has two builds of the same sources. Both use the bundle ID `com.pulgueta.topway`, the team 7QNFW3929Z and the same sign-in.

| | Mac App Store | Direct |
|---|---|---|
| Target and scheme | `topway` | `topway-direct` |
| Sources | `topway/` | `topway/` and `topway-direct/` |
| Product | `topway.app` | `topway-direct.app`. The DMG has it as `Topway.app`. |
| Signature | Apple Distribution | Developer ID Application, notarized |
| Info.plist and entitlements | `topway/Info.plist`, `topway/topway.entitlements` | `topway-direct/Info.plist`, `topway-direct/topway-direct.entitlements` |
| Updates | The App Store | Sparkle 2.10.1, from `https://topway.pulgueta.com/appcast.xml` |
| Widget | `topway-widget.appex` | `topway-widget.appex` |

The App Store build must have no update code of its own (App Review Guideline 2.4.5). Xcode links a Swift package product to a target, not to a build configuration. Thus a second target keeps Sparkle out of the App Store product, with no custom script phase. [`scripts/check-app-store-build.sh`](scripts/check-app-store-build.sh) makes sure of this on the archive, and CI runs it.

### Code of the direct build

Only the direct target compiles `topway-direct/`, and only it defines `DIRECT_DISTRIBUTION`.

| File | What it does |
|---|---|
| `AppUpdater` | Starts the Sparkle updater (`SPUStandardUpdaterController`), gives its state to SwiftUI, and puts Topway in the Dock while an update shows. |
| `UpdatesSettingsSection` | The Updates section in Settings: **Check for updates automatically** and **Check for updates…**. |

Two shared files use `#if DIRECT_DISTRIBUTION`: `TopwayApp` makes the `AppUpdater` and gives it to the Settings scene, and `SettingsView` shows `UpdatesSettingsSection`.

### How the updater starts

1. `TopwayApp` keeps the `AppUpdater` in a `@State`, so the updater starts at launch. Sparkle then checks on its schedule, also while the Settings window is closed.
2. `AppUpdater.init` reads `SUPublicEDKey`, which the build fills from `SPARKLE_PUBLIC_ED_KEY`. With no valid key, Sparkle shows an error at each launch, so for an empty or not expanded value (`hasPublicKey(infoValue:)`), `AppUpdater` does not start it. `isAvailable` is then `false`, and the Updates controls are off.
3. With a key, `SPUStandardUpdaterController` starts the updater. At the second launch, Sparkle asks the user if it can check automatically. Each check reads `SUFeedURL`.
4. `AppUpdater` follows `canCheckForUpdates` and `automaticallyChecksForUpdates` with KVO. It sends a value to Sparkle only when it is different, so Sparkle gets only the changes of the user.

### Gentle reminders

Topway has no Dock icon (`LSUIElement`), so a scheduled update window can show behind other windows. `AppUpdater` supports the [gentle reminders](https://sparkle-project.org/documentation/gentle-reminders/) of Sparkle:

- While an update shows, the activation policy is `.regular`, so Topway is in the Dock and in the app switcher. The user can find the update window again.
- For a check that the user did not start, the Dock icon shows the badge "1". The badge goes away when the user looks at the update.
- When the update session ends, the policy goes back to `.accessory`.
- **Check for updates…** activates Topway first, so the update window shows above other apps.

### Release pipeline

1. A version tag such as `v0.2` starts [`.github/workflows/release-direct.yml`](.github/workflows/release-direct.yml).
2. [`scripts/release-direct.sh`](scripts/release-direct.sh) archives `topway-direct`, exports it with Developer ID, examines the app and its widget, notarizes and staples `Topway.app`, makes `Topway-VERSION.dmg`, signs and notarizes the DMG, and adds the DMG to the appcast with the private EdDSA key.
3. The workflow puts the DMG in a GitHub release, then opens a pull request for the appcast.
4. The owner merges the pull request and deploys the website.

[docs/direct-distribution.md](docs/direct-distribution.md) tells the owner how to set up the certificates, the keys and the secrets, and how to make a release.

## Add a feature

1. Add the request to `RailwayDataSource` and `RailwayClient`. Write tests with `StubServer` first.
2. Add new response types to `API/Responses`, and new public models to `Models`.
3. Add a method on `AppState`. Set `errorMessage` when the action fails.
4. Add the views to a feature folder. Make a new folder if no folder fits. Follow [DESIGN.md](DESIGN.md): use `ScreenLayout`, give each action a text label, and keep glass on the bars.
5. If the action changes data, select a `HarmLevel` and use `appState.confirm`.
