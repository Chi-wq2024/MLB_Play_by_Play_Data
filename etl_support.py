"""Shared streaming filter used by the existing Play and batting notebooks."""
from pathlib import Path
import tempfile


def filter_period_csvs(input_paths, output_dir, periods, *, selected_columns,
                      string_columns, prefix, chunk_size=100_000):
    import pandas as pd
    paths = [Path(p).resolve() for p in input_paths]
    if not paths or len(paths) != len(set(paths)):
        raise ValueError("Input sources must be nonempty and unique.")
    for path in paths:
        if not path.is_file():
            raise FileNotFoundError(path)
    periods = [tuple(period) for period in periods]
    if len(periods) != len(set(periods)) or any(a > b for a, b in periods):
        raise ValueError("Invalid or duplicate study periods.")
    if any(max(a,c) <= min(b,d) for i,(a,b) in enumerate(periods)
           for c,d in periods[i+1:]):
        raise ValueError("Study periods must not overlap.")
    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    outputs = {period: output_dir / f"{prefix}_{period[0]}_{period[1]}.csv" for period in periods}
    counts = {period: 0 for period in periods}
    years_seen = set()
    total = 0
    # Failed input scans do not delete/replace previous successful intermediate files.
    with tempfile.TemporaryDirectory(prefix="filter_", dir=output_dir) as temp:
        staged = {period: Path(temp) / output.name for period, output in outputs.items()}
        for source in paths:
            for chunk in pd.read_csv(source, usecols=selected_columns,
                                     dtype={c: "string" for c in string_columns},
                                     chunksize=chunk_size):
                total += len(chunk)
                years = pd.to_numeric(chunk["date"].astype("string").str[:4], errors="coerce")
                regular = chunk["gametype"].eq("regular").fillna(False)
                for period, output in staged.items():
                    keep = regular & years.between(*period)
                    filtered = chunk.loc[keep]
                    if filtered.empty:
                        continue
                    years_seen.update(years.loc[keep].dropna().astype(int))
                    filtered.to_csv(output, mode="a", header=not output.exists(), index=False)
                    counts[period] += len(filtered)
        expected_years = {year for start,end in periods for year in range(start,end+1)}
        if years_seen != expected_years:
            raise ValueError(f"Missing eligible regular-season records for years: {sorted(expected_years-years_seen)}")
        for period, path in staged.items():
            path.replace(outputs[period])
    print("Source files:", len(paths))
    print("Total rows scanned:", total)
    for period, count in counts.items():
        print(f"{period[0]}–{period[1]}: {count:,} rows → {outputs[period]}")
    return outputs
