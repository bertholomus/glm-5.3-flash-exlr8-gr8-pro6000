# The recipe's TUNE and MENTAT knobs translated into gr8 launcher options, sourced by entrypoint.sh and bin/gr8.
#   TUNE=quality:           full 3-bit K3 routed experts (VARIANT=k3, 3.00 bpw, Strata 90.2% hot-expert VRAM hit rate,
#                           1M context, SESS=4, DFlash2).
#   TUNE=speed (default):   bit201 routed experts (VARIANT=bit201, 2.01 bpw, measured 91.8% of expert slabs in VRAM, ~3x
#                           faster decode and prefill, 1M context, SESS=4, DFlash2).
#   TUNE=max-quality:       full 4-bit K4 routed experts (VARIANT=k4, 4.00 bpw, 47.6% VRAM + 77.5 GiB pinned host RAM;
#                           requires >= 128 GiB host RAM).
# An explicit VARIANT in .env always wins over TUNE.
case "${TUNE:-speed}" in
  quality)     VARIANT=${VARIANT:-k3} ;;
  speed)       VARIANT=${VARIANT:-bit201} ;;
  max-quality) VARIANT=${VARIANT:-k4} ;;
  *) echo "TUNE=$TUNE: want speed (the default), quality or max-quality (README.md, \"Pick what to prioritize\")" >&2; exit 2 ;;
esac
export VARIANT

case "${MENTAT:-0}" in
  0) unset MENTAT; export PEERS=${PEERS:-127.0.0.1} ;;
  1) unset PEERS; export MENTAT=localhost ;;
  localhost) unset PEERS ;;
  *) echo "MENTAT=$MENTAT: want 0 (this box alone) or 1 (register with the mentat cluster)" >&2; exit 2 ;;
esac

# gr8 takes GLM-5.3-Flash's k2, k3 and k4 by name, and any other manifest of the release as a path.
hf='^https://huggingface\.co/([^/@]+)/([^/@]+)@([0-9a-f]{40})$'
if [[ ${VARIANT:-} && $VARIANT != k[234] && $VARIANT != */* ]]; then
  if [[ ${MODEL:-} =~ $hf ]]; then
    export VARIANT=${MODEL_CACHE:-/var/lib/gr8/cache}/hf/${BASH_REMATCH[1]}--${BASH_REMATCH[2]}/${BASH_REMATCH[3]}/manifests/exlr8-manifest-$VARIANT.json
  elif [[ -n ${MODEL:-} && -f ${MODEL}/manifests/exlr8-manifest-$VARIANT.json ]]; then
    export VARIANT=${MODEL}/manifests/exlr8-manifest-$VARIANT.json
  fi
fi
unset hf
