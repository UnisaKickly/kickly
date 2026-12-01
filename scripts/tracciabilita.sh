#!/usr/bin/env bash
# =============================================================================
# Tabella di tracciabilita' "test case -> test" (linee guida "Agentic
# Workflow": tracciabilita' dal caso d'uso al test e metrica "test case
# coperti"). Legge gli id TC_<g>.<f>_<n> da docs/test/C12_TCS.md e cerca nei
# test Dart un test il cui nome contiene l'id in minuscolo con il punto
# sostituito da "_" (es. TC_3.2_5 -> tc_3_2_5_...).
# Uso: ./scripts/tracciabilita.sh   (stampa una tabella Markdown)
# In CI l'output finisce nel riepilogo del run. Non fa fallire la build.
# =============================================================================
set -euo pipefail

tcs="docs/test/C12_TCS.md"

echo "### Tracciabilita' test case -> test"
echo
if [ ! -f "$tcs" ]; then
  echo "Manca $tcs: niente da tracciare."
  exit 0
fi

# Id univoci dei test case (ordinati per gestione, funzionalita' e numero).
ids=$(grep -oE 'TC_[0-9]+\.[0-9]+_[0-9]+' "$tcs" | sort -t_ -k2,2V -k3,3n -u || true)

echo "| Funzionalita' | Test case | Con test | Test case senza test |"
echo "|---|---|---|---|"
tot_all=0
cov_all=0
for gf in $(echo "$ids" | sed -E 's/^TC_([0-9]+\.[0-9]+)_[0-9]+$/\1/' | sort -uV); do
  tot=0
  cov=0
  miss=()
  for id in $(echo "$ids" | grep -E "^TC_${gf//./\\.}_[0-9]+$"); do
    tot=$((tot + 1))
    # TC_3.2_5 -> tc_3_2_5. Il confine finale evita che tc_3_2_1 conti
    # per tc_3_2_10.
    nome=$(echo "$id" | tr '[:upper:]' '[:lower:]' | tr '.' '_')
    if [ -d test ] && grep -rqiE --include='*.dart' -- "${nome}([^0-9]|\$)" test; then
      cov=$((cov + 1))
    else
      miss+=("${id#TC_}")
    fi
  done
  tot_all=$((tot_all + tot))
  cov_all=$((cov_all + cov))
  echo "| $gf | $tot | $cov | ${miss[*]:-nessuno} |"
done
echo
echo "Totale: $cov_all test case con test su $tot_all."
