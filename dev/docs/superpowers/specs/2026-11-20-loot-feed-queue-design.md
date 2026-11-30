# Loot Feed Queue and Layout Design

## Intent

Let players choose how many loot rows are visible, preserve overflow in a FIFO
queue, and make each row's lifetime and mirrored layout easier to read.

## Chosen design

- Add a **Visible frames** slider from 1 to 10, defaulting to the current six.
  Keep overflow as lightweight queued data rather than hidden UI frames. Repeated
  items merge by item ID in both the visible list and queue.
- Start a row's display timer when it becomes visible. A queued row therefore
  receives its full configured duration when promoted. Lowering the visible-row
  limit moves overflow into the queue instead of discarding it.
- Add a **Left / Right** layout selector. Right mirrors icon placement and text
  alignment, reverses the RPG gradient, and reverses the timer-line direction.
  Keep the existing **Grow upward** checkbox as a separate vertical setting.
- Use a short 0.12-second fade-in and a 1-second fade-out. Add a thin, quality-
  colored progress line at the bottom of each visible row; it drains during the
  display duration and is empty during the fade-out.
- Color the numeric gold, silver, and copper portions of money details with
  their usual denomination colors.

## Approaches considered

- **Data queue (chosen):** Only visible rows need UI frames. Pending entries are
  small records, which avoids constructing a hidden frame for every queued item
  and lets their timer begin exactly when shown.
- **Hidden frame queue:** Create and retain a full UI row for each pending item.
  This keeps rendering work out of promotion, but creates unnecessary UI frames
  for items that may wait a long time.

## Scope

Update `Modules/LootFeed.lua`, `Modules/LootFeedStyles.lua`, and the Loot Feed
Edit Mode settings. Preserve the existing quality filter, duration control,
sample rows, localized item/Honor/reputation event parsing, and same-item
quantity merging. Do not add per-quality durations or separate category
toggles.
