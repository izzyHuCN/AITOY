/* Standalone replica of config.h's threshold-text macro block (lines 110-167),
 * so the preprocessor alone can prove what text each level produces.
 * Build: gcc -E -P -DMILLI=<n> -DLEVEL=<n> thisfile  (host gcc is fine, no IDF needed)
 */
#define DOLL_TOUCH_THRESHOLD_MILLI  MILLI
#define DOLL_TOUCH_SENS_LEVEL       LEVEL

#define DOLL_TOUCH_THRESHOLD        (DOLL_TOUCH_THRESHOLD_MILLI / 1000.0)

#define DOLL_TOUCH_STR_(x)      #x
#define DOLL_TOUCH_STR(x)       DOLL_TOUCH_STR_(x)
#if (DOLL_TOUCH_THRESHOLD_MILLI % 10) == 0
#define DOLL_TOUCH_MILLI_TENS   (DOLL_TOUCH_THRESHOLD_MILLI / 10)
#if DOLL_TOUCH_MILLI_TENS < 10
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.0" DOLL_TOUCH_STR(DOLL_TOUCH_MILLI_TENS)
#else
#define DOLL_TOUCH_THRESHOLD_TEXT  "0." DOLL_TOUCH_STR(DOLL_TOUCH_MILLI_TENS)
#endif
#elif DOLL_TOUCH_THRESHOLD_MILLI < 100
#define DOLL_TOUCH_THRESHOLD_TEXT  "0.0" DOLL_TOUCH_STR(DOLL_TOUCH_THRESHOLD_MILLI)
#else
#define DOLL_TOUCH_THRESHOLD_TEXT  "0." DOLL_TOUCH_STR(DOLL_TOUCH_THRESHOLD_MILLI)
#endif

#define DOLL_TOUCH_SENS_TAG \
    "touch sensitivity: threshold=" DOLL_TOUCH_THRESHOLD_TEXT \
    " (sens level " DOLL_TOUCH_STR(DOLL_TOUCH_SENS_LEVEL) ")"

TAG_IS: DOLL_TOUCH_SENS_TAG
RUN_TIME_VALUE: DOLL_TOUCH_THRESHOLD
