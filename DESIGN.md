# Design

These are the design rules of the Topway menu bar window, the Topway window, the widget and the welcome window. Read them before you change a screen.

## Direction

Topway uses **native SwiftUI controls with text labels**. Liquid Glass comes from the system button styles, and only on the control layer. Topway does not draw custom glass controls.

In a user test, the first design hid actions until the pointer was on a row, or put them in a menu behind an icon. Its icons had no text, and the same arrow meant Refresh, Restart and Redeploy. This direction fixes both problems, for these reasons:

- Apple says to use standard components, because they get Liquid Glass and its accessibility behavior automatically. See [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass).
- Apple says to use custom Liquid Glass effects sparingly and not in the content layer. See [Materials](https://developer.apple.com/design/human-interface-guidelines/materials). Custom glass on rows also costs more to draw in a list, and needs custom work for each accessibility setting.
- A text label says what a button does. An icon alone does not. See [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons).
- The system draws standard controls fast, and they need no hover state in each row.

## Window

- The window is a `MenuBarExtra` with the `.window` style. The Human Interface Guidelines prefer a menu for a menu bar extra, but Topway edits variables, shows live logs and asks the user to type a name, so a menu cannot hold it. See [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar#Menu-bar-extras) and [MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra).
- The size is fixed at **360 × 480 points** (`Layout.windowWidth`, `Layout.windowHeight`). Text labels need the width, and a fixed size keeps the window stable when the content changes.
- Settings is the native `Settings` scene, in its own window.
- The Topway window is a standard window with a sidebar, for more space. The menu bar window stays the quick view. See [Topway window](#topway-window).

## Layout

Each screen has the same parts, from top to bottom. `ScreenLayout` puts them together.

| Part | Contents | Component |
|---|---|---|
| Incident banner | Shows on all screens while Railway reports an open incident. The user can hide it. | `IncidentBanner` |
| Top bar | A back button with the name of the earlier screen, the title, and at most one control. | `ScreenHeader`, `ProjectsHeader` |
| Context | What the content belongs to: the project, the environment, the tabs. | `ServiceContextBar` |
| Content | A list, a form, or one state: loading, empty or error. | See [States](#states). |
| Error message | The error of a failed action. The content stays visible. | `ErrorBanner` |
| Bottom bar | A short status on the leading side, and the actions of the screen on the trailing side. | `ActionBar` |

The bars are the control layer. The content is the content layer.

## Navigation

There is no `NavigationStack`. `MainView` and `ServiceView` each hold an enum of screens.

```text
Projects (start screen with no sign-in; workspace list after a sign-in with several workspaces)
├── Usage
├── Add service
├── Environments
│   └── New environment
├── Service links
└── Service: tabs Variables | Deployments | Metrics
    ├── Add variable / Edit variable
    ├── Settings
    ├── Domains
    │   └── Add custom domain
    ├── Logs: tabs Build | Deploy
    ├── Diagnosis (Explain this failure)
    └── Ask Railway
```

- Variables, Deployments and Metrics are tabs of one service screen. A tab must not be in a menu.
- The back button shows where it goes, for example **Projects**.
- Escape goes back one step. In a dialog, Escape cancels.
- The service screen keeps the selected tab when the user comes back from the editor or the logs.

## Action rules

1. Each action has a text label. Do not show an action only on hover or only on keyboard focus.
2. Only two icon-only buttons are permitted: back and close. They must have an accessibility label and a `.help` text. At this time, only the close button of `ErrorBanner` has no text. `ErrorBanner` hides it while it shows **Sign in again**, so the user cannot close that message.
3. Put the actions of a screen in the bottom bar. At most one is prominent (`.glassProminent`): the action that the user does most.
4. Put the actions of a row in the row, as small bordered buttons.
5. Use a menu only for the rare actions of one item, with the text label **Manage**. The primary action is also visible outside the menu. See [Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons).
   - Project: Add service, Environments, Service links, Mute alerts and Delete project.
   - Service: Settings, Domains, Redeploy, Ask Railway and Delete service.
   - Deployment: Roll back, Cancel deployment and Remove deployment, only the actions that the deployment permits.
6. Put a destructive action last, after a divider. Its text is red, and its label ends with "…" when a confirmation follows. A menu item gets red text from `role: .destructive`. A bordered button also needs `.foregroundStyle(.red)`, because on macOS the role alone does not change its color.
7. Each action that changes data goes through `appState.confirm`, and `GlassConfirmationDialog` shows in the window where the user acted. Do not use `alert`, `confirmationDialog` or a sheet, because they close the menu bar window.
8. In a dialog, Return confirms only an action that is not destructive.
9. When the action of a dialog has the word "Cancel", change the label of the other button (`cancelTitle`), for example **Keep deployment** and **Cancel deployment**.

## Components

All shared components are in `topway/Shared`.

| Component | Use |
|---|---|
| `Layout` | Sizes and spaces. Do not write these numbers in a view. |
| `ScreenLayout` | Top bar, content and bottom bar of each screen. |
| `ScreenHeader` | Top bar of a screen below the projects list. |
| `ActionBar` | Bottom bar with a status and actions. |
| `RowButtonStyle` | A full-width row that the user selects, such as a service. |
| `CopyButton` | Copies, then shows "Copied" for 2 seconds. |
| `LoadingStateView` | The first load of a screen. |
| `ErrorStateView`, `RecoveryButton` | A failed load, with the actions of `RecoveryRules`. |
| `ErrorBanner` | A failed action. |
| `GlassConfirmationDialog` | A confirmation, through `destructiveConfirmation(...)`. |

Use these system controls directly: `Button`, `Menu`, `Picker`, `Toggle`, `TextField`, `ContentUnavailableView` for an empty state, and `Form` in Settings. A `Picker` is segmented for 2 or 3 tabs, a menu for a list of environments or time ranges, and a radio group for a short list of options in a form.

## Liquid Glass

- Glass is only on the control layer: the buttons of the top bar and the bottom bar ([`.buttonStyle(.glass)`](https://developer.apple.com/documentation/swiftui/glassbuttonstyle), `.glassProminent`), the **Follow new lines** button on the logs, the bottom bar of the welcome window, and the card of the confirmation dialog ([`glassEffect`](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:))).
- Never put glass on a list row, on a form field or on a panel of content.
- Put the glass buttons of one bar in one `GlassEffectContainer`, so the system draws them in one pass. See [GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer).
- Do not put glass on glass. The buttons in the dialog card use `.bordered` and `.borderedProminent`.
- With Reduce Transparency, the dialog card is opaque. The system changes the glass of its own button styles.
- The bars are above and below the content, not on it (`ScreenLayout` is a `VStack`). The content is clipped between the bars, so no row can scroll under a bar and show through its text. Do not use `safeAreaBar` or `safeAreaInset` for a bar: a scroll view then goes under the bar, and on macOS the rows show through it.
- For the rules of the effect, see [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views).

## Type, color and space

- Use the system text styles: `.headline` for a screen title, `.body` for a row title, `.callout` for context and messages, `.subheadline` for a status or a date. Use a monospaced design for variable names, variable values and log lines.
- Use `.fontWeight(.medium)` only for the main text of a row.
- Use `.title` with the semibold weight only for the one number that a screen is about, such as the cost on the usage screen.
- Use the hierarchical styles `.secondary` and `.tertiary` for less important text and icons. Do not set an opacity on text.
- Color has a meaning: orange for warnings; red for errors and destructive actions; green, yellow, red, purple and gray for the deployment status; the accent color for the prominent button.
- A color is never the only sign. A text or a symbol is always with it.
- Do not put orange text on a tint, and do not put white text on a system color. The system colors change with Increase Contrast, and such text is then hard to read. Color the symbol, or use red text with a symbol.
- Icons in rows are monochrome.
- A chart (`MetricCard`, Swift Charts) is content: no glass, no axis, and one series in the tint color. The values that matter are text next to the chart, so the chart is never the only way to read a value. The chart height is `Layout.chartHeight`.
- Use the constants of `Layout` for padding and spacing.

## Motion

- There is one animation: `Animation.screenChange` (ease in and out, 0.2 seconds). It is for a change of screen, a project that opens or closes, and the dialog.
- A screen one level down moves in from the trailing edge. With Reduce Motion, it only fades (`AnyTransition.screen(reduceMotion:)`).
- Each custom animation and transition reads `accessibilityReduceMotion`. With Reduce Motion, a project opens and closes with no animation, and the dialog only fades.
- The incident banner shows and hides with no animation.
- No animation on hover, and no animation that repeats. The only timer is the 2 seconds of `CopyButton`.

## States

| State | Content |
|---|---|
| First load | `LoadingStateView` with a text, for example "Loading projects…". |
| Reload | The list stays. The Refresh button is not available until the load ends. |
| Empty | `ContentUnavailableView` that says what is missing and which button adds it. |
| Load failed | `ErrorStateView`. The title says what did not load. The buttons come from `RecoveryRules`. |
| Action failed | `ErrorBanner` above the bottom bar. |

When Railway does not accept the token, `ErrorStateView` shows only **Sign in again**, and no retry. **Sign out…** in Settings shows the start screen again.

## Copy

- Write in ASD-STE100 Simplified Technical English: short sentences, active voice, one instruction in each sentence.
- A button label starts with a verb and names the object: **Add variable**, **View logs**, **Sign in with Railway**.
- Use sentence-style capitalization for buttons, titles and messages. Use title-style capitalization for the section headers in Settings.
- A message says what occurred and what the user can do.
- A `.help` text says what the control does in one sentence.

## Accessibility and keyboard

- Each control has a text label, so VoiceOver and Voice Control can use it. A row is a container with the name of its item. A button that shows in each row names its item in the accessibility label, for example "Copy value of DATABASE_URL".
- When the accessibility label has more words than the visible text, add `accessibilityInputLabels` with the visible text first, so Voice Control accepts the text that the user sees.
- Post an `AccessibilityNotification.Announcement` for a result that shows away from the control. `ErrorBanner`, `ErrorStateView` and `CopyButton` do this.
- The dialog hides the content behind it from assistive technologies, and moves the VoiceOver focus into the card.
- Symbols that only decorate are hidden from VoiceOver. A hidden value reads as "Hidden value".
- The system controls support Full Keyboard Access, Increase Contrast and Reduce Transparency.
- Escape goes back. Return adds a service from its text field. Command-Return saves a variable or the service settings, and sends a message in **Ask Railway**. Command-R refreshes the projects. Command-0 opens the Topway window.
- [docs/accessibility.md](docs/accessibility.md) has the evaluation for the App Store labels and the manual checks. Do the evaluation again when you change a screen.

## Performance

- Lists use `ScrollView` with `LazyVStack`.
- No glass effect in a row. A screen has at most 6 glass shapes.
- A row has no hover state for its actions. Only `RowButtonStyle` keeps a hover flag, in the row that the pointer is on.
- A reload keeps the list on the screen. Only the first load shows a progress indicator.
- Views read only the `AppState` properties that they show, so a change updates only those views.

These are accepted tradeoffs:

- The content does not scroll under the bars, so the window has no scroll edge effect. A row stops at the edge of a bar. With `safeAreaBar`, the rows showed through the bar text after a change of screen.
- `Deployment.formattedDate` makes date formatters on each call. The deployments list is short, so this stays.
- Rows are tall, because their actions are always visible. The window height of 480 points keeps enough rows visible.

## Screens

| Screen | Contents |
|---|---|
| Start | **Sign in with Railway** (prominent). After a failed sign-in, the message shows in red with a symbol, and **Try again** is the prominent button. In a build with no OAuth client ID, **Sign in with Railway** is not available. The text says why, and the link **Read the build guide** opens [docs/own-your-build.md](docs/own-your-build.md) on GitHub. |
| Workspace list | After a sign-in with several shared workspaces: **Choose a workspace** and one row for each workspace. With no shared workspace: a message and **Sign in again**. |
| Projects | Top bar: **Refresh** and **Settings**. Each project: a **Manage** menu and an **Add service** row. Bottom bar: the link **Open window** (only after a sign-in), **New project** and **Quit Topway**. |
| Usage | Opens from **Usage and cost**, the first row of the projects list. Shows the cost that Railway gives, the billing period, the limits and the use of each resource. Bottom bar: **Refresh**. |
| Environments | Opens from the project **Manage** menu. Each row: **Delete…**. Bottom bar: **New environment**, which opens a form with **Name** and **Copy from**. |
| Service links | The services of one environment, each with **Uses** and **Used by** lines and the variable names. A missing target shows **Service not found** with a triangle. It is a list, not a drawing, because a list stays readable for 2 to 15 services and VoiceOver reads each link as a sentence. Top: an **Environment** menu. Bottom bar: **Refresh**. |
| Add service | A segmented control for the source: GitHub repository, Docker image or Database. A database shows a radio group of the four databases, and the environment. Bottom bar: **Cancel**, and **Add service** or **Add database**. |
| Service | The tabs **Variables**, **Deployments** and **Metrics**. A **Manage** menu for Settings, Domains, Redeploy and Delete service. |
| Service settings | A form with the name, the source as text, and one field for each setting of the environment. Bottom bar: **Save changes**, available only after a change. |
| Variables | Each row: **Show**, **Copy** and **Edit**. Below a value with references, each target shows with its status as text and a symbol. The targets are names, so they show also while the value is hidden. Bottom bar: **Copy all** and **Add variable**. |
| Edit variable | Below the value: an **Insert reference** menu (a service, then a variable) and, after `${{`, **Suggestions** as small bordered buttons. They are in the content, not in a bar, because they change the value. Bottom bar: **Delete variable…**, **Cancel** and **Save changes**. |
| Domains | Each row: the kind, the status as text with a symbol, **Copy** and **Delete…**. A custom domain also shows its DNS records, each with **Copy value**. Bottom bar: **Add Railway domain** and **Add custom domain**. |
| Deployments | Each row: **View logs**, **Open URL**, **Restart** and a **Manage** menu. A failed or crashed deployment also has **Explain this failure**, on its own line because the row has no space for a fifth button. Bottom bar: **Refresh** and **Redeploy**. |
| Diagnosis | Opens from **Explain this failure**. Back button: **Deployments**. Below the top bar: the service, the status and the date. The content is the diagnosis of Railway, or **No diagnosis yet**. Bottom bar: **View logs** and **Refresh**. See [Railway AI](#railway-ai). |
| Ask Railway | Opens from the service **Manage** menu. Back button: the service name. See [Railway AI](#railway-ai). |
| Metrics | One chart for each metric, with the latest and the highest value as text. Bottom bar: a **Time range** menu and **Refresh**. |
| Logs | Back button: **Deployments**. Bottom bar: the connection state and **Copy logs**. |
| Settings | The **Account** section has the name and email of the signed-in user, a **Workspace** picker, and **Sign out…** with a confirmation in the same window. The **Railway AI** section has **Use Railway AI**, and its footer says what goes to Railway. All settings apply at once. |

## Railway AI

**Explain this failure** and **Ask Railway** use the Railway MCP server. They are in the service screen, so they are in the menu bar window and in the Topway window. [ARCHITECTURE.md](ARCHITECTURE.md#railway-ai) has the client, and [PRIVACY.md](PRIVACY.md#railway-ai) has the data.

### Consent

- Railway AI is off until the user agrees. Until then, each Railway AI screen shows `AIConsentView` as its content, and **Turn on Railway AI** (prominent) in its bottom bar. It is not a sheet, because a sheet closes the menu bar window.
- The consent text says what Topway sends (the question, and the IDs of the project, environment, service and deployment), that only Railway gets it, under the Railway terms, that Topway collects no data, that **Ask Railway** can change Railway resources, and that Railway charges for each request to its agent, with the link **Railway Agent pricing**. It ends with where to turn it off and the link **Read the Railway privacy policy**.
- **Settings > Railway AI** has **Use Railway AI** and the link **Railway Agent pricing**, with the same facts in the footer.

### Diagnosis

- The screen asks Railway when it opens. The first load shows "Asking Railway…".
- The text of Railway shows with its inline Markdown, and the user can select it. Below it: "Railway AI wrote this text. Check it before you change your project." The bottom bar status is "From Railway AI".
- With no diagnosis: **No diagnosis yet**, "Railway has no diagnosis for this deployment yet. View the logs to find the cause, or try again later.", and the text of Railway when it sent one.
- A failed request shows `ErrorStateView` with **The diagnosis did not load**. A rejected token shows **Sign in again**, as on other screens.
- When an error comes while the diagnosis shows, for example a rejected token from a request of the other window, the diagnosis stays, and `ErrorBanner` shows the error. With a rejected token, the banner has **Sign in again**, and **Refresh** is hidden.

### Ask Railway

- Below the top bar: the project and the environment, and a note that stays: "Railway's agent can change your project. It acts as you. Railway charges for each request." with an orange warning symbol.
- Before the first message of each conversation, `GlassConfirmationDialog` (medium harm) asks **Send to Railway's agent?**: "Railway's agent can change your project. It can add or remove services, change variables, deploy and open pull requests. It acts as you. Railway charges for each request to its agent. The cost depends on the AI model." The dialog names the environment, with the red production label. Topway does not try to block a change.
- The message field is above the bottom bar: "Ask a question or describe a task". Command-Return sends. Bottom bar: **New conversation** and **Send** (prominent). While the agent works, **Send** changes to **Stop waiting**, the field is off, and the list ends with a progress indicator and "Railway's agent is working. An answer can take up to 4 minutes." While the token is rejected, **Send** is off, and the banner offers **Sign in again**.
- Each entry starts with **You** or **Railway's agent**. A tool error starts with "Railway's agent did not complete the task", with an orange warning symbol. A failed request, for example with no connection, starts with "No answer from Railway's agent", with the error and a red warning symbol. The conversation keeps it. After **Stop waiting**, a note says "You stopped waiting. Railway's agent can continue the task on Railway."
- With no messages, the content is a `ContentUnavailableView`: **Ask about** and the service name.
- The request continues when the screen or the window closes. A follow-up continues the same Railway thread. **New conversation** starts a new thread, and the warning shows again.

### Accessibility of Railway AI

- **Explain this failure** reads "Explain this failure" and the status and date of the deployment. Voice Control accepts "Explain this failure".
- VoiceOver says "Railway sent the diagnosis." or "Railway has no diagnosis for this deployment yet." when the result shows, and "Railway's agent answered." for each answer, "Railway's agent did not complete the task." for a tool error, or "No answer from Railway's agent." and the error for a failed request, only while the window is active. A result that comes while the window is closed is said one time, when the window opens.
- Each entry is one VoiceOver item: who wrote it, then the text.

## Topway window

The Topway window (`topway/App/Window`) shows the projects with more space than the menu bar window. The menu bar window stays the quick view, and both windows show the same data.

- **Open window** in the bottom bar of the projects screen, or Command-0, opens the window or brings it to the front. The bar has no space for a third glass button, so **Open window** is a link on the leading side, in place of the project count. It shows only after a sign-in, so the start screen and its copy in the welcome window do not change.
- The window has a `NavigationSplitView`. The sidebar shows **Usage and cost**, then one section for each project with its services. The detail area shows the screens of the menu bar window: the service with its tabs and its steps (editor, logs, settings, domains), or the usage. These screens have no back button to the projects, because the sidebar selects the item.
- With no selection, the detail area shows **No service selected**. With no projects, it shows **No projects**. Each is a `ContentUnavailableView`.
- With no sign-in, a workspace to choose, a rejected token or a failed first load, the window shows the same start screen, workspace list or error screen as the menu bar window, not an empty sidebar.
- When a reload removes the selected service or its project, the selection clears and the empty state shows.
- The toolbar has **Refresh**, with its text label. The system draws the sidebar, the toolbar and their glass. The screens in the detail area keep their own bars.
- A confirmation shows only in the window where the user acted.
- The size is 900 × 600 points when it opens the first time. The sidebar is at least 200 points wide, and the detail area at least 360 points, the width of the menu bar window, so each screen fits.
- Topway keeps no Dock icon. **Open window** activates Topway, so the window comes to the front. The window is not in the app switcher.
- The project actions (the **Manage** menu, **Add service**, **New project**) stay in the menu bar window.
- Keyboard: the arrow keys move the selection in the sidebar, and Tab goes to the detail area. VoiceOver reads a service row with its project, for example "web, shop".

## Widget

The widget (`topway-widget`) shows the health of the menu bar icon on the desktop or in Notification Center. It has the small and the medium size. It has no buttons: a click opens Topway.

| State | Small | Medium |
|---|---|---|
| Health | The symbol of the menu bar icon, the workspace name, the health (**Healthy**, **In progress** or **Failing**), a detail and the time. | The same on the leading side. On the trailing side, the first 3 failing services, each with its project, then "2 more". With no failing service: "No failing services". |
| No data | **Open Topway** and "Click Topway in the menu bar, then sign in and choose a workspace." A click on the widget does not open a Topway window, so the text tells where Topway is. | The same. |

- The detail has the words of the menu bar icon: "Build or deploy in progress" or "2 services failing". When all is healthy, it gives the number of services, for example "8 services". A service counts one time in each environment, as in the menu bar.
- The time line is "Updated now", "Updated 5 minutes ago" or "Updated yesterday". The text changes by itself.
- Only the symbol has a color: green for healthy, yellow for in progress and red for failing, the colors of the deployment status. The title says the health, so the color is not the only sign. Text uses the primary and the secondary style.
- The background is the system fill of a widget (`.fill.tertiary`), and the symbol is accentable (`widgetAccentable`). Thus the system can draw the widget in the light, dark, tinted and clear styles.
- VoiceOver reads the health, the detail and the time as one item. It reads each failing service with its project. The symbol is hidden.
- The words are in `WidgetSnapshot` (`TopwayCore`), with tests.

## Welcome window

Topway has no Dock icon, so at launch a new user sees nothing. At the first launch, the **Welcome to Topway** window (`topway/App/Welcome`) shows four pages. They tell what Topway does and where the menu bar icon is. The window does not show again.

The window has the style of the App Store screenshots of Topway. On the leading side, a large headline and a message are on a warm stone ground. On the trailing side, a flat stone stage holds a copy of a part of Topway.

| Page | Copy on the stage | Headline | Message |
|---|---|---|---|
| 1 | The projects list with the sample projects | **Welcome to Topway** | What Topway is. It is in the menu bar, not in the Dock. |
| 2 | The menu bar with the Topway icon in each state: **Healthy**, **In progress**, **Failed** | **See the health of your services** | The icon shows the health. Alerts are in Settings. |
| 3 | The Deployments tab of a sample service, with **View logs**, **Restart** and **Manage** in each row | **Work from the menu bar** | Restart, redeploy, variables, live logs. The confirmation and the production label. |
| 4 | The menu bar with the selected Topway icon, and the start screen below the icon | **Find Topway in the menu bar** | Where to click, and **Sign in with Railway**. |

The last page also has the hint for a full menu bar ("If you cannot see the icon…") and the line "Topway collects no data." (see [PRIVACY.md](PRIVACY.md)). They are text on the ground, not a card.

### The copies of the app

- Pages 1 to 3 show bundled images (`WelcomeProjects`, `WelcomeHealth` and `WelcomeDeployments` in `topway/Assets.xcassets`). They show the views of the app with invented data, never the data of a real account. Each image is the stage area inside `stageInset` (384 × 420 points, at 2x), with a light and a dark variant for the color of the stage. The images do not change when the app changes. [AGENTS.md](AGENTS.md#welcome-window) tells how to make them again.
- Page 4 is a copy made with the views of the app (`MenuBarLabel`, `SettingsButton`, `ActionBar`, `ScreenLayout`). It needs no data, it is sharp at each scale, and it changes when the app changes.
- The welcome window does not make an `AppState`, because `AppState.init` changes the Keychain and `UserDefaults`. `ProjectsHeader` and `StartView` read `AppState`, so `FragmentProjectsHeader` and `StartFragment` copy their parts. If you change one of these views, change its copy too.
- The icon states on page 2 are in the image `WelcomeHealth`. When the symbols of `MenuBarLabel` (`Health.symbolName`) change, make the image again.
- A copy is a picture. It does not take clicks (`allowsHitTesting(false)`) or keyboard focus (`focusable(false)`). VoiceOver reads it as one image with a short description (`WelcomePage.pictureDescription`). The element ignores its children, so VoiceOver does not offer the buttons of the copy as actions.
- A copy has the true width of the menu bar window (360 points). The stage cuts it at the bottom edge, and cuts the copy of the menu bar at the trailing edge, as the edge of the screen. Only the copy of the current page is on the stage.

### Controls and keys

- The bottom bar has the page indicator on its own row, so it does not move. Below it are **Skip** (not on the last page), **Back** (not on the first page) and **Continue**. On the last page, **Continue** changes to **Done**. **Skip** and **Done** close the window.
- Return selects **Continue** or **Done**. Escape selects **Skip**. The Left Arrow and Right Arrow keys go to the previous and the next page. The pages take the keyboard focus (`focusable(interactions: .edit)`), so the arrow keys work also when Full Keyboard Access is off.
- **Skip** and **Back** use `.glass`. **Continue** and **Done** use `.glassProminent` with the `ink` tint: a dark button on the light ground, and a light button in the dark appearance. The system gives the label a color that contrasts. The three buttons are in one `GlassEffectContainer`. The copies keep the glass buttons of the app bars, but the welcome window adds no glass to its content.
- VoiceOver: each headline is a header. When the page changes, the VoiceOver focus goes to the new headline. The page indicator reads "Page 2 of 4". The pages that do not show are hidden.
- Motion: the old text moves out and the new text moves in, by 36 points, with `Animation.screenChange`. The copy on the stage fades. With Reduce Motion, the text only fades. The ground and the stage do not move.

### Size and type

The sizes are in `WelcomeLayout`, not in `Layout`.

- The window has no title bar (`.hiddenTitleBar`), so the ground fills it. The user can move the window with a drag on its background (`windowBackgroundDragBehavior`).
- The size is fixed. The content is 780 × 456 points, and macOS keeps the title bar area (32 points) above it, so the window is 780 × 488 points (16:10).
- The text column is 288 points wide, 40 points from the leading edge.
- The stage starts 40 points after the text and 40 points below the top of the window, and goes to the trailing and bottom edges. A 45° cut of 32 points removes its top leading corner. The copy is 28 points inside the stage. The capitals of the headline are level with the top of the copy.
- The headline is the system font at 34 points, semibold, with a tracking of −1 point (about −0.03 em) and a line height of 1.0. It has two lines or fewer. The message uses `.title3`, and the notes use `.body`. The text in the copies has the sizes of the app.

### Colors of the welcome window

The window uses neutral colors only (`WelcomePalette`, made of `WelcomeColor` values). It has no gradient, no shadow at rest, no glow and no glass on its content. The only other colors come from the copies of the app: the system blue and the status colors. The colors follow the appearance:

| Color | Light | Dark | Use |
|---|---|---|---|
| `ground` | `#ECEBE7` | `#1B1A18` | The background of the window. |
| `stage` | `#D5D2CA` | `#2A2926` | The stage. |
| `ink` | `#151513` | `#F1F0EC` | The headline, the dot of the current page, and the tint of **Continue** and **Done**. |
| `text` | `#3A3935` | `#B9B6AE` | The message and the notes. With Increase Contrast, it is `ink`. |
| `dot` | `#7A776F` | `#7A776F` | The dots of the other pages. With Increase Contrast, it is `text`. |

- The copies are dark in the two appearances, as in the screenshots. Their fill is `#202020` with a thin white edge at 16% opacity, as the edge of a dark window. With Increase Contrast, the edge of the page 4 copy is at 50%. The images of pages 1 to 3 keep 16%. On the dark stage, the step to the darker copy and this edge keep the copy apart. There is no shadow.
- All fills are opaque, so Reduce Transparency changes nothing on the content. The system changes the glass of its button styles.

Contrast (WCAG 2.2: text needs 4.5:1, a dot needs 3:1). The values are calculated from the colors, and the preview renders of the four pages give the same colors.

| Pair | Light | Dark |
|---|---|---|
| Headline (`ink`) on `ground` | 15.33:1 | 15.25:1 |
| Message and notes (`text`) on `ground` | 9.69:1 | 8.58:1 |
| Message and notes with Increase Contrast (`ink`) | 15.33:1 | 15.25:1 |
| Label of **Continue** and **Done** on its fill, measured on the renders | 16.92:1 | 17.47:1 |
| Dot of another page (`dot`) on `ground` | 3.75:1 | 3.89:1 |
| The same with Increase Contrast (`text`) | 9.69:1 | 8.58:1 |
| White text of the copies on `#202020` | 16.29:1 | 16.29:1 |
