/// Minimum interval between public TGS status requests.
#define TGS_STATUS_THROTTLE (3 SECONDS)

/// One-shot marker stored in the TGS shared data directory across round reboots.
#define RUCM_TGS_ROUND_REBOOT_MARKER "data/rucm_tgs_round_reboot.txt"
/// Maximum age of a round reboot marker in Unix seconds.
#define RUCM_TGS_ROUND_REBOOT_MARKER_MAX_AGE (30 * 60)
