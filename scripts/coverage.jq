def coverage($dir):
  [.data[].files[] | select(.filename | startswith($dir + "/Sources/")) | .summary.lines]
  | (map(.count) | add) as $total
  | (map(.covered) | add) as $covered
  | if $total > 0 then
      {percent: ($covered * 100 / $total), counts: "(\($covered)/\($total))"}
    else error("No source lines in coverage report") end;

def rounded: . * 100 | round / 100;

(.[0] | coverage($root)) as $pr
| "\($pr.percent | rounded)% \($pr.counts)" as $current
| if length == 1 then "Line coverage: \($current)"
  else
    (.[1] | coverage($root + "/base")) as $base
    | ($pr.percent - $base.percent | rounded) as $delta
    | "| Base | PR merge | Change (percentage points) |",
      "| ---: | ---: | ---: |",
      "| \($base.percent | rounded)% | \($current) | \(if $delta > 0 then "+" else "" end)\($delta) pp |"
  end
