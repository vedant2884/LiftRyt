"""Every rolling-window size and insight-rule threshold the analytics
engine uses, named and centralized here — tuning one is a one-line change
in one file, never a hunt through `analytics_service.py`. Nothing here is
environment-configurable infrastructure (that's `app/core/config.py`);
these are product/analytics decisions, versioned with the code that
implements them.
"""

# --- Trend windows -----------------------------------------------------
TREND_WEEKS = 8
"""How far back the Insights weekly charts (volume, sessions) reach."""

COMPARISON_WINDOW_WEEKS = 4
"""The rolling "current" window used for every vs.-last-period comparison
(consistency delta, volume delta, muscle balance) — deliberately a
rolling window, not a calendar month, so a comparison made on the 3rd of
a month isn't distorted by an artificially short "current" period.
"""

# --- Strength-change / plateau detection (per exercise) ----------------
STRENGTH_CHANGE_LOOKBACK_WEEKS = 6
IMPROVING_MIN_SESSIONS = 3
IMPROVING_THRESHOLD_PCT = 5.0

PLATEAU_MIN_SESSIONS = 4
PLATEAU_MIN_WEEKS = 3
PLATEAU_TOLERANCE_PCT = 2.0
PLATEAU_ACTIVE_WINDOW_WEEKS = 2
"""An exercise can only be "plateaued," not just abandoned — it must have
been trained within this many weeks of now.
"""

# --- Frequency-drop detection (muscle group) ----------------------------
FREQUENCY_DROP_THRESHOLD_PCT = 50.0

# --- Feed / list sizes ---------------------------------------------------
RECENT_PRS_LIMIT = 5
MOVERS_LIMIT = 3
PROGRESS_TIMELINE_LIMIT = 20
STORY_INSIGHTS_LIMIT = 5
