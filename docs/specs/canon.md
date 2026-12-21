# CivicActions Homesite Canon

Status: Active public technical canon (Live Production)
Audience: Contributors working on the CivicActions homesite rebuild
Last reviewed: 2026-12-04

This document records the public-facing architecture, design-system rules, and component conventions for the homesite rebuild. It is intentionally distilled from project work rather than copied from internal discovery notes.

## Scope and source of truth

- Repository code is authoritative for current behavior.
- This canon records shared standards, rationale, and target behavior.
- Architecture decisions belong in `docs/decisions/`.
- SDC prop and slot contracts belong in each component's `.component.yml` file.
- Rendered component examples belong in the theme-local Storybook and Drupal Canvas.
- Personal plans, handoffs, raw discovery notes, operational URLs, and private design references do not belong in this public repository.

When the docs and code disagree, label the gap as current state or target state, then resolve it through a focused change or ADR. Do not document an aspiration as current behavior.

## Platform architecture

The site uses Drupal 11 and Drupal CMS 2.0 on Pantheon. The production homesite launched live on Pantheon on November 2, 2026, bypassing a separate public beta phase. The production environment operates on Pantheon's standard starter plan, sized appropriately for baseline traffic of approximately 3,000 monthly active users, with scaling reserved for traffic increases.

Drupal provides content management, routing, permissions, and publishing. Drupal Canvas provides visual page composition. The production theme is `web/themes/omnichannel/`, based on Drupal's starter theme and extended with Twig Single Directory Components.

The frontend is server-rendered Twig with component-local CSS. The theme-local Storybook provides isolated previews for component props and variants. Storybook does not replace Canvas verification for Drupal slots, entity registration, or editor behavior.

## Component standards

Each SDC lives under `web/themes/omnichannel/components/<name>/` and normally contains:

- `<name>.component.yml` for the typed prop and slot contract
- `<name>.twig` for semantic markup
- `<name>.css` for component-local styles
- `<name>.stories.js` when an isolated preview adds useful review coverage

Components use the `.ca-<component>` namespace and BEM element/modifier names. Component styles use `@scope (.ca-<component>)` with the established BEM fallback. Bare HTML selectors are not used inside component styles. Global shell selectors in `css/global.css` are a current implementation exception and should be reduced or explicitly documented through separate work.

Twig templates initialize attributes with `attributes|default(create_attribute())`. User-controlled HTML attributes use `|e('html_attr')`. User-supplied URLs must be sanitized at the trusted theme render boundary with `UrlHelper::stripDangerousProtocols()` and `#[TrustedCallback]`; Twig escaping remains defense in depth. Verify callback coverage for each prop before claiming that it is implemented.

Include SDCs by their Drupal plugin ID, such as `omnichannel:case-study-header`, without a leading `@`. The `@namespace/path` syntax is for Twig template namespaces, not SDC plugin IDs.

Canvas requires useful, non-empty defaults and examples for required and structured props. A valid Drupal SDC is not automatically a Canvas-available component. Canvas configuration must be generated through Drupal's component source services rather than hand-maintained opaque identifiers.

The Content SDC (`omnichannel:content`) styles rich-text prose within `@scope (.ca-content)`. All `h2` headings across Content, Section (`.ca-section__title`), and Accordion Container (`.ca-accordion-container__title`) render uniformly at 32px (`var(--size-8, 2rem)` with `line-height: var(--line-height-base, 1.15)`), establishing consistent visual hierarchy above 28px `h3` elements.

### Button and interactive typography standards

All interactive button elements sitewide (including Link Buttons, Hero action links, Primary Page CTA buttons, and standard Drupal Form/Webform submit buttons) standardize on Nunito typography (`var(--font-body)`) and sentence case, rendered as typed, superseding legacy Gatsby uppercase text-transform conventions (`MAHOM-1206`). Geometry is defined in `css/components/button.css`:

- **SDC buttons (`.ca-button`, `.ca-button--primary`, `.ca-button--secondary`):** `border-radius: 4px`, `min-height: 50px`, `12px 24px` padding, and `3px` focus outlines matching the button color (`var(--button-background)` / `var(--button-border)`).
- **Drupal form and Webform buttons (`.button`, `.form-submit`):** Pill borders (`border-radius: 30px`), `min-height: 44px`, and accessible high-contrast focus rings (`3px solid var(--primary-blue)` with offset).

### System messages standards

Drupal system messages render through `templates/misc/status-messages.html.twig` and `messages.css` in the Omnichannel theme, wrapped in `.ca-container[data-drupal-messages]`:

- Layout uses the `.ca-container` max-width constraint (1200px) so messages align flush with the site logo and page content boundaries across viewports (`MAHOM-1207`). Inside already-constrained page layouts, padding resets prevent double gutters.
- Messages support `status`, `warning`, and `error` types using dedicated tinted state backgrounds (`#f2f8f3`, `#fff9eb`, `#fdf2f2`, noted in `messages.css` as non-token shades), a `4px` inline-start accent border, `8px` border radius, accessible text contrast, and SVG status icons aligned with the message headline.

### Card icons and symbol catalog

The Card SDC (`omnichannel:card`) consumes SVG icon symbols from the shared icon catalog (`omnichannel:icon`). The bundled 19-symbol catalog includes utility icons (`check`, `calendar`, `certificate`, `users`, `arrow`, `document`, `star`), service offering icons (`web-cms`, `it-modernization`, `data-services`, `product-design`, `security-compliance`, `workforce-dev`), and benefits icons (`health-benefits`, `401k-program`, `time-off`, `remote-life`, `annual-upgrades`, `family-friendly`). SVG paths in `omnichannel:icon` use `currentColor` so icons inherit the configured color token (`inherit` by default; `omnichannel:card` currently passes `color: 'primary-blue'`).

## Views listings and teaser rendering

The `civicactions_landing_page_views` module owns the Team, Editorial, News, Publications, and Case Study listing Views. Publications represents White Papers through the Editorial taxonomy; it does not require a separate content bundle or teaser component. The Omnichannel theme renders their node teaser view modes through the existing teaser SDCs rather than introducing listing-specific components.

- Bundle-specific `node--<bundle>--teaser.html.twig` templates live under `web/themes/omnichannel/templates/content/` and pass `teaser_props` to the matching SDC.
- `preprocessNode()` builds `teaser_props` only for the `teaser` view mode, guards missing fields and references, checks entity and field view access, and adds access/cache dependencies to Drupal's preprocess bubbleable metadata.
- Managed Media images are converted to structured SDC props at the theme render boundary. Teaser image styles are selected by the Media view display referenced from each node teaser display, not hard-coded in preprocessing; Media, file, and image-style cache dependencies are bubbled with the output.
- Person teaser cards remain unlinked for the MVP. Editorial and Case Study teasers retain their configured canonical links.
- The Views grid preserves Drupal's generated row and column attributes. `css/layout.css` supplies a one-column mobile baseline, configured responsive columns at 768px, and the five-column Team layout at 1200px.
- The Section SDC supports optional intro copy, no vertical padding, and blue/red backgrounds with white foreground content. Its full prop contract remains in `components/section/section.component.yml`.
- The Hero SDC supports an optional `heading_level` prop (`1` or `2`, default `1`), allowing landing pages with multiple Hero instances (such as the Home page Culture callout) to use an `h2` heading tag and prevent duplicate `h1` accessibility violations.
- Full Views pagination uses the legacy Back | Page X of Y | Next pattern centered in the 720px container (`.ca-pager`), delegating button presentation to `omnichannel:link-button` while preserving Drupal core's `.js-pager__items` hook for Views AJAX paging.
- Views exposed filters (`.ca-views-exposed-form`) use token-based flexbox layout, 44px minimum touch targets, uppercase Nunito bold labels, and Link Button submit styling with 3px focus rings. For the MVP launch, taxonomy keyword/topic filters and non-functional quick-link headers are hidden on `/insights/articles` and `/case-studies`, and the Team listing defaults to current members without an exposed internal/external filter. The exposed form styles remain available for post-MVP topic feeds (MAHOM-1205).
- The Case Studies listing (`.view-ca-case-studies`) adheres strictly to standard container bounds (`.ca-container`) across all viewports without negative margins, keeping grid teasers flush and aligned with the header and exposed filter content above.
- Case Study, Person, and Editorial teaser SDCs default their title to an `h2` and expose a configurable `heading_level` prop (`2`–`6`) for layouts that need a different semantic level. Teaser title styling stays on component classes, so changing the heading tag preserves its visual typography. On listings such as `/case-studies`, teaser titles follow the page `h1` without skipping a heading level.
- Case Study Teaser link text is limited to the title for a concise accessible name. A pseudo-element on the link covers the card, while image alt text, client, and summary remain outside the link.

The current local listing routes are `/team`, `/news`, `/publications`, `/case-studies`, and `/insights/articles`; `/blog` is not the configured local Articles route. On Live, these routes resolve to Canvas Page entities created by editorial authors, which override naked Views page routes. Placing the matching Views blocks (`ca_*_block_1`) and an authored H1 `page-title` component within these Canvas pages is the active architecture (demonstrated on `/team` with `ca_team-block-1`). Separate landing pages for Articles, Insights, Highlights, and News were delivered via Canvas page composition under MAHOM-1201 (`Launch` in Jira).

### Sitewide footer architecture

The site footer (`omnichannel:site-footer`) maps six dedicated regions in `omnichannel.info.yml` (`footer_branding`, `footer_about`, `footer_contact`, `footer_menu`, `footer_social`, and `footer_bottom`) directly to its grid areas so all public footer copy and links are editable on Live without code changes or configuration drift (`MAOMD-1237`):

- **About and Contact:** Editable `basic` content blocks (`block_content`, `field_body` using `content_format`) seeded idempotently with deterministic UUIDs in `civicactions_landing_page_views.deploy.php` (`Footer: About` and `Footer: Contact`). `content_editor` users hold edit-only permissions (`edit any basic block content`, `access block library`, `access contextual links`, and block revision history/revert) without create/delete access. Administrators should avoid renaming a reusable content block's admin description (`info`) or adding new reusable blocks directly on Live, because Drupal Canvas auto-generates `canvas.component.block.block_content.<uuid>` config entities tied to the block UUID and admin label.
- **Navigation and utility links:** Managed through Drupal menus (`system.menu.footer` in `footer_menu` and `system.menu.footer-utility` rendered via `templates/navigation/menu--footer-utility.html.twig` in `footer_bottom`, merged in `MAHOM-1208` / PR #110).
- **Social links:** Managed through the `footer-social` Drupal menu (`system.menu.footer-social` in `footer_social`), rendered via `templates/navigation/menu--footer-social.html.twig` into `omnichannel:social-links` in menu weight order using each menu item's title as its accessible label. `omnichannel:social-links` accepts optional platform URLs (hiding omitted icons) and sanitizes all URLs via `OmnichannelHooks::sanitizeComponentUrls()`.

The legacy `/feedback/` URL has been retired (unused since 2021) and is 301 redirected to `/contact/`. It is removed from the footer utility menu.

## Frontend form rendering standards

Form styling in `web/themes/omnichannel/css/components/form.css`, `button.css`, and `textarea.css` applies CivicActions brand tokens sitewide across standard Drupal Form API and Webform outputs (`.ca-form`):

- **Single-line inputs:** `.form-text`, `.form-email`, `.form-tel`, `.form-url`, `.form-number`, `.form-password`, `.form-search`, and `.form-date` use pill-shaped borders (`border-radius: 28px`), `var(--gray-05, #f0f0f0)` background, `2px solid var(--gray-30, #adadad)` border, and `16px 20px` padding. Focus states switch to `var(--white, #fff)` background with a `var(--primary-red, #d83933)` border and `3px` red focus ring (`rgb(216, 57, 51, 0.15)`).
- **Textarea:** `.form-textarea` uses rounded corners (`border-radius: 20px`), `min-height: 180px`, vertical resize, and identical focus ring treatment.
- **Selects:** `.form-select` uses matching pill borders (`border-radius: 28px`), `var(--gray-05)` background, a custom SVG dropdown chevron, and 44px+ touch targets.
- **Buttons:** `.button`, `.button--primary`, and `.form-submit` use pill geometry (`border-radius: 30px`), `var(--primary-red)` background, `14px 28px` padding, Nunito bold typography, a `-1px` hover lift, and accessible `3px` focus rings (`var(--primary-blue)`).
- **Labels & required markers:** Labels render in Nunito 18px (`1.125rem`) bold (`var(--primary-blue, #162e51)`). Required fields append a red asterisk icon (`.form-required::after`).
- **Validation & error states:** Fields with errors switch to a red border (`var(--primary-red)`) with an inline error message (`.form-item--error-message`) displaying the error icon.
- **Contact form layout (`.webform-submission-contact-form`, `.ca-form--contact`):** Form container is capped at `955px` centered width. At tablet/desktop (`min-width: 768px`), fields render in a 2-column grid (`column-gap: var(--size-12, 3rem)`, `row-gap: var(--size-8, 2rem)`) with Name and Subject/Organization in Row 1, full-width Email and Message in Rows 2 and 3, and a right-aligned pill submit button in Row 4. Submissions route through Drupal Webform handlers to configured recipient addresses.
- **DITAP form (`.webform-submission-ditap-rfi-form`):** The DITAP Request for Information form is configured via Webform (`config/webform.webform.ditap_rfi.yml`) and styled using the same base form primitives and button components.

## Full node rendering standards

Full node detail displays (`editorial`, `case_study`, `page`) render standard node templates wrapped by `page.html.twig`.

- **Reading width:** Long-form prose and editorial content (`page`, `editorial`) use the 720px narrow container (`.ca-container.ca-container--narrow`).
- **Entity view display sanitization:** Full node displays must hide internal administrative taxonomies (`field_funnel_stage`, `field_content_job`, `schema_audience`, `field_tools`, `field_expertise`) and raw field labels ("Description", "Featured Image", "Article body").
- **Case Study node theming:** Tracked in MAHOM-1162. Dedicated 1:1 Gatsby parity was declined under MAHOM-1186; clean node theming matching the Omnichannel design tokens is the target standard.
- **Person nodes:** Person teaser cards remain unlinked on `/team` for MVP. Individual staff detail nodes are deferred post-MVP.

### Basic page detail rendering

[node--page--full.html.twig](../../web/themes/omnichannel/templates/content/node--page--full.html.twig) passes `page_hero_summary` to the Hero SDC. For basic pages in `full` view mode, `preprocessNode()` extracts the plain-text `schema_short_description` value using the shared field-access helper and bubbles its access cache metadata without replacing existing cache metadata. The field render array is excluded from the remaining content so its label and block wrappers do not appear inside the hero summary paragraph or duplicate the description.

### Case study detail rendering

[node--case-study--full.html.twig](../../web/themes/omnichannel/templates/content/node--case-study--full.html.twig) extends the shared node template. In full view mode it renders the header (title, client, description), hero media, proof points, article body, expertise and tools, key outcomes, and team members in that order. Display-enabled fields that are not mapped to a prop, such as keywords, are not rendered; non-full view modes retain the parent markup unless a more specific template applies. Inline links within card containers with tinted backgrounds, such as Outcome Cards (`.ca-outcome-card` using `var(--gray-05, #f0f0f0)`), must maintain a minimum 4.5:1 contrast ratio against the background. Using `var(--sec-red, #8b0a03)` satisfies this requirement (8.6:1), whereas the standard `--link-internal` (#d83933) falls short at 4.05:1.

The "Key outcomes" and "Meet the team" bands are shown only when their respective rendered fields contain non-whitespace text after stripping tags. The template renders each field once and reuses that output, so render-array metadata, empty wrappers, and Twig debug comments do not create an empty section.

For case-study nodes in `full` view mode, `preprocessNode()` exposes `case_study_props` through `buildCaseStudyFullProps()`, separately from teaser props. The full-page template consumes `title`, `client`, `description`, `hero_image`, `body`, `expertise`, `tools`, `team_members`, `outcomes`, and `proofpoints_component_props`. The builder reuses the prepared label and field render arrays instead of extracting raw values. The `body` prop maps to `field_body`; `schema_article_body` is hidden in the full display. The Proofpoints SDC is the exception to render-array reuse: `buildProofpointsProps()` maps the first three accessible `field_proof_points` paragraphs (`field_value` to `stat_N`, filtered and tag-stripped `field_description` to `label_N`) into `proofpoints_component_props`, skips incomplete pairs, and applies access and cache dependencies to the preprocess variables. The `field_proof_points` field is hidden in the full display so it is not rendered twice. The template renders `field_outcomes` through its Drupal field output; each Outcomes paragraph renders as an Outcome Card SDC through the default paragraph template `paragraph--outcomes.html.twig`. The Key outcomes section band, heading, and card grid from the legacy page are not implemented yet, and a dedicated paragraph view mode is a planned post-MVP change in [component-migration.md](../plans/component-migration.md). Team members render in a "Meet the team" band after the outcomes: the `field_team_members` full display uses the Person `teaser` view mode, so each person renders through the existing Person Teaser SDC, unlinked for the MVP.

The default case-study display renders hero media as an entity and hides the teaser-only image. The hero media renders immediately after the case-study header in its own `ca-container`, using the global wide layout and responsive gutters rather than the header's narrow width. The `omnichannel/case-study` library sizes the rendered image to the container while preserving its aspect ratio. It is attached only in the full-view branch of the case-study node template; case-study detail CSS is not loaded globally or by teaser templates. Field render arrays retain Drupal formatters, access checks, translations, and cache metadata. Statistics, challenges, and outcomes depend on authored article-body paragraphs rather than hard-coded legacy content. This is field mapping, not full visual parity: legacy columns, team cards, related case studies, and the closing call to action are not implemented by this node template.

### 404 error page rendering

`config/system.site.yml` routes `page.404` to an editable Canvas Page at `/not-found` (seeded idempotently in `civicactions_landing_page_views.deploy.php` using `omnichannel:section`, `omnichannel:page-title`, `omnichannel:media`, `omnichannel:content`, and `omnichannel:primary-page-cta`, configured with `robots: noindex, nofollow` and excluded from `simple_sitemap`). `OmnichannelHooks::themeSuggestionsPageAlter()` strips Drupal core's `page__404` suggestion when a custom 404 route renders so the Canvas Page outputs full-width through `page.html.twig` while preserving HTTP 404 status, and `OmnichannelHooks::elementInfoAlter()` adds the `exception_status_code` cache context to `top_bar` so 404 subrequests do not hide top-bar edit actions on `/not-found`.

[page--404.html.twig](../../web/themes/omnichannel/templates/layout/page--404.html.twig) remains registered for the `system.404` fallback route (if `/not-found` is ever unavailable) and powers isolated Storybook review via the `NotFound` story in `page-fixtures.stories.js`.

## Design tokens and visual language

The current theme exposes brand and layout values as CSS custom properties in [web/themes/omnichannel/css/global.css](../../web/themes/omnichannel/css/global.css). Component CSS uses these properties instead of hand-coded values wherever a token matches exactly, written as `var(--token, fallback)`. A value with no matching token may be hard-coded; do not round it to a nearby token without recording the difference. For the complete token inventory, see [design-tokens.md](design-tokens.md). These values are the implementation surface today:

- Primary red: `#D83933`
- Primary blue: `#162E51`
- Light blue: `#73B3E7`
- Warm gold: `#FA9441`
- Warm light gold: `#FFBC78`
- Heading family: Merriweather
- Body family: Nunito
- Base line height: `1.15`
- Spacing values based on a 4px scale
- Wide content container: approximately `1200px`
- Narrow editorial content: approximately `720px`
- Card elevation token: `--shadow-card`

The theme currently has global typography and link rules in `css/global.css`. Those rules are part of the page shell, not evidence that component CSS may use bare selectors.

If the project adopts machine-readable tokens, use the Design Tokens Community Group 2025.10 format. Do not add a second hand-maintained token inventory until the project has a validated generation or drift-check path. When that path exists, use typed groups, descriptions, semantic aliases, and deprecation metadata, then generate or validate CSS custom properties from the structured source.

## Layout and responsive behavior

The shared page shell uses full-width bands with constrained inner content. The primary layout models are:

- Mobile: 375px and 480px review widths
- Tablet: 768px
- Desktop: 1024px
- Wide desktop: 1200px and 1440px
- Standard content container: approximately 1200px
- Editorial reading container: approximately 720px

### Page width models

Pages use one of three width models. The page template at [page.html.twig](../../web/themes/omnichannel/templates/layout/page.html.twig) chooses the wrapper around `page.content`.

- **Full-width (unconstrained):** Canvas pages (`canvas_page`) get no page-level container. Each layout Section determines its own width: a full-bleed background band with content constrained inside it.
- **Constrained width:** `.ca-container` with `max-width: var(--container-max-width)` (1200px).
- **Narrow width:** `.ca-container.ca-container--narrow` with `max-width: var(--container-narrow-width)` (720px), for editorial and prose content types such as the Utility page (Privacy, Accessibility Statement, Licensing).

The header sets its own width (`.site-header__inner__container` uses `--container-max-width`) and is not affected by these wrappers. The Hero caps `.ca-hero__inner` at `--container-narrow-width` (`--container-max-width` for the flush variant) independently of the page wrapper.

Responsive behavior must be checked at the project breakpoints and must not introduce horizontal overflow. The legacy mobile navigation drawer and a Drupal content sidebar are separate concerns.

## Accessibility and component documentation

The project baseline is WCAG 2.1 AA, with current WCAG guidance used for review. Semantic HTML, keyboard access, visible focus, readable contrast, meaningful link names, image alternatives, and responsive reflow are component requirements.

Automated Axe or Storybook checks are a baseline, not a complete accessibility review. New interactive components also require keyboard and focus review in a rendered browser surface.

Each component's implementation and preview should make its public contract clear: purpose, props, variants, allowed content, responsive states, accessibility expectations, known limitations, and lifecycle status.

## Canvas verification

Use only the disposable Canvas draft page at `/canvas/editor/canvas_page/1` for editor verification. Confirm Drupal discovery, Canvas eligibility, component-library visibility, pointer drag-and-drop placement, prop editing, responsive output, browser console health, and accessibility behavior. Do not mutate the published Home page as a test fixture.

## Validation

Use the narrowest useful check first, then widen validation according to risk:

```text
ddev drush cr
ddev lint-css
ddev lint-js
cd web/themes/omnichannel && npm run build-storybook
```

Frontend changes also require rendered browser review at relevant mobile and desktop widths. Keep generated Storybook output out of source lint input unless the generated bundle is specifically under review.

## CI/CD Pipeline & Automated Deployment

The homesite rebuild follows a trunk-based deployment model on Pantheon with GitHub Actions. Detailed architecture decisions are recorded in [ADR-0002](../decisions/0002-ci-cd-pipeline.md).

### Pipeline overview

1. **Pull Requests**:
   - Fast static checks run immediately (`pr-static.yml`): Composer validate/audit, PHPStan (level 2), PHPCS (Drupal standards), theme Stylelint & ESLint, Storybook build, dependency review, and CI logic unit tests.
   - Pantheon builds a disposable review environment (`pr-<number>`) and posts a PR comment upon readiness.
   - Environment testing (`pr-review-env.yml`) triggers on this comment, verifies the deployed commit matches the PR head, runs `drush deploy`, health diagnostics, Playwright functional and axe accessibility tests on the curated page list, and visual regression against `dev`.
   - Results roll up into a single required status check: `ci/gate`.
   - PR comment commands (`review-env-commands.yml`) approve visual differences, refresh content, re-run the checks, or rebuild the environment.

2. **Master branch**:
   - Pushes to `master` deploy automatically to Pantheon `dev` (`master-dev.yml`).
   - Runs `drush deploy`, health diagnostics, and Playwright smoke tests against `dev`.
   - Evaluates the automated deploy gate (`auto-deploy-gate.yml`) to check if pending security updates qualify for automatic release.

3. **Deploying to Live**:
   - Code is promoted from `dev` to `test` with live content sync, verified with automated test suites (including live-vs-test visual comparison), and promoted to `live` (`deploy.yml`).
   - **Manual releases**: Triggered via `workflow_dispatch` on `deploy.yml`. Requires deployment approval from any repository developer with write access.
   - **Automated releases**: Security-only updates merge and deploy automatically if all conditions in ADR-0002 pass.

### Status contexts & PR labels

- `ci/gate`: The single required status check on `master`. Derived from `ci/static`, `ci/review-env` and `ci/visual` (`.github/actions/update-gate/gate.mjs`).
- `ci/review-env`: Review environment deploy, health diagnostics, and Playwright functional and accessibility tests.
- `ci/visual`: Visual comparison of the review environment against `dev`. Differences fail it, and so block merging, until someone comments `/approve-visual`.
- `deps:security-verified`: Applied to Dependabot PRs updating only manifest/lock files with patch/minor versions that resolve published security advisories.
- `deps:tooling`: Applied to theme-local development tooling updates in `web/themes/omnichannel`.
- `deps:needs-review`: Applied to version bumps, major updates, or PRs touching non-lock files. Requires human review.
- `/approve-visual [reason]` (PR comment, write access required, the PR's author included): accepts the visual differences for the current code, for example after a theme change, and passes `ci/visual`. Only results for the current head can be approved. The approval carries over to commits that don't change any files (such as `/recreate-review-env` or content refreshes) and is reset by the next code change. It also works when the environment's content is older than `dev`.
- `/refresh-content` (PR comment, write access required): copies `dev`'s database and files to the PR's review environment, then re-runs the review-env checks without a push. This overwrites content entered on the review environment. Dependency bot PRs re-copy automatically when `dev`'s database was replaced after their content was copied; other PRs get a warning in the review comment instead. Review-env also checks that every uploaded file exists on the PR environment, because Pantheon's content copy can silently drop files. If files are missing it re-copies files only (the database is untouched), and fails with a pointer to `/recreate-review-env` if that doesn't work.
- `/rerun-review-env` (PR comment, write access required): re-runs the review-env checks without changing anything, for example after `dev` was briefly unavailable. It also runs the checks on PRs from external authors, which don't run automatically.
- `/recreate-review-env` (PR comment, write access required): deletes the PR's Pantheon multidev, if it exists, and pushes an empty signed commit, so Pantheon builds a fresh environment with current `dev` content and the review-env checks re-run. It first waits for any build in progress, and does nothing (with a reply) if the environment was built successfully after the request; comment again to rebuild anyway. It waits until Pantheon has gone about 10 minutes without deleting a multidev before pushing, because creates fail far more often just after a delete. It also runs automatically, up to three times since the last successful build or manual `/recreate-review-env`, when Pantheon comments "Failed to create multidev environment"; after that, `ci/review-env` fails and you can retry manually. Use it manually when the environment's content is out of date or its site serves Pantheon's "404 - Unknown Site" page. It discards content entered on the review environment. On Dependabot PRs, the extra commit stops Dependabot rebasing the PR automatically; comment `@dependabot recreate` if it needs a rebase.

### Kill switches & configuration

Controlled via repository variables:
- `AUTO_MERGE_ENABLED` (`true` | `false`): Enables automated squash-merging of qualifying dependency updates.
- `AUTO_DEPLOY_ENABLED` (`true` | `false`): Enables automated promotion of verified security updates to `live`. Defaults to `false` until 5 successful manual releases are logged.
- `DEPLOY_WINDOW`: JSON defining the allowed automated deployment window (`{"days":[1,2,3,4],"start":"09:00","end":"15:00","tz":"America/Los_Angeles"}`). Automated deploys never run on US federal holidays.

### Configuration drift & secret management

- **Zero drift requirement**: Deployments to `live` halt immediately if `config:status` reports unexported configuration changes on production.
- **Never commit secrets to config**: Production credentials, API keys, and sensitive tokens must be stored in Pantheon Secrets (`terminus secrets:set`) or environment-specific `settings.php` overrides, never in exported YAML config.
- **Resolving live drift**: To resolve drift cleanly:
  1. Pull the live database into DDEV: `ddev pull pantheon --skip-files`.
  2. Inspect and export locally: `ddev drush config:status` and `ddev drush config:export`.
  3. Review exported files in `config/` to ensure no credentials or secrets are present.
  4. Submit changes via a standard PR, or revert unintended changes on live.

## Analytics, link integrity, and domain continuity

- **Google Analytics (GA4):** Analytics are integrated via the `google_analytics` contrib module (`config/google_analytics.settings.yml`), utilizing the existing production GA4 measurement ID `G-Y5EFTNKK2G` to maintain historical trend continuity. Tracking excludes administrative and user management routes (`/admin*`, `/user*`).
- **Link health monitoring:** The `linkchecker` contrib module is installed and configured (`config/linkchecker.settings.yml`) with scan frequencies tuned for low-traffic sites to proactively catch and remediate broken internal links and migrated references (such as legacy press releases pointing to `/news`).
- **Medium blog continuity:** The external Medium blog remains active to preserve search engine authority and inbound backlink equity. Migrated Medium slug-hash paths are redirected to matching editorial articles via Drupal 301 redirects (`drush civicactions:medium-legacy-redirects`). Any host-level redirect from `blog.civicactions.com` is tracked separately as a domain switchover action.
- **Legacy Gatsby redirects:** Historical Gatsby site paths are ported over to Drupal redirect entities, excluding any legacy paths that would shadow newly authored content.
