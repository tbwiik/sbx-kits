# shellcheck shell=sh
# Sourced before every bash command, after _sbx_ert_addresses is set to a
# space-separated list of this sandbox's own addresses. Adds each address to
# both NO_PROXY and no_proxy unless that variable already lists it, so
# sourcing it repeatedly changes nothing.
for _sbx_ert_address in ${_sbx_ert_addresses:-}; do
  case ",${NO_PROXY:-}," in
    *",$_sbx_ert_address,"*) ;;
    *) NO_PROXY="${NO_PROXY:+$NO_PROXY,}$_sbx_ert_address" ;;
  esac
  case ",${no_proxy:-}," in
    *",$_sbx_ert_address,"*) ;;
    *) no_proxy="${no_proxy:+$no_proxy,}$_sbx_ert_address" ;;
  esac
done
export NO_PROXY no_proxy
unset _sbx_ert_address _sbx_ert_addresses
