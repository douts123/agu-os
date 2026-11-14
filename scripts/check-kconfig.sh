#!/bin/bash
# check-kconfig.sh <.config>  - fail unless every line of
# config/kernel-required.config is present in the given kernel config.
. "$(dirname "$0")/common.sh"
cfg=$1
fail=0
while IFS= read -r line; do
	case "$line" in
		"# CONFIG_"*" is not set")
			opt=${line#\# }; opt=${opt%% *}
			if grep -q "^$opt=" "$cfg"; then
				echo "FAIL  $line   (have: $(grep "^$opt=" "$cfg"))"; fail=1
			else
				echo "ok    $line"
			fi ;;
		CONFIG_*=*)
			if grep -qxF "$line" "$cfg"; then
				echo "ok    $line"
			else
				opt=${line%%=*}
				echo "FAIL  $line   (have: $(grep -E "^(# )?$opt[= ]" "$cfg" || echo 'absent'))"; fail=1
			fi ;;
	esac
done < "$REPO/config/kernel-required.config"
[ "$fail" = 0 ] || die "required kernel options did not stick in $cfg"
echo "all required options present in $cfg"
