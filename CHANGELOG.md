## 2026-12-19

- Fix — Pairing swap ("Switch" on a match page): in an elimination bracket, swapping a player with the one who had a bye left the former bye player qualified for the next round while also playing in the first one, and the new bye player never advanced. The next match now follows the bye.
- Fix — Pairing swap: the "Switch" button, the "Player A / Player B" labels and the confirmation and error messages were always shown in English (wrong translation keys). The swap block and the score fields no longer overflow the card on mobile, and the "Save" button is translated.
- Feature — Swiss tournaments: the organizer can delete the latest round from the Admin tab ("Delete round N" button, with a confirmation) as long as none of its matches has been played (byes do not count). Its pairings are removed, the previous round is reopened, and the round can be generated again with "Move to next round".

## 2026-11-29

- Feature — Game site "Events" page: ongoing events are now listed. Running tournaments (even when they started before today) and events whose dates cover today now appear at the top of the event cards with an "Ongoing" badge, and the section is then titled "Ongoing and upcoming events". They used to disappear from the page as soon as their start date was past.
- Fix — Sign up: submitting the form again after a password confirmation mismatch no longer ends on a "Not Found" page (the account was created, but the player was sent to `/users`, which has no page). Devise pages no longer store the return location, and the unused `users#index` route is removed.

## 2026-11-12

- Fix — "New game" form: when a game system has several scoring systems, the chosen one now shows its summary and its description (e.g. the Confrontation score → tournament points table). Only its name was shown, and the score checks of the form (max per player, fixed or max total) were not applied.
- Change — Confrontation: the unconstrained "Default" scoring system is removed; its games and tournaments now use "Tournoi" (results are unchanged). Done by a migration.

## 2026-11-11

- Feature — Confrontation scoring: Confrontation games and tournaments now use the "Tournoi" scoring system, whose table (score → tournament points, from 3–0 = 9 PT to 0–3 = 0 PT) is shown wherever the scoring system is described. Each score is between 0 and 3 and the sum of both scores cannot exceed 3 (checked in the form and on the server). Scoring systems gain an optional "max total score" option for this. Run `bin/rails db:migrate` then `bin/rails seed:game_systems`; existing Confrontation tournaments keep their previous scoring system.
- Feature — Link previews (Discord, social networks): the Epic, Trench Crusade and Confrontation sites now show their own image and accent color instead of the Eloleague one.
- Feature — Two new game sites: Trench Crusade (`trench-crusade.eloleague.com`, black header, blood red accent, blackletter titles, inspired by trenchcrusade.fr without using any of its images or fonts) and Confrontation (`confrontation.eloleague.com`, parchment pages, navy titles and the artwork of confederation-dragon-rouge.fr). Each has its own texts, icon and French default locale. Bind them with `GAME_SITES` and set `TRENCH_CRUSADE_DISCORD_URL` / `CONFRONTATION_DISCORD_URL`.
- Fix — Epic site: in a tournament's Ranking tab, the columns used to rank players were highlighted in pale yellow, which made their light text unreadable on the dark theme. The highlight now follows each site's theme. The "New game" form, which showed light text on a white box on the Epic site, follows the theme too.
- Project rule — Any design change must now be checked on the base site and on every game site; views must use theme tokens instead of hardcoded colors.
- Feature — Tournaments list: each tab is now sorted by tournament date. Tournaments accepting signups and ongoing ones show the next one first; closed tournaments and "My tournaments" show the latest first. Tournaments without a date come last.
- Design — Tournament page: lighter header (state shown as a badge, details on one line), underlined tabs, rounds as small pills, and matches shown as result lines (table, player, score, player) instead of boxed cards. Faction names are no longer truncated; on mobile the two players are stacked with the scores on the right. The army list is flagged by a document icon after the faction, and the whole player block (name and faction) opens it. Same information and links as before (army lists, opening a match to enter or edit its score).

## 2026-11-07

- Fix — Tournament match score entry: with the secondary score used as a tie-break, both players' fields are now labeled "Secondary score" (the right-hand one was wrongly labeled "Opponent secondary score", even when the signed-in player was on the right).

## 2026-11-02

- Feature — Epic League home page: the Epic site now opens in French by default and its home page lists the upcoming Epic events (date, place, organizer, start of the description; each card opens the event), a "History" timeline of the past events grouped by year, and the top 5 of the championship with a link to the full standings. The intro links the community Discord (`EPIC_FERC_DISCORD_URL`). Signed-in players see this page too, through the new "Événements" menu entry.
- Feature — Matches not played: when entering a tournament match's scores, the organizer can tick "This match was not played. It counts for the tournament, but is left out of statistics and Elo". The result still counts for standings, pairings and the bracket; the game is excluded from ratings and Stats. Ticking or unticking it on an already reported match recomputes the game system's ratings in the background.

## 2026-10-12

- Feature — Player + faction ratings with uncertainty (Glicko-style):
  - Each faction now has its own rating, next to the player ratings. Every game updates both: the combined (player + faction) result is split between the player and the faction according to how uncertain each one is, so new players and rarely played factions move fast while well-known ones barely move.
  - Every rating now carries an uncertainty (RD). It shrinks with each game. Players start at 1500 ± 350 and factions at 1500 ± 150 (factions weigh less than player skill: a new player and a new faction split a game's change about 84/16). Ratings get a "High uncertainty" badge while RD > 100.
  - Mirror matches only update the players.
  - Factions mostly played by a few players: the concentration of the last 6 months of games (Herfindahl index) lowers the faction's share of each change, the rest going to the player, and slows down how fast the faction's uncertainty shrinks. The Stats faction table shows this concentration (Herfindahl index, in %) with a "High concentration" badge above 50%. The "Hide non-representative rows" toggle and the faction table's Warning column are replaced by two toggles hiding factions with the "High concentration" or "High uncertainty" badge.
  - Admins can record a balance patch on factions from Avo ("Reset rating deviation", default 150): the faction's uncertainty goes back up so its rating recalibrates. Resets are kept and replayed when ratings are rebuilt.
  - Stats: the faction table gains a sortable "Rating" column, and the faction win-rate chart is replaced by a rating chart with a shaded ± RD band and yellow bars at each balance patch.
  - Stats: the separate "Faction" box and its faction selector are removed; clicking a faction in the table shows its details (rating chart, top players, matchups, games) below the table, and clicking it again hides them.
  - Stats: the matchup table no longer lists opponents the faction never faced (0 games).
  - Temporary player ranking (rating R, uncertainty RD, games) on a separate, unlinked page `/stats/players_ranking?game_system_id=…`, to help tune the rating parameters.
  - The UI shows the rating R and its uncertainty RD (profiles `R ± RD`, Stats tables in two columns); game cards show R before → after for the player and the faction.
  - Factions' influence is capped by a player influence `a` (default 0.7, `RATING_PLAYER_INFLUENCE`): each side's strength is `R_player + ((1 − a) / a) × R_faction` (player ratings keep the Elo scale; `a = 0.5` is the plain sum).
  - Rating parameters (initial R and RD for players and factions, etc.) are set in `config/initializers/rating.rb` and can be overridden with environment variables.
  - Elimination seeding now sorts players by `rating − 2 × RD`, so an uncertain newcomer is not seeded above established players.
  - All existing ratings are discarded by the migration: run `rails elo:rebuild` after deploying.

## 2026-10-11

- Feature — Game sites: serve the application on dedicated domains, each locked on one game system:
  - Domains are bound to sites with the `GAME_SITES` environment variable; sites are described in `config/game_sites.yml`.
  - Per-site texts (translation overrides under `game_sites.<key>`), theme stylesheet, favicon and sharing image.
  - No game system selector on a game site, and every other game system is hidden (lists filtered, other records answer 404, new records forced to the site's system).
  - First site: Epic Armageddon - FERC (`epic_ferc`), served as a subdomain of epicarmageddon.fr and themed after it (dark brown and gold, Oswald / Crimson Text / Black Ops One fonts, its hero image and favicon). The nav shows an "EPIC ARMAGEDDON" logo linking back to the parent site (`parent_url`).
  - Base CSS colors, fonts, the home wallpaper and chart colors are now `:root` tokens that themes can override; inline colors in views use those tokens.

## 2026-09-07

- Feature — Organizer-validated registrations (optional at tournament creation):
  - New tournament setting "Validate registrations by hand". When enabled, a sign-up is only a pre-registration: the organizer confirms each one (for instance once the player has paid) from the Participants tab, which gains a "Validation" column showing a green check or an orange hourglass to everyone, plus a Confirm/Revoke button for the organizer.
  - Only confirmed players can check in; the check-in button is replaced by an explanatory hint until then, and the organizer cannot check in an unconfirmed registration either.
  - The "Max players" cap now applies to confirmed registrations only, so pre-registrations may exceed it (waiting list). Confirming past the cap is refused with a message; the organizer raises the cap first. Participant counters on the tournament page and cards read "5/40 registered + 35 pre-registered".
- Feature — The organizer can change the format (open/swiss/elimination), the number of rounds, the max players and the hand-validation flag from the Administration tab for as long as registrations are not locked (draft or registration state). Once locked, these settings are read-only and the server rejects any attempt to change them.

## 2026-09-05

- Feature — Player affiliations and first round pairing:
  - New `Affiliation` model (a simple name, unique case-insensitively) with many registrations and many users through them.
  - The Participants tab gains an "Affiliation" column. While registrations are open, players (and the organizer) set their affiliation next to their faction with an autocomplete: picking a suggestion saves right away, typing a new name shows a "Save" button that creates the affiliation. Outside the "registration" state, the affiliation is read-only.
  - New tournament setting "Pairing strategy for the first round", offered on the Administration tab and summarized on the Overview tab:
    - "Random, avoiding identical affiliations" (default): random draw that never pairs two players from the same affiliation unless no other pairing is possible.
    - "Random": the previous plain random draw.
  - The existing "Pairing strategy" setting is renamed "Pairing strategy for other rounds" and now only applies from the second round on.

## 2026-07-10

- Feature — Lock army lists after tournament start:
  - Players can no longer edit their army list once a tournament is running or completed.
  - The organizer retains full edit access at all times.
  - A hint message is shown to players on the army list page when it is locked.
  - Controller silently strips army_list changes from non-organizer requests.

## 2026-06-27

- Fix — Open tournament match cards display actual game faction:
  - Match cards in the Matches tab now show the faction from the game event (the one actually played), not the faction chosen at registration/check-in.
  - This fixes the case where a player changes their faction when reporting a match in an Open tournament.

## 2026-06-22

- Feature — Top players per faction on Stats page:
  - When a faction is selected, a "Top players" table shows the 5 players with the most games on that faction.
  - Player names link to their profile page.
  - Respects the "tournament only" filter.

## 2026-06-21

- Feature — Faction games feed on Stats page:
  - When a faction is selected on the Stats page, a paginated feed of games played with that faction is displayed below the matchup table.
  - Game cards use the same layout as the dashboard (GameEventComponent).
  - Pagination by 10, with Previous/Next navigation via Turbo Frames.
  - Respects the "tournament only" filter.
  - Fully localized (EN/FR).

## 2026-06-14

- Feature — Cancelled registration status:
  - Added `cancelled` status to `Tournament::Registration`.
  - When a tournament starts (lock registration), all pending registrations are automatically cancelled. Only checked-in players proceed.
  - In Swiss tournaments, cancelled players are excluded from subsequent round pairings.
  - Cancelled players do not appear in standings and do not earn championship points.

## 2026-06-04

- Breaking — Championship API and score storage simplified:
  - Removed obsolete `match_points` and `placement_bonus` fields from the championship rankings API response (`GET /api/championships/:game_system_id/year/:year`). Only `total_points` is returned per player.
  - Dropped `match_points` and `placement_bonus` columns from `championship_scores` table.
  - Updated README API documentation.

## 2026-06-01

- Feature — Championship YAML-based scoring levels:
  - Championship scoring is now driven by `config/championship.yml`. Each game system defines tournament levels (e.g. "Grand Tournoi", "Local") with specific placement bonuses and participation points.
  - Tournaments have a new `championship_level` field. Organizers set it from the admin tab; only tournaments with a level are included in the championship.
  - The championship page dynamically displays the scoring rules for the selected game system's levels.
  - Removed per-match scoring (win/draw/loss points). Points are now entirely based on final ranking and tournament level.

## 2026-04-18

- Feature — API endpoint for championship rankings:
  - New `GET /api/championships/:game_system_id/year/:year` endpoint returning JSON rankings for a given game system and year.
  - Path parameters: `game_system_id` (ID) and `year`. Returns rank, username, total points, and tournaments count per player.
  - No authentication required. Returns 404 if game system is not found.
  - New `GET /api/tournaments/:game_system_id/finished` endpoint listing completed tournaments for a game system.
  - New `GET /api/tournaments/:game_system_id/open` endpoint listing tournaments accepting registration or currently running.
  - Both return name, slug, url, state, format, starts_at, and ends_at per tournament. Returns 404 if game system is not found.

## 2026-04-17

- Feature — Annual Championship:
  - New championship page accessible from the header navigation, showing per-game-system annual standings.
  - Only Swiss and Elimination tournaments completed in a given year count towards that year's championship.
  - Championship scores are calculated automatically when a tournament is finalized.
  - Championship page features a game system selector, year selector, player ranking table, and a cross-reference table showing points earned per tournament.
  - Rake task `championship:recalculate[YEAR]` allows full recalculation for a given year (defaults to current year).
  - Fully localized (EN/FR). Tests for model, service, and controller.
## 2026-04-15

- Feature — Dashboard and profile UX cleanup:
  - Removed the public ELO page (`/elo`) and related navigation entry.
  - Reworked the authenticated dashboard to replace the ELO card with a welcome information block and quick actions (add casual game, view personal stats, join/organize events).
  - Simplified player profile by removing ELO tables/charts and keeping stats-by-system with a game system selector.
  - Updated non-competitive checkbox copy in game and tournament forms to clarify that unusual/intro/house-rule matches are excluded from statistics.

## 2026-03-07

- Feature — Split draft and registration tournament states:
  - Draft tournaments are only visible in the "My tournaments" tab and display as "Draft" / "Brouillon". Visitors can view the page via direct link but cannot register.
  - Registration tournaments are visible in the "Accepting signups" tab and display as "Accepting Registration" / "Inscriptions ouvertes". Players can register.
  - Added "Open Registration" admin action to transition from draft to registration.
  - Lock registration still works from both draft and registration states.

## 2026-02-18

- Feature — Stats page now shows all rows with reliability warnings and filters:
  - Removed hard filtering by minimum players/games in global and versus stats; all rows are displayed.
  - Added a `Warning` column with three warning types: insufficient players, insufficient games, and over-represented player share.
  - Added `STATS_MAX_PLAYER_MATCH_SHARE_PERCENT` ENV config (default `60`) to control player-share warning threshold.
  - Added a default-ON toggle to hide non-representative rows (rows with warnings), handled client-side.
  - Added a tournament-only toggle that recalculates global stats, versus stats, and winrate series using only tournament games.
  - Updated tests and localized strings (EN/FR) for the new behavior.

## 2026-02-04

- Feature — Added Trench Crusade game system:
  - Dark fantasy skirmish game set in an alternate World War I
  - 23 factions including Court of the Seven-Headed Serpent, Cult of the Black Grail, Heretic Legion, Iron Sultanate, Papal States Intervention Force, Trench Pilgrims, and more
  - Localized descriptions (EN/FR)

## 2026-01-26

- Feature — Player profile stats by game system and faction:
  - Added statistics section on player profile page (`/users/:id`)
  - Shows per-system totals: games played, wins, losses, draws, and percentages
  - Shows per-faction breakdown within each system with the same stats
  - Reuses the same table styling as the Stats page for consistency
  - Implemented via `Stats::PlayerWinRates` service
  - Fully localized (EN/FR)

## 2026-01-22

- Bugfix — Swiss pairing duplicate match prevention:
  - Fixed an issue where Swiss round pairings could generate duplicate matches (rematches of previously played games), particularly at the bottom of the standings when limited combinations were available.
  - The pairing algorithm now uses an extended swap mechanism: when a duplicate is detected, it attempts swaps with progressively further pairs until a valid (non-duplicate) combination is found.
  - A maximum iteration limit (50) prevents infinite loops in edge cases.
  - If no valid swap exists (all possible combinations have been played), the duplicate is accepted as a fallback.
  - Both pairing strategies (`ByStandingsNeighbors` and `ByPointsRandomWithinGroup`) now include this improved logic.

## 2026-01-19

- Feature — Improved Strength of Schedule (SoS) calculation for tournament standings:
  - SoS is now calculated as the **average** of opponents' win rates (points / games played), resulting in a value between 0 and 1.
  - Only **finalized matches** are considered (pending matches from newly generated rounds are excluded).
  - This provides a more accurate measure of opponent strength and prevents unplayed pairings from affecting rankings.

## 2025-11-26

- Bugfix — Tournament army list visibility
  - Participants tab: show "Army list" links when the tournament is running or completed (was only running).
  - Rankings tab: "View" list links are now accessible to everyone (including guests) once the tournament is running or completed.
  - Updated docs in `context.md`. Added controller and view tests.

## 2025-11-24

- Maintenance — Backfill default scoring systems
  - Added rake task `scoring:backfill_defaults` to retroactively set `scoring_system_id` on past tournaments and game events and to recalculate match results:
    - Tournaments without a scoring system receive their game system’s default.
    - Game events without a scoring system receive their tournament’s scoring system when present, otherwise the game system’s default.
    - Tournament matches with recorded scores are updated to a result (`a_win`/`b_win`/`draw`) consistent with their scoring system (draws are skipped for elimination brackets).
  - Idempotent and safe for legacy rows (bypasses validations).

- Feature — Scoring Systems per Game System
  - Added `Game::ScoringSystem` with options: `max_score_per_player`, `fix_total_score`, `min_difference_for_win`, `description` (HTML allowed). One default per game system.
  - Games and Tournaments now belong to a Scoring System (validated to match the selected Game System). If only one scoring system exists for a Game System, it is auto-selected; otherwise, forms offer a selector.
  - Tournament Overview and forms display the scoring system name, a short summary of options, and the description (rendered as HTML).
  - Score validations provide localized error messages on both the non-tournament Game form and the Tournament Match report form.
  - Elo and result computation honor `min_difference_for_win` (differences ≤ threshold are recorded as draws even if scores differ).
  - Seeds: `config/game_systems.yml` can include `scoring_systems` per system; if omitted, a “Default” scoring system is created. Example entry added.

- Tournaments: Standings improvements
  - Ranking table now shows the player's faction next to their username (italicized).
  - Added an "Army list" column to the standings table with a link to view the player's list (opens in a modal).
  - Made the ranking table responsive with horizontal scrolling on smaller screens.

## 2025-11-23

- Swiss tournaments: Round direct link parameter
  - Added `round_tab` URL parameter to deep link to a specific round in Swiss view (e.g., `?round_tab=1` for Round 2).
  - Entering a match result or creating a new match now redirects back to the same round tab.
  - Using the "Next Round" action redirects to the newly created round tab.
  - JS tab controller updates the URL parameter on click without reloading.
  - Tests updated to verify redirects preserve round context.

## 2025-11-22

- Tournaments — Table numbers for pairings:
  - Swiss: when generating a round, created matches receive incremental `table_number` (top-ranked pairs start at 1). Swiss pairings page shows the number next to each matchup and sorts by table number when present.
  - Elimination: initial leaf matches receive incremental `table_number` at bracket generation (for operational use). Bracket UI remains unchanged.

## 2025-11-14

- Avo admin improvements:
  - Users: show Tournament Registrations and Tournament Matches (as A/B) on the user page.
  - Users: edit username/email without forcing a password change (password fields only on create; admin-created users auto-generate password if left blank).
  - Game Events: display associated Tournament on index/show (direct or via linked Tournament Match).
  - Tournament Matches: child slot can be left empty on edit (no forced A/B).
  - Elo Ratings: added Avo resource for Elo Ranking.
  - Added Game System filter to Elo Ratings, Game Events, Tournaments, Tournament Matches, and Tournament Registrations (matches/registrations filter via the related Tournament).

## 2025-11-09

- Tournaments: Added new `cancelled` state.
  - Cancelled tournaments are hidden from all index tabs (Accepting, Ongoing, Closed) and only visible under “My tournaments”.
  - EN/FR translations added.
  - Tests updated to cover visibility rules.

## 2025-11-05

- Swiss/Open: Added pairing strategy "By ranking order (avoid repeats)".
  - Pairs players strictly by current standings order (primary and tie-breakers): 1v2, 3v4, ...
  - If a neighbor pair already played, the generator tries a one-position shift (1v3 and 2v4) to avoid repeats.
  - Strategy selectable in the tournament Admin tab; fully localized (EN/FR).

## 2025-10-31

- Stats panel is now available to all authenticated users (not admin-only).
- Global faction winrates table defaults to sorting by Win% (descending).

## 2025-10-17

- Add admin-only Stats page:
- Add new game system: OPR Grimdark Future
  - Seeded from `config/game_systems.yml` with factions sourced from the Army Forge "Official books" for Grimdark Future.
  - See reference: [Army Forge Grimdark Future](https://army-forge.onepagerules.com/armyBookSelection?gameSystem=gf)
  - Docs updated in `context.md`. Seeding tests updated to compute counts dynamically from YAML.
  - System selector shows per-faction win rates table (sortable). Mirrors counted in totals but excluded from W/L/D and Win%.
  - Faction selector shows winrate-over-time graph and versus table against all factions (sortable). Mirror row shows only mirror count.
  - Uses Stimulus and importmap; localized EN/FR.

## 2025-10-21

## 2025-10-23

- Avo: Fix deletion of Game Event and Tournament Match (avoid querying non-existent tournament_matches.event_id) by clarifying FK on `Game::Event` → `Tournament::Match`.
- Swiss/Open: Ranking table now shows the Secondary score sum column only when 'Secondary score sum' is selected as primary or a tie-break strategy.
- Tournament Match form: Show Secondary score inputs only when 'Secondary score sum' is selected as a tie-break/primary.
- My Dashboard → New Game: Hide Secondary score fields (secondary is tournament-only).

- Stats: Show only statistically significant rows
  - Add ENV-configurable thresholds `STATS_MIN_PLAYERS` (default 4) and `STATS_MIN_GAMES` (default 10)
  - Global faction winrate table and faction vs table now hide rows unless counts are strictly greater than thresholds
  - Non-competitive games excluded from all stats (tables and time series)
  - Added explanatory note on the Stats page with localized copy (EN/FR)

## 2025-10-26

- Feature — Email notifications for players (EN/FR):
  - Notify when a casual Game event is recorded for a user by someone else (opponent-submitted game)
  - Notify when a new Swiss round creates a Tournament match for a user
  - Notify when a Tournament match result is recorded by someone else (avoids duplicate with Game event)
  - Notify all participants when a Tournament is finalized, including Top 3 player names
  - Links to the relevant Tournament or My Dashboard, plus a contact link
  - Fully localized (English/French)
  - Implementation: `UserNotificationMailer`, `UserNotifications::Notifier`, hooks in `Game::Event`, `Tournament::Match`, and finalize action
  - Tests added for mailer and standings Top 3 extraction

## 2025-10-16
- Add Player profile page (`/users/:id`) with:
  - Current ELO by game system
  - ELO over time multi-series chart (per game system)
  - Full list of the player's games
- Link player profile from Elo standings, tournament participants, and ranking tables
## 2025-10-15

- Avo: Removed ELO resources and `GameEvent` ELO relation (Avo free plan limitation workaround).
- Avo: `GameFaction` index now sortable by “Games played” via counter cache.
- Avo: `Tournament` index shows registrations count via counter cache.
- Avo: Sorted `User` selections alphabetically; scoped `Faction` selections to the relevant game system on `GameParticipation` and `TournamentRegistration`.
- UX: Player search results sorted A→Z; tournament match modal loads initial factions ordered A→Z.
## 2025-10-13

- Open tournaments: organizer preselected as Player A if registered (removable)
  - In the Open format match modal, participants still see themselves preselected as Player A and cannot remove themselves
  - Organizers who are registered are preselected as Player A but can unselect themselves to pick any two registered players; if not registered, no preselection
  - Server-side guard: non-organizers must include themselves among the two selected players; organizers are exempt
  - Updated tests to cover organizer and participant flows; fixed escaping in SoS header highlight test

## 2025-10-05

- Fixed Avo Tournament Registration creation from tournament page
  - Creating a new tournament registration from Avo now works correctly when using slug-based tournament URLs
  - Fixed `find_record` method in Tournament Avo resource to be a class method (was incorrectly defined as instance method)
  - Added integration test to verify both slug and ID-based registration creation
  
## 2025-10-03

- Add new game system: Epic UK
  - Seeded from `config/game_systems.yml` with factions sourced from Epic UK official army lists.
  - Factions are English-only per requirement (no FR translations).
  - Docs updated in `context.md`. Tests adjusted for new counts.

## 2025-10-02

- Tournament slug URLs
  - All tournaments now have a URL-friendly slug based on their title (generated at creation)
- Slugs normalize names: convert to lowercase, replace spaces and hyphens with underscores, remove special characters, replace accents with similar non-accented letters
  - Tournament URLs now use slugs instead of database IDs for better SEO and readability (e.g., `/tournaments/spring-championship-2025`)
  - Backward compatibility maintained: tournaments can still be accessed by ID
  - Slug is immutable after creation; changing the tournament name does not update the slug
  - Admin form displays a warning notice when editing tournament names
  - Rake task added to backfill slugs for existing tournaments without slugs
  - Full test coverage and localization (EN/FR)

## 2025-10-03

- Avo admin: add search by username on Users resource index.

## 2025-10-01

- Swiss tournaments: Added "Score for bye" option
  - Organizers can set a score value (default 0) that bye players receive in their score_sum
  - Configurable in Admin tab (Swiss tournaments only)
  - Displayed in tournament Settings/Overview tab
  - Previously, byes awarded 1.0 points but 0 score, causing ranking issues when using score as primary criterion
  - Now organizers can set an appropriate bye score (e.g., match the average game score) for fair rankings

## [Unreleased] - 2025-09-29

- Avo admin dashboard updates:
  - Game Factions: added filter by Game System, sortable Name column, and a Games Played column showing number of participations per faction.
  - Game Factions: added bulk delete action to remove multiple selected factions in one click (with confirmation and EN/FR i18n).
  - New users created by admins now auto-generate a secure random password if left blank (fixes "password can't be blank").
  - Usernames are displayed across Tournament Matches, Registrations, Elo Ratings, and Elo Changes via proper belongs_to association titles.
  - Removed separate sidebar entries for Game Participation and Tournament Rounds in Avo.
  - Game Events display a participants summary with usernames and scores.

## 2025-09-18

- Tournament: organizers can edit reported matches
  - Editing updates the existing Game::Event (no new Elo application)
  - Swiss: existing generated next-round pairings remain unchanged
  - Elimination: parent assignment updates only if the next match has not been played

- Feature — Organizer can swap pairings for unplayed matches in Swiss and Elimination:
  - On the match page, the A/B player names become admin-only dropdowns listing eligible players from the same round/depth with pending matches.
  - Selecting a player and clicking "Switch" swaps players across the two affected matches.
  - Backend validation ensures swaps only occur within the same round (Swiss) or same depth level (Elimination), and only for matches without results.
  - Fully localized (EN/FR), with controller tests for both formats.


## 2025-09-10

- Admin tab layout refined on tournament page:
  - Grouped action buttons into an "Actions" card.
  - Moved settings (Require army list at check-in, Non-competitive, Online tournament, Location, Max players) into the "Settings" card.
  - Removed duplicate "Non-competitive (no Elo impact)" toggle from strategy settings.
  - Overview tab now mirrors Admin: split into "Info" (status, description, format, localization) and "Settings" (dates, tie-breaks, army list requirement, non-competitive, max players).

## 2025-09-09
- Tournaments: add optional `location` with Google Maps embed on Overview; add `online` toggle to hide location fields; add optional `max_players` with registration cap and UI messaging. Editable from Admin tab and creation form. Tests and i18n updated.
## 2025-09-07

- Feature — Game cards on Dashboard and Elo pages now display each player's faction (localized). This provides more context alongside usernames, scores, and ELO changes.

## 2025-09-05
- Admin dashboard with Avo
  - Added Devise-backed `Admin` model (login/logout only; no registrations or password flows)
  - `/avo` restricted to authenticated admins via `authenticate :admin` in routes
  - Avo configured to use `current_admin`, with sign-out pointing to `destroy_admin_session_path`
  - Created resources for Game, Tournament, and Elo models; added corresponding Avo controllers
  - Added integration test ensuring `/avo` is protected and accessible after admin login

Feature — Non-competitive tournaments. Organizer can toggle a tournament as non-competitive (default off). When enabled, tournament games do not affect ELO. Flag propagates to `Tournament::Match` and created `Game::Event` records. Added scopes and UI toggle (new and admin), and overview display. Localized EN/FR. Tests included.

## 2025-09-02

- 2025-09-04: Refactor New Game and Tournament Match forms to share participation fields partial; ensure New Game supports two-player entry and submission; add system test for dashboard game creation.

- Feature — Tournament admin can toggle participant status (pending/checked-in) directly from the Participants tab, regardless of participant requirements (faction or army list). Tab state is now persisted in the URL via `?tab=` and preserved on redirects/updates, so you return to the same tab after actions. Localized labels added.
- Feature — Open tournaments: when organizer clicks "Add game", they can now select Player A and Player B from participants. If the organizer is also registered, they are preselected as Player A by default (can be removed). Form uses Stimulus to select two players, validates factions and scores for both, and populates factions dynamically.

- Feature — Admin tab now includes a Description editor available to the organizer for all tournament formats. Updates auto-save on blur via Stimulus and reflect immediately in the Overview tab. Localized EN/FR.

- 2025-09-05: Feature — Non-competitive tournaments. Organizer can toggle a tournament as non-competitive (default off). When enabled, tournament games do not affect ELO. Flag propagates to `Tournament::Match` and created `Game::Event` records. Added scopes and UI toggle (new and admin), and overview display. Localized EN/FR. Tests included.

## 2025-08-31

- Feature — Army lists for games and tournaments. Optional army list per game participation; tournament registrations can include an army list. New tournament option to require army list at check-in. Army lists hidden before start (except organizer and owner); visible to all once running. UI uses modals; localized in EN/FR.
- Tournaments: Added Overview tab across all formats (description, dates), shows ranking/tie-break strategies and whether army list is required at check-in. Admin can toggle "Require army list at check-in" directly from the Admin tab.
## 2025-08-22

- Add secondary score support for games and tournament matches
- New tie-break strategy: Secondary score sum for Swiss/Open standings
- Update forms and views to capture/display secondary score (compact on tournament pages)

## 2025-08-18

- Add footer rendered on all pages with localized copy and link to a contact page
- Display current user's email next to the logout link in the top navigation
- Implement contact form (subject + message) sending an email via Gmail SMTP (ENV: `GMAIL_USERNAME`, `GMAIL_PASSWORD`, `CONTACT_TO_EMAIL`)

# Changelog

## 2025-08-16
- Replace custom authentication with Devise
  - Added `devise` gem and configured `User` model
  - Migrated `users` to Devise columns; dropped `sessions` table and legacy `email_address`/`password_digest`
  - Replaced custom `Authentication` concern with Devise filters
  - Updated routes, controllers, views, ActionCable connection, and tests
  - Kept i18n messages consistent in EN/FR
- Add localization support for game systems and factions
  - `config/game_systems.yml` now supports `en`/`fr` translations for system names, descriptions, and factions
  - Seeding uses English by default and falls back to French when English is missing
  - Views and dropdowns show localized names via `localized_name`
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2025-01-18]

### Added
- **Factions System**: Complete faction management for games and tournaments
  - Each game system can have multiple factions (e.g., White/Black for Chess)
  - Game participations require faction selection - games cannot be submitted without both players selecting factions
  - Tournament registrations support optional faction selection
  - Players cannot check-in to tournaments without selecting a faction
  - Tournament participants tab includes faction column with dropdown for selection
  - Players can modify their own faction, organizers can modify any participant's faction
  - Full UI integration with validation and error messages
  - Comprehensive test coverage for all faction-related functionality

## [2025-08-13]
- Swiss: Fix pairing to fill the top spot first when score groups are odd, preventing 2 vs 0 pairings when a 2 vs 1 and 1 vs 0 are possible.
- Swiss: Implement deterministic bye assignment for odd participant counts (random among lowest points, avoid repeating same player), recorded as a free win and shown in UI.
- Tests for bracket builder with 5, 16, and 33 participants (match counts, byes, highest-Elo bye).

## [2025-08-10]

### Added
- Elimination bracket generation on lock:
  - `Tournament::BracketBuilder` service builds the full tree using Elo-based seeding and standard bracket positions.
  - Byes automatically assigned to top seeds and propagated upward.
  - SVG bracket renders from the elimination tree (not rounds) and shows scores when present.
- Tests for bracket builder with 5, 16, and 33 participants (match counts, byes, highest-Elo bye).

### Changed
- “Lock registration” button now reads “Lock registration and generate tournament tree”.
- Elimination Admin panel hides “Generate pairings” and “Close round” (no longer applicable).
- “Open” link on bracket appears only when both players are assigned and the user is eligible.

## [2025-08-09]

### Added
- Tournament feature (MVP):
  - Tournaments browsing (`tournaments#index`) and details page (`tournaments#show`)
  - Tournament creation form (`tournaments#new`, `#create`)
  - Player registration, unregister and check-in actions on tournament page
  - Rounds and Matches pages (index/show) under `tournament/` namespace
  - Basic navigation links to access tournaments from home, dashboard and global nav

## [Unreleased] 

### Added
- Initial Rails project setup with Ruby 3.4.1 and Rails 8.0.1 
- Added RuboCop for code style enforcement 
- Added Kamal 2 deployment configuration => not used
- Created basic landing page with project title "Uniladder"
- Added environment variables configuration system
- Added Docker installation instructions for deployment => not used
- Added core models (User, Game::System, Game::Event) with migrations
- Added basic model and controller tests
- Added authentication system with login functionality
- Added user registration functionality
- Added game creation functionality with player search and modal form
- Added game history display on dashboard with ViewComponent
- Added ViewComponent gem for modular view components

### Changed
- Enforced presence validation for `Game::Participation.result` to prevent saving participations without a result and align with tests
- Updated `Game::EventsController` strong params to require `:event` (was `:game_event`) to match controller tests
- Enforced exactly two players per game at the model level; added distinct-players validation and auto-completion of opponent result
- Added Stimulus `game-form` validation to block submission unless exactly one opponent is selected; added localized error message in EN/FR
- Updated controller and system tests to cover no-players and exactly-two-players scenarios; added i18n messages for success and errors

- Homepage redesign: hero with ork wallpaper background, subtitle, and buttons for browsing tournaments and seeing ELO rankings.

- 2025-08-31: Add tie-break strategy “Strength of Schedule (SoS)” for Swiss/Open standings, with EN/FR labels and admin UI support.

## 2025-09-18
- Add customizable primary ranking strategy for tournament standings (default: Points). Primary can use same strategies as tie-breakers (Points, Score sum, Secondary score sum, SoS). Updated admin settings UI, overview and ranking table, plus i18n (EN/FR). Added migration and tests.

## 2025-09-19
- Ranking tab now shows all relevant columns: Points, Score sum, Strength of Schedule (SoS), and Secondary score sum. Columns selected as primary or tie-break criteria are highlighted in pale yellow. Added EN/FR translations and tests.

- ELO page: add server-side pagination of standings with localized controls; default to the page containing the signed-in user (if rated) and bold their username in the table. Tests and docs updated.
