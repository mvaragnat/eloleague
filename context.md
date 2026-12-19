# Uniladder

## Overview
Uniladder is a game tracking and ranking app. Players can track their games and see their rankings across different game systems.

## Core Models

### User (Player)
- Represents a player in the system
- Has many game events (participations)

### Game::System
- Represents a game system (e.g., Chess, Go, Magic: The Gathering)
- Has many game events
- Has many players through game events
- Has many factions
- Has many scoring systems (see below)

### Game::Faction
- Represents a faction/side within a game system (e.g., White/Black for Chess)
- Belongs to a game system
- Has many game participations
- Required for all game participations

### Ratings (player + faction, Glicko-style)
- Each player has one `EloRating` per game system and each faction one `FactionRating`: a rating `R` (start 1500) and a rating deviation `RD` (uncertainty). Players start at RD 350 (bounded to 30..350); factions start at RD 150 (bounded to 30..150, `Elo::Calculator::FACTION_START_DEVIATION` / `FACTION_RD_MAX`): the prior is that faction balance weighs less than player skill, so a new player and a new faction split a game's change about 84/16 instead of 50/50. All values are stored as integers; maths run in floats in `Elo::Calculator`.
- A game rates the combined pair of each side with a player influence `a` (`RATING_PLAYER_INFLUENCE`, default 0.7): `R = R_player + k·R_faction` with `k = (1 − a) / a`, `RD² = RD_player² + k²·RD_faction²`, then a standard Glicko update. Player ratings keep the Elo scale (400 points = 10:1 odds between two players on the same faction), and `a = 0.5` is exactly the additive model. (The spec's weighted mean `a·R_player + (1 − a)·R_faction` was rejected: it shrinks every gap by `a` and predicted worse on real data.) The combined change is split between player and faction in proportion to `a·RD_player²` and `(1 − a)·RD_faction²` (bounded version, spec section 7): the most uncertain component absorbs most of the change. Deviations shrink independently of `a` (spec section 7.3): `RD'² = RD² − RD⁴ / (RD_player² + RD_faction² + v)`, so `a` only governs how much ratings move, never how fast uncertainty decreases. An empty `RATING_PLAYER_INFLUENCE` (or 0.5) is the plain additive model `R_player + R_faction`.
- Mirror matches (same faction on both sides) only update the players: the faction is left out of the combined uncertainty and its rating does not move.
- No inactivity inflation: a player's RD only changes with games (the community plays irregularly). `EloRating#last_played_at` is kept for information.
- Factions have no time-based inflation. Admins record a balance patch with the Avo action "Reset rating deviation" on Game Factions (default RD 150, the faction maximum): it creates a `FactionRatingReset` (history) and raises the current RD (never lowers it). Resets are replayed by `elo:rebuild`.
- `EloChange` stores, per event and player, the player and faction rating/RD before and after.
- Player concentration per faction: over a window of competitive games (`diversity_window_months`) ending with the rated game (included), `N_eff = 1 / Σ(share²)` (Herfindahl) and diversity `d = N_eff / N` (N = distinct players). The faction's share of the change becomes `weight_faction × d` (the player takes the rest), and the faction deviation uses the observation variance `v / d`, so it shrinks more slowly. `FactionRating` keeps the last `effective_players`, `distinct_players` and `diversity`; `EloChange#faction_diversity` keeps the factor used. A faction played by a single player has `d = 1` (not identifiable): the Stats "Concentration" column (Herfindahl index `H = 1 / N_eff`, shown in %) is the reliability signal, with a "High concentration" badge above `high_concentration` (default 0.5).
- Parameters (start R and RD for players and factions, minimum RD, high-uncertainty threshold, high-concentration threshold, displayed-bound factor, diversity window) live in `config/initializers/rating.rb`, each overridable by an environment variable (`RATING_PLAYER_START`, `RATING_PLAYER_START_RD`, `RATING_FACTION_START`, `RATING_FACTION_START_RD`, ...). After a change: restart and run `rails elo:rebuild`.
- The UI displays the rating R and its uncertainty RD (profile `R ± RD`, game cards `R before → R after`, separate Rating and Uncertainty columns in the Stats tables). The faction chart draws R with a band `R ± RD`.
- A rating gets a "High uncertainty" badge while `RD > provisional_deviation` (default 100) on profiles and Stats. Elimination seeding sorts players by `R − 2·RD`.
- `rails elo:rebuild` recomputes everything chronologically (optionally for one game system), via `Elo::Rebuilder`.

### Game::Event
- Represents a single game played
- Belongs to a game system
- Belongs to a scoring system (defaults to the system default; uses the tournament’s scoring when in a tournament)
- Has many players (through participations)
- Tracks the outcome of the game
 - Each participation now supports a secondary score used for tie-breaks
 - Each participation can include an optional army list (text)

### Game::ScoringSystem
- Defines how scores are validated and how wins/draws are determined for a given `Game::System`
- Attributes:
  - `name` (required), `description` (HTML allowed)
  - `max_score_per_player` (optional, integer)
  - `fix_total_score` (optional, integer)
  - `max_total_score` (optional, integer; the sum of both scores cannot exceed it, e.g. 3 for Confrontation)
  - `min_difference_for_win` (optional, integer; requires score difference to be strictly greater for a win; otherwise it’s a draw even if scores differ)
  - `is_default` (boolean; at most one default per system)
- Tournaments and casual games reference a scoring system; if a system has a single scoring system, it is selected automatically. If multiple exist, forms allow selection. Tournament match reporting uses the tournament’s scoring system.
- Seeds: `config/game_systems.yml` optionally includes a `scoring_systems` array per system; if absent, a “Default” scoring system is created with no constraints. Example entries are provided in the YAML. An entry flagged `is_default: true` becomes the system's default, demoting the previous one (e.g. an earlier unconstrained "Default").
- Confrontation uses the "Tournoi" scoring system (its only one; the former "Default" was removed by a migration): scores from 0 to 3, sum of both scores at most 3; its description shows the score → tournament points table (3–0 = 9, 2–0 = 8, 2–1 = 7, 1–0 = 6, 1–1 = 5, 0–0 = 4, then mirrored). Tournament points are informative only: standings still use win/draw/loss.

### Tournament Domain
- `Tournament::Tournament`
  - Root entity for a competition. Attributes: `name`, `description`, `creator_id`, `game_system_id`, `format` (open|swiss|elimination), `rounds_count` (for Swiss), `starts_at`, `ends_at`, `state` (draft|registration|running|completed|cancelled), `settings`, `slug`.
  - **Draft vs Registration states**: A newly created tournament starts in `draft` state. Draft tournaments are only visible in the creator's "My tournaments" tab and cannot accept player registrations. Visitors can view a draft tournament via direct link but cannot register. The organizer transitions to `registration` via the "Open Registration" admin action, which makes the tournament visible in the public "Accepting signups" tab and allows players to register. Lock registration works from both draft (skipping registration) and registration states.
  - Associations: `has_many :registrations` (participants), `has_many :rounds`, `has_many :matches`.
  - New optional fields: `location` (string) and `online` (boolean, default false). If `online` is true, the address field is hidden and the Overview tab shows an "Online tournament" badge. When `location` is present and `online` is false, the Overview tab displays the address and a small Google Maps embed.
  - New optional `max_players` (integer). When set, registrations are blocked once the number of registrations reaches this cap; UI shows a "Tournament is full" message and the register button is hidden.
  - New optional `require_registration_validation` (boolean, default false). When true, sign-ups are pre-registrations: the organizer validates each one from the Participants tab (`Tournament::Registration#validated`), only validated registrations can check in, and `max_players` caps validated registrations instead of blocking sign-ups (pre-registrations act as a waiting list).
  - `format`, `rounds_count`, `max_players` and `require_registration_validation` stay editable by the creator while the tournament is in `draft` or `registration` state (`registration_settings_editable?`); the update action rejects them afterwards.
  - `slug` (string, unique): URL-friendly identifier generated automatically from the tournament name at creation. Normalizes to lowercase, replaces spaces with underscores, removes special characters, and replaces accents. Once set, the slug never changes even if the tournament name is updated. Tournament routes use slug instead of ID for better SEO. The admin form shows a warning that changing the name won't update the slug.
- `Tournament::Registration`
  - Join between a `Tournament::Tournament` and a `User` with optional `seed` (Elo snapshot), `status` (`pending|checked_in|cancelled`), and optional `faction_id`.
  - Optional `army_list` (text) per registration.
  - Optional `affiliation_id` (club/team the player represents). `affiliation_name` is a virtual attribute: assigning a free-text name reuses the matching affiliation (case-insensitive) or creates it; a blank name clears it.
  - Unique per (tournament, user).
  - When a tournament starts (lock registration), pending registrations are automatically set to `cancelled`. Only checked-in players participate.
  - Cancelled registrations are excluded from Swiss/Open pairings, standings, and championship scoring.
  - Scopes: `active` (excludes cancelled), `cancelled` (only cancelled), `validated`, `awaiting_validation`.
  - `validated` (boolean) records the organizer's manual validation; `confirmed?` is true when the tournament does not require validation or when the registration is validated.
- `Affiliation`
  - Simple named entity (club, team, store, ...) shared across tournaments.
  - `has_many :registrations` (`Tournament::Registration`, nullified on destroy) and `has_many :users, through: :registrations`.
  - Names are unique case-insensitively (unique index on `LOWER(name)`) and squished on write.
  - Players pick or create their affiliation from the Participants tab while the tournament is in `registration` state; it becomes read-only in any other state (for players and organizer alike).
  - `GET /affiliations/search?q=...` returns up to 10 matching affiliations as JSON, used by the autocomplete dropdown.
- `Tournament::Round`
  - Represents a numbered round within a tournament (`number`, `state`), mainly used by Swiss/Open formats.
  - `has_many :matches` in that round.
- `Tournament::Match`
  - The scheduled pairing inside a tournament; optional link to a `Game::Event` when reported.
  - Attributes: `a_user_id`, `b_user_id`, `result` (`a_win|b_win|draw|pending`), optional `tournament_round_id` (for Swiss/Open), and for elimination only: `parent_match_id`, `child_slot`.

## Features

### Authentication & User Management
- Devise-based authentication (email/password)
- Registration, login/logout, password reset
- `current_user` (Devise) mirrored to `Current.user` for app usage
- Custom login and signup pages styled with `AuthCardComponent`, following app-wide layout and localization
- Password reset and change pages styled consistently with `AuthCardComponent` and localized texts

### Game Management
- Create new games with exactly two participants via a unified two-block form shared with Tournament Open matches
- Real-time player search by username
- Track game results (win/loss/draw)
- Associate games with specific game systems
- Display game history with participants and results
- Use ViewComponent for modular game display
- Exactly two players are required for each game. The form provides two independent player selectors; front-end prevents submission unless both players, scores, and factions are provided; back-end enforces the same validations.
- Game cards on the Dashboard and Elo pages display each player's faction (localized) beneath their username.

### Player Profile Page
- Public page at `/users/:id` showing a player's cross-system profile
- Sections:
  - Statistics by game system: shows the player's rating `R ± RD` (with a "High uncertainty" badge), per-system totals (games, wins, losses, draws, percentages) and per-faction breakdown with the same stats. Uses the same table styling as the Stats page.
  - Game system selector to filter displayed statistics on demand.
  - All games played by the user across systems (same card component used elsewhere)
- Profile links are available from tournament participants and tournament ranking tables.

### Factions System
- Each game system can define multiple factions (e.g., White/Black for Chess, different armies for war games)
- Every game participation must include a faction selection - games cannot be submitted without both players selecting their factions
- Tournament registrations support optional faction selection, but players cannot check-in without choosing a faction
- Tournament participants view includes a faction column with dropdown selection for each player
- Players can modify their own faction; tournament organizers can modify any participant's faction
- Comprehensive validation ensures data integrity across games and tournaments
- Full internationalization support with English and French translations
- Game systems and factions are localized via `config/game_systems.yml` which now contains `en`/`fr` entries for `name`, `description`, and each faction. Database stores the default (English) values; views resolve display through `Game::System#localized_name` and `Game::Faction#localized_name` using `en` by default with `fr` fallback.

#### OPR Grimdark Future Game System
- Added `OPR Grimdark Future` as a supported game system.
- Factions sourced from the official Army Forge "Official books" for Grimdark Future. See [Army Forge Grimdark Future](https://army-forge.onepagerules.com/armyBookSelection?gameSystem=gf).
- Factions are provided primarily in English; French mirrors English where specific translations are not provided.

#### Trench Crusade Game System
- Added `Trench Crusade` as a supported game system.
- Dark fantasy skirmish game set in an alternate World War I where Hell has invaded Earth.
- 23 factions including Heretic, Crusader, and neutral warbands.
- Factions are provided primarily in English; French translations provided where relevant (e.g., Stoßtruppen).

### Stats
- All authenticated users can access a `Stats` page (`/stats`) to explore per-system and per-faction performance.
- Selecting a game system reveals a sortable table of all factions with: faction rating R, uncertainty RD ("High uncertainty" badge), concentration (Herfindahl index in %, "High concentration" badge), total games (including mirrors), unique players, Wins, Losses, Draws, and Win% (mirrors excluded from W/L/D and Win%). The table is sorted by rating R (descending) by default.
- Selecting a faction shows:
  - A "Top players" table listing the 5 players with the most games on that faction (with profile links).
  - A rating-over-time graph: the faction rating with a shaded `± RD` band, and a vertical yellow bar at each balance-patch reset. It uses all competitive games (the tournament-only filter does not apply).
  - A sortable versus table against all factions in the system, with mirror games shown only as a count.
- Two client-side toggles (default ON) hide factions with the "High concentration" and/or "High uncertainty" badge.
- The versus table displays all rows and keeps a `Warning` column for low-reliability matchups (insufficient players or games, one player over-represented); it is not filtered.
- A second toggle recalculates the whole page using tournament games only (global table win rates, versus table, top players and games feed; ratings are unaffected).
- Non-competitive games are excluded from all Stats computations (tables and time series), including when tournament-only mode is enabled.
- Selecting a faction also displays a paginated feed of games played with that faction (10 per page), using the same game card component as the dashboard. Pagination uses Turbo Frames for seamless navigation. The feed respects the tournament-only filter.

#### Epic UK Game System
- Added `Epic UK` as a supported game system with factions sourced from the official Epic UK army lists. See [Epic UK Army Lists](https://epic-uk.co.uk/wp/army-lists/).
- Factions for `Epic UK` are provided in English only; French translations are not required for these factions.

### Tournaments
- Create and browse tournaments by game system and format (open, swiss, elimination)
- Register/unregister and check-in to tournaments
- View tournament rounds and matches; update match results
- Admin actions for the tournament creator: lock registration, generate pairings, close round, finalize
- Tournament games integrate with Elo the same way as casual games

### Email Notifications
- Players receive email notifications for key events (localized EN/FR):
  - Casual Game recorded by someone else: opponent-reported game triggers a mail to the other participant.
  - Swiss round pairings: when a new round is generated, both players in each created match are notified.
  - Tournament match result recorded by someone else: both players are notified; duplicate email from the underlying game creation is avoided.
  - Tournament finalized: all participants receive an email including the Top 3 players by final standings.
- Mails include links to the Tournament or My Dashboard and a link to the contact form for issues.
- Implemented via `UserNotificationMailer` and `UserNotifications::Notifier` with model/controller hooks.

#### Competitive vs Non-competitive Tournaments
- Organizers can mark a tournament as non-competitive. Default is competitive.
- When non-competitive, reported tournament games do not affect ELO.
- The non-competitive flag is copied down to all `Tournament::Match` records and created `Game::Event` records.
- When the tournament's `non_competitive` flag is changed after matches/events have been created, the new value is automatically propagated to all existing matches and game events via an `after_update` callback.
- Scopes exist to filter competitive vs non-competitive on tournaments, matches, and events.

#### Matches not played
- When entering scores (match page, first report or edit, and the Open "add match" modal), the organizer can tick "This match was not played": the match keeps its result and counts for the tournament (standings, pairings, bracket), but is left out of Elo and statistics.
- Stored as `Tournament::Match#not_played`; the match and its `Game::Event` get `non_competitive = tournament.non_competitive || not_played`, so every Elo/Stats filter on `non_competitive` applies. Changing the tournament flag keeps not-played matches non-competitive.
- Only the organizer can set it (the checkbox is hidden and the parameter ignored for participants).
- Toggling it on an already reported match whose Elo was processed enqueues `EloRebuildJob`, which rebuilds the game system's ratings (`Elo::Rebuilder`, also used by `rails elo:rebuild`).

#### Admin Check-in Toggle & Tab Persistence
- The organizer can toggle any participant status between `pending` and `checked_in` from the `Participants` tab, bypassing participant requirements (faction selection or army list submission). This is intended for day-of check-in adjustments.
- The tournaments page persists the selected tab in the URL using the `tab` query parameter and keeps the same tab active after updates and redirects.

#### Cancelled tournaments
- New `cancelled` state for tournaments.
- Cancelled tournaments do not appear in the public index tabs (Accepting, Ongoing, Closed) and are only visible under the creator’s “My tournaments” tab.

#### Overview Tab
- All tournament formats include an Overview tab summarizing key details:
  - Description
  - Dates (start/end)
  - Ranking tie-break strategies (primary and secondary)
  - Whether an army list is required at check-in
- The organizer can edit the tournament Description from the Admin tab and toggle the "Require army list at check-in" option; changes apply immediately (autosaved on blur).

#### Army Lists
- Players can attach an optional army list when submitting a game; visible to the player via a modal from their game card.
- Tournament registrations support an optional army list editable by the participant and the organizer.
- Tournaments can require an army list at check-in; if enabled, players must provide a list before checking in.
- Visibility: before the tournament starts, only the organizer and the owner can view/edit their list. Once the tournament is running or completed, all visitors (including guests) can view lists from the Participants tab, and ranking table “View” links open the list modal for everyone.
- Lock after start: once a tournament is running or completed, players can no longer edit their army list. Only the organizer retains edit access. The show page displays a locked hint to the player, and the controller silently strips any `army_list` param from non-organizer updates.

#### Elimination Bracket
- On lock, elimination tournaments generate a full bracket tree using `Tournament::BracketBuilder` (seeding by conservative rating `R − 2·RD`, power-of-two sizing, byes to top seeds).
- Tree is modeled via `Tournament::Match` with `parent_match_id` and `child_slot`.
- Bracket UI renders from the tree; "Open" link appears only when both players are assigned and the user is eligible.
 - Leaf matches are assigned incremental table numbers at generation for operational/print purposes. The bracket UI does not rely on these numbers but they are available on each match.

#### Post-report Match Edits
- Organizers can edit a match after it has been reported.
- Editing updates the existing `Game::Event` (scores/secondary scores) rather than creating a new event; Elo is therefore not re-applied (use the `elo:rebuild` task if ratings must be recomputed).
- Swiss: if a subsequent round has already been generated, its pairings remain unchanged when editing a previous round.
- Elimination: changing the winner updates the assigned player on the parent match only if that parent match has not been played yet; if the parent has already been reported/played, the bracket remains unchanged.

#### Swiss/Open Tournaments
- Swiss/Open tournaments run in rounds. Closing a round validates all results and generates the next-round pairings from checked-in players (or all registrants if none are checked in).
  - The first round has no result to pair on and uses its own setting, "Pairing strategy for the first round" (`first_round_pairing_strategy_key`):
    - `random_avoid_same_affiliation` (default): random draw that avoids pairing two players sharing an affiliation; when the draw leaves a conflict, players are swapped between pairs (up to 50 iterations) and a same-affiliation pairing is only accepted when no alternative exists.
    - `random`: plain random draw.
  - Subsequent rounds use "Pairing strategy for other rounds" (`pairing_strategy_key`), previously named "Pairing strategy".
  - Default strategy for the other rounds: group players by current points and draw opponents within each group while avoiding repeats when possible.
  - Alternative strategy: pair strictly by current ranking order (Primary and tie-breakers): 1v2, 3v4, ...; if a neighbor pair already played, the generator attempts a one-position shift (1v3 and 2v4) to avoid repeats.
  - **Extended duplicate prevention**: Both strategies now detect duplicate matches after initial pairing and attempt swaps with progressively further pairs to resolve them. A maximum of 50 swap iterations prevents infinite loops. If no valid swap exists (all combinations exhausted), the duplicate is accepted as a fallback.
  - If there is an odd number of players, one player receives a bye for the round, recorded as an immediate win and counted as a played game; byes are assigned among the lowest-scoring eligible players and not given to the same player twice when possible.
  - Generated pairings receive incremental table numbers stored on each `Tournament::Match`. The Swiss pairings page displays the number next to each matchup and sorts matches by table number when present. Top-ranked pairs get the lowest table numbers.
  - Delete the latest round: while a Swiss tournament is running, the organizer sees a "Delete round N" button in the Admin tab as long as no match of the latest round has been played (a result entered or a game recorded; byes do not count). `TournamentsController#destroy_last_round` (`DELETE /tournaments/:id/destroy_last_round`) destroys the round and its matches and reopens the previous round, so "Move to next round" generates it again.

- Standings award 1 point for a win and 0.5 for a draw. The ranking view lists players by the selected primary strategy with tie-breakers applied. The Ranking tab shows Points, Score sum, Strength of Schedule (SoS), and conditionally Secondary score sum. The table includes each player's faction and a link to view their army list if provided. The table is responsive and scrolls horizontally on small screens. The Secondary column appears only when 'Secondary score sum' is selected as the primary or a tie-break strategy. Columns selected as primary or tie-break are highlighted (class `ranking-cell--highlight`, color from the theme token `--highlight-bg`: pale yellow on the base site) to make the applied rules explicit.

- Swiss tournaments support a "Score for bye" setting (integer, default 0) that determines the score value awarded to players receiving a bye. This score is included in their score_sum for tie-breaking and rankings. Organizers can configure this in the Admin tab, and it is displayed in the tournament's Overview tab.

#### Participants tab
- The Participants tab lists Player, Faction, Affiliation and Status columns.
- While registrations are open, a player (and the organizer) can set the affiliation with an autocomplete field: typing suggests existing affiliations, clicking one saves immediately, and typing a new name reveals a "Save" button that creates it. Outside the `registration` state the affiliation is displayed as plain text.

#### Pairing swap (Swiss & Elimination)
- The tournament organizer can adjust pairings for unplayed matches directly from the match page.
- For Swiss, eligible swap targets are players from other unreported matches within the same round.
- For Elimination, eligible swap targets are players from other unreported matches at the same depth level in the bracket (i.e., same round of the tree).
- Swapping is symmetric: selecting a player in the dropdown performs a swap between the two affected matches.
- Security/validation: only the organizer can swap; only pending matches are eligible; swaps are constrained to the same round/depth.
- Byes: in Swiss, swapping with the player who has the bye gives the bye (immediate win) to the other player. In Elimination, the player of a bye leaf is already placed in the next match: when a swap changes who holds the bye, that next match is updated too (`SwapPairing#move_bye_winner_to_parent!`).

#### Open match reporting
- In Open format, the organizer (or any registered participant when allowed) can add games from the Matches panel. The modal lets you select Player A and Player B from registered participants.
- Participant flow: when a normal participant opens the modal, they are preselected as Player A and cannot remove themselves (ensures they report their own match).
- Organizer flow: when the organizer opens the modal and is registered, they are preselected as Player A but can remove themselves to select any other pairing. If the organizer is not registered, no preselection.
- The form uses Stimulus controllers: `player-search` supports selecting two players and `game-form` validates that both players, scores, and factions are provided. Factions are populated dynamically based on the tournament's game system.

- Tie-break strategies in standings:
  - Score sum: sums your reported game scores.
  - Secondary score sum: sums secondary scores across reported games.
  - Strength of Schedule (SoS): average of your opponents' win rates (points / games played). Only finalized matches are counted (pending matches are excluded). Value ranges between 0 and 1. Higher is better.

- Primary ranking strategy for standings is customizable (default: Points). Supported options mirror tie-breakers:
  - Points: win=1, draw=0.5, loss=0
  - Score sum
  - Secondary score sum
  - Strength of Schedule (SoS)
  The Admin tab includes a dropdown for Primary with localized explanations; Overview and Ranking reflect the selected strategy.

### Annual Championship
- A championship page (`/championships`) aggregates results from Swiss and Elimination tournaments completed in a given calendar year.
- Scoring is driven by `config/championship.yml`, which defines tournament "levels" per game system (e.g. "Grand Tournoi", "Local"). Each level specifies placement bonuses (points per rank) and a minimum participation_points for all participants.
- Tournaments have a `championship_level` attribute (set by the organizer in the admin tab). Only tournaments with a championship level and format Swiss/Elimination are eligible.
- `Championship::Config` reads the YAML and provides `levels_for`, `level_for`, `level_names_for` methods.
- `Championship::ScoreCalculator` computes scores based on the tournament's level config: each player gets `level.points_for_rank(their_rank)`.
- Championship scores are stored in `championship_scores` table (per user, per tournament) with `total_points`, `year`, and `game_system_id`.
- Scores are computed automatically when a tournament is finalized via `Championship::ScoreCalculator`.
- A rake task `championship:recalculate[YEAR]` recalculates all scores for a given year (defaults to current year).
- The championship page provides a game system selector, a year selector, a player ranking table (sorted by total points), and a tournament breakdown table (players × tournaments cross-reference).
- The rules box dynamically displays the levels and point distributions for the selected game system.

### Homepage
- Hero section with background image (`public/ork-wallpaper.jpg`), localized subtitle, and button to browse tournaments.
- Authenticated users are redirected to their dashboard, which now includes:
  - a welcome information card under "Hello/Bonjour"
  - quick actions to add a casual game, view personal stats, and join/organize an event.

### Internationalization
- Full support for multiple languages
- English and French translations available
- Language selection via UI

### Game Sites (dedicated domains)
- The same application can be served on extra domains, each locked on a single game system with its own texts and look. The base domain is unchanged.
- `GAME_SITES` environment variable binds domains to site keys: `GAME_SITES="epic.example.com=epic_ferc,other.example.com=other"`. Unset or empty means no game site.
- `config/game_sites.yml` describes each site: `game_system` (name of the `Game::System`), optional `theme`, `icon`, `og_image` (1200x630 link preview image, `public/sites/<key>/og.jpg`), `theme_color` (`<meta name="theme-color">`: accent bar of Discord embeds), `parent_url` (on a game site the nav shows a logo, text `app.logo` falling back to `app.name`, linking to `parent_url` or to the home page). `GameSite.for_host` resolves the request host; `GameSiteScoped` (included in `ApplicationController`) sets `Current.game_site` / `Current.game_system`.
- Texts: any translation key used in views can be overridden per site under `game_sites.<site key>.<key>` (see `config/locales/game_sites.*.yml`); missing keys fall back to the base text (`GameSiteHelper#translate`). Controller flash messages and mails are not overridden.
- Look: `app/assets/stylesheets/themes/<theme>.css` is loaded after `application.css` and overrides the `:root` tokens (colors, fonts, `--hero-image`...). `<body>` carries `data-game-site="<key>"`. Site images go in `public/sites/<key>/`. The `epic_ferc` theme copies the look of https://www.epicarmageddon.fr (the site is served as its subdomain). Themes only override tokens and component styles; the ranking table highlight (`--highlight-bg`) and cell separators (`--table-line`) are tokens so that each theme keeps them readable.
- Sites: `epic_ferc` (dark, gold, look of epicarmageddon.fr), `trench_crusade` (`trench-crusade.eloleague.com`; light pages, black header, blood red, blackletter titles, inspired by https://www.trenchcrusade.fr — we have no rights on its images and fonts, so the hero is drawn in CSS, fonts are Google Fonts and the icon is original) and `confrontation` (`confrontation.eloleague.com`; parchment pages, navy titles, dark textured header, look and images of https://confederation-dragon-rouge.fr, reused with permission).
- Adding a game site: (1) entry in `config/game_sites.yml`, (2) `app/assets/stylesheets/themes/<theme>.css` setting every token of the base `:root` that depends on the palette, including `--highlight-bg`, (3) icon, images and link preview image (`og.jpg`, 1200x630, with `theme_color`) in `public/sites/<key>/`, (4) text overrides in both `config/locales/game_sites.fr.yml` and `.en.yml`, (5) bind the domain in `GAME_SITES` and set `<SITE KEY>_DISCORD_URL`. `test/integration/game_site_themes_test.rb` checks these files exist for every configured site.
- Design rule: any design change must be checked on the base site and on every game site (dark and light themes), and views must not hardcode colors (see `.cursorrules` / `CLAUDE.md`).
- Other game systems do not exist on a game site: game system selectors are hidden (forms keep a hidden single-option select), tournaments, games, stats, championships and profiles are filtered on the site's system, and records of other systems answer 404 (`scope_to_game_site`). New tournaments and casual games are forced to the site's system server side.
- Locale: optional `default_locale` in `config/game_sites.yml` (`epic_ferc`: `fr`) is used when the visitor has not picked a locale (URL or cookie).
- Home: on a game site, `/` renders `pages/game_site_home` for everyone (signed-in players are not redirected to the dashboard), reachable from the nav. It shows a title and intro (`game_site_home.*`, overridable per site), the ongoing and upcoming events as clickable cards (running tournaments whatever their date, then registration tournaments starting today or later, still running by their end date, or without date: date, name, place, organizer, start of the description; ongoing ones — running, or whose dates cover today, `Tournament#in_progress?` — come first with an "Ongoing" badge and the section is then titled "Ongoing and upcoming events"), the top 5 of the latest championship year next to the cards with a link to the full standings, and below a "History" timeline of the 12 latest completed events grouped by year (cards alternating on both sides of a vertical line: name, dates, start of the description, place, organizer). Dates are shown as ranges ("7-8 novembre 2026", `PagesHelper#event_dates`) (`Championship::Standings`, shared with the championships page). The intro links the community Discord from `<SITE KEY>_DISCORD_URL` (e.g. `EPIC_FERC_DISCORD_URL`).
- Sessions and locale cookies are per domain (players sign in again on each domain; accounts are shared). Mails keep linking to the base domain (`APP_HOST`). API and Avo are not scoped.

### Technical Features
- Modern Rails 8.0.1 application
- RuboCop code style enforcement
- Comprehensive test coverage
- Environment variables configuration
- Hotwire for dynamic interactions
- Stimulus for JavaScript functionality
- Responsive design with Tailwind CSS 

### Admin Dashboard (Avo)
- Avo admin dashboard is mounted at `/avo` and is restricted to authenticated Admins only.
- Authentication uses Devise `Admin` model (login/logout only; sign-up and password routes are disabled).
- Avo reads the current admin via `current_admin` and redirects unauthenticated access to `/admins/sign_in`.
- Sign-out link in Avo targets the Admin session destroy path.
- See Avo authentication reference used for setup: Avo 3 Authentication.

- Admin-created users: when creating a User from Avo and leaving password blank, the system auto-generates a secure random password.
- Avo menu hides `Game::Participation` and `Tournament::Round` resources; still accessible via relations.
- Game Events list/show display a participants summary (usernames and scores). Participants are visible as related records.
- ELO-specific Avo resources are removed from the sidebar; ELO data remains in the app but is not navigable via Avo.
- Game Factions index can be sorted by Games played.
- Tournament index shows a Registrations count column.

- Users resource: supports searching by `username` on the index page.
- Users resource: shows related Tournament Registrations and Tournament Matches (as A/B). Editing username/email does not require changing the password; password fields appear only on create (admins creating a user can leave password blank and it will be generated).

- Game Factions resource:
  - Index supports filtering by Game System.
  - `name` is sortable.
  - Displays a read-only "Games played" column showing the number of participations for that faction.
  - Supports selecting multiple factions and deleting them at once via a bulk delete action with confirmation (EN/FR localized).

- Tournament resource:
  - The `find_record` class method is overridden to support slug-based lookups in addition to ID-based lookups.
  - This enables creating tournament registrations and accessing related resources via slug URLs (e.g., when clicking "Add Registration" from a tournament page).
  - Tournament Matches admin edit allows leaving the child slot empty (no forced A/B selection required unless relevant).

- Game Events resource:
  - Shows the associated Tournament on index/show (via direct association or through the linked Tournament Match).

- Elo Ratings resource:
  - Avo sidebar now includes Elo Rankings (EloRating) with RD and last played date. Index is filterable by Game System.
  - Faction Ratings (FactionRating) and Faction Rating Resets resources; faction ratings are filterable by Game System.
  - Game Factions have a "Reset rating deviation (balance patch)" action (RD field, default 150) and list their resets.
  - Game Events, Tournaments, Tournament Matches, and Tournament Registrations are also filterable by Game System in Avo. Matches and Registrations filter via the related Tournament’s Game System.

### API
- A JSON API is available under `/api`, backed by `Api::BaseController` (inherits `ActionController::API`, no CSRF, no authentication).
- `GET /api/championships/:game_system_id/year/:year` — returns the championship standings for the given game system ID and calendar year. Response includes rank, username, total_points, and tournaments_count per player. Returns 404 if the game system is not found.
- `GET /api/tournaments/:game_system_id/finished` — returns completed tournaments for the given game system. Each entry includes name, slug, url, state, format, starts_at, and ends_at. Cancelled tournaments are excluded.
- `GET /api/tournaments/:game_system_id/open` — returns tournaments in registration or running state for the given game system. Same response shape as finished. Cancelled tournaments are excluded.

### Footer & Contact
- A global footer appears on all pages: "Made by Marquis with ❤️. A bug, a suggestion, a new game to add? Write me"
- The "Write me" link opens a one-page contact form with subject and message fields
- Submitting the form sends an email to the configured personal address using Gmail SMTP
- Config via ENV:
  - `GMAIL_USERNAME`: Gmail username
  - `GMAIL_PASSWORD`: Gmail app password
  - `CONTACT_TO_EMAIL`: Personal recipient address