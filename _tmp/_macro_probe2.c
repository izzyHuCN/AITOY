#define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI 8
#define CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL 4
#ifndef CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI
#define DOLL_TOUCH_THRESHOLD_MILLI  60
#else
#define DOLL_TOUCH_THRESHOLD_MILLI  CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI
#endif
#define DOLL_TOUCH_THRESHOLD        (DOLL_TOUCH_THRESHOLD_MILLI / 1000.0)
#define DOLL_TOUCH_HEAVY_THRESHOLD  (0.25)

#ifndef CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL
#define DOLL_TOUCH_SENS_LEVEL       0
#else
#define DOLL_TOUCH_SENS_LEVEL       CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL
#endif

/* Timing knobs (Kconfig defaults = the values the driver component uses itself, so
 * a build without them is bit-for-bit what it was before). See the help text of
 * ESP_SPOT_TOUCH_CHARGE_TIMES / ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS. */
#ifndef CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES
#define DOLL_TOUCH_CHARGE_TIMES     234
#else
#define DOLL_TOUCH_CHARGE_TIMES     CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES
#endif
#ifndef CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS
#define DOLL_TOUCH_SAMPLE_PERIOD_MS 11
#else
#define DOLL_TOUCH_SAMPLE_PERIOD_MS CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS
#endif

/* Compile-time text of the threshold, for the boot log and for the build scripts.
 * A literal (0.008 / 0.015 / 0.035 / 0.06) so the .bin carries the value in plain
 * text and build-test-sens.bat / the batch burner can prove that the level they
 * wanted is really the level inside the file. A printf format string on its own
 * contains no number - the value would only appear at run time, on the wire.
 *
 * Why a table of literals and NOT the obvious "0." + stringify(milli/10): the
 * preprocessor's # stringifies its argument WITHOUT evaluating it (only #if
 * evaluates arithmetic), so that spelling produced the text "(60 / 10)" for the
 * 0.06 doll and "0.08" for the 0.008 one - a wrong number baked into the .bin,
 * which the level-4 self-check would then rightly refuse. Verified with the real
 * preprocessor before writing this table.
 *
 * An unlisted value must NOT silently claim to be something it is not. The
 * fallback is deliberately free of '%' (this text ends up inside a printf format
 * string, where a stray % would eat the arguments that follow); the real number
 * still shows up in the same log line via the caller's %.3f. */
#if DOLL_TOUCH_THRESHOLD_MILLI == 8
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.008"
#elif DOLL_TOUCH_THRESHOLD_MILLI == 15
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.015"
#elif DOLL_TOUCH_THRESHOLD_MILLI == 35
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.035"
#elif DOLL_TOUCH_THRESHOLD_MILLI == 60
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.06"
#else
#define DOLL_TOUCH_THRESHOLD_TEXT  "<unlisted>"
#endif

#define DOLL_TOUCH_STR_(x)      #x
#define DOLL_TOUCH_STR(x)       DOLL_TOUCH_STR_(x)

/* One line, printed at boot and greppable inside the .bin:
 *     touch sensitivity: threshold=0.035 (sens level 2)
 * The %d/%.3f values that follow it are the real numbers. */
#define DOLL_TOUCH_SENS_TAG \
    "touch sensitivity: threshold=" DOLL_TOUCH_THRESHOLD_TEXT \
    " (sens level " DOLL_TOUCH_STR(DOLL_TOUCH_SENS_LEVEL) ")"

TAG: DOLL_TOUCH_SENS_TAG
VAL: DOLL_TOUCH_THRESHOLD
