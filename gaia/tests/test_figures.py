"""Every figure: it renders, it is big enough to project, and a rerun gives the same bytes."""

import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "search/data/gaia"
SEARCH_SRC = ROOT / "search/src"


def run(script, *args, src=ROOT / "src"):
    result = subprocess.run([sys.executable, str(src / script), *map(str, args)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    return result


def candidates_csv(tmp_path):
    out = tmp_path / "candidates.csv"
    run("select_candidates.py", "--binaries", DATA / "binary_masses.csv",
        "--heavy-cut", "above_5_msun", "--dark-cut", "below_0_2",
        "--darkness-evidence", "measured_flux_ratio", "--out", out, src=SEARCH_SRC)
    return out


def test_candidate_search(tmp_path):
    candidates = candidates_csv(tmp_path)
    pngs = []
    for name in ("a.png", "b.png"):
        run("plot_candidate_search.py", "--candidates", candidates,
            "--counts", DATA / "binary_mass_counts.csv", "--cuts", SEARCH_SRC / "cuts.py",
            "--heavy-cut", "above_5_msun",
            "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 1600
    assert pngs[0].read_bytes() == pngs[1].read_bytes()


RESULTS = ROOT / "results"


def test_distances_and_their_tension(tmp_path):
    out = tmp_path / "distances.json"
    run("distances.py", "--fit", RESULTS / "baseline/orbit_fit.json",
        "--catalogue", RESULTS / "star_catalogue.csv", "--out", out)
    import json
    d = json.loads(out.read_text())
    assert set(d["parallax_mas"]) == {"uncalibrated", "calibrated", "orbital"}
    assert d["tension_sigma"]["uncalibrated_vs_orbital"] < -1.0   # face value: farther than the orbit says
    assert abs(d["tension_sigma"]["calibrated_vs_orbital"]) < 1.0


def test_distance_check(tmp_path):
    dist = tmp_path / "distances.json"
    run("distances.py", "--fit", RESULTS / "baseline/orbit_fit.json",
        "--catalogue", RESULTS / "star_catalogue.csv", "--out", dist)
    masses = [RESULTS / u / "companion_mass.json"
              for u in ("face_value_parallax", "calibrated_parallax", "baseline")]
    pngs = []
    for name in ("a.png", "b.png"):
        run("plot_distance_check.py", "--distances", dist, "--masses", *masses, "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 1600
    assert pngs[0].read_bytes() == pngs[1].read_bytes()


def test_sky_view(tmp_path):
    pngs = []
    for name in ("a.jpg", "b.jpg"):
        run("plot_sky_view.py", "--field", RESULTS / "star_field.jpg",
            "--windows", RESULTS / "star_windows.vot", "--positions", RESULTS / "star_positions.csv",
            "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 2000
    assert pngs[0].read_bytes() == pngs[1].read_bytes()


def test_wobble_points_follow_the_orbit():
    import json
    import numpy as np
    from gaia_io import read_positions
    from plot_wobble import orbit_xy, wobble_points
    p = json.loads((RESULTS / "baseline/orbit_fit.json").read_text())["parameters"]
    t, theta, east, north = wobble_points(read_positions(RESULTS / "star_positions.csv"), p)
    assert len(t) == 50
    x, y = orbit_xy(t, p)
    assert np.median(np.hypot(east - x, north - y)) < 0.3   # mas: each pass sits on its orbit


def test_wobble(tmp_path):
    pngs = []
    for name in ("a.png", "b.png"):
        run("plot_wobble.py", "--positions", RESULTS / "star_positions.csv",
            "--fit", RESULTS / "baseline/orbit_fit.json", "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 1500
    assert pngs[0].read_bytes() == pngs[1].read_bytes()


def test_mass_gap(tmp_path):
    rows = [f"{route}={RESULTS / u / 'companion_mass.json'}" for route, u in
            [("uncalibrated", "face_value_parallax"), ("calibrated", "calibrated_parallax"),
             ("orbital", "baseline")]]
    pngs = []
    for name in ("a.png", "b.png"):
        run("plot_mass_gap.py", "--black-holes", RESULTS / "dr4_black_holes.csv",
            "--candidates", ROOT / "search/results/baseline/candidates.csv",
            *[a for r in rows for a in ("--row", r)], "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 2000
    assert pngs[0].read_bytes() == pngs[1].read_bytes()


def test_positions_obey_kepler():
    import numpy as np
    from animate_orbit import positions
    from orbit import eccentric_anomaly
    P, e, a, n = 7.0, 0.49, 12.3, 96
    x, y = positions(P, e, a, n)
    E = eccentric_anomaly(2 * np.pi * np.arange(n) / n, e)
    assert np.allclose(np.hypot(x, y), a * (1 - e * np.cos(E)), atol=1e-9)


def test_orbit_animation(tmp_path):
    gifs = []
    for name in ("a.gif", "b.gif"):
        run("animate_orbit.py", "--fit", RESULTS / "baseline/orbit_fit.json",
            "--mass", RESULTS / "baseline/companion_mass.json", "--out", tmp_path / name)
        gifs.append(tmp_path / name)
    with Image.open(gifs[0]) as image:
        assert image.n_frames == 96 and image.size == (720, 720)
    assert gifs[0].read_bytes() == gifs[1].read_bytes()


def test_orbit_parameters_table(tmp_path):
    import csv
    out = tmp_path / "orbit.csv"
    run("table_orbit.py", "--fit", RESULTS / "baseline/orbit_fit.json", "--out", out)
    rows = {r["parameter"]: r for r in csv.DictReader(open(out))}
    assert set(rows) >= {"period", "eccentricity", "a0", "K", "parallax_orbital"}
    assert 2400 < float(rows["period"]["median"]) < 2750
    assert float(rows["period"]["-1σ"]) < float(rows["period"]["median"]) < float(rows["period"]["+1σ"])
    first = out.read_bytes()
    run("table_orbit.py", "--fit", RESULTS / "baseline/orbit_fit.json", "--out", out)
    assert out.read_bytes() == first


def test_masses_table(tmp_path):
    import csv
    dist = tmp_path / "distances.json"
    run("distances.py", "--fit", RESULTS / "baseline/orbit_fit.json",
        "--catalogue", RESULTS / "star_catalogue.csv", "--out", dist)
    pairs = [("orbital", "baseline"), ("calibrated", "calibrated_parallax"),
             ("uncalibrated", "face_value_parallax")]
    args = [a for route, u in pairs for a in ("--row", f"{route}={RESULTS / u / 'companion_mass.json'}")]
    out = tmp_path / "masses.csv"
    run("table_masses.py", "--distances", dist, *args, "--out", out)
    rows = {r["route"]: r for r in csv.DictReader(open(out))}
    assert list(rows) == ["orbital", "calibrated", "uncalibrated"]
    for r in rows.values():
        assert float(r["-1σ"]) < float(r["m2_msun"]) < float(r["+1σ"])
        assert 0 <= int(r["heavier_than_bh3_pct"]) <= 100
    assert rows["orbital"]["tension_sigma"] == ""
    assert float(rows["uncalibrated"]["m2_msun"]) > float(rows["calibrated"]["m2_msun"])


def test_ground_comparison(tmp_path):
    import csv
    bh = tmp_path / "bh.csv"
    rows = list(csv.DictReader(open(RESULTS / "dr4_black_holes.csv")))
    for r in rows:
        r.setdefault("period_error", "3.5")   # until the refetched table carries it
    with open(bh, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    pngs = []
    for name in ("a.png", "b.png"):
        run("plot_ground_comparison.py", "--fit", RESULTS / "baseline/orbit_fit.json",
            "--mass", RESULTS / "baseline/companion_mass.json", "--black-holes", bh,
            "--out", tmp_path / name)
        pngs.append(tmp_path / name)
    with Image.open(pngs[0]) as image:
        assert image.width >= 1800
    assert pngs[0].read_bytes() == pngs[1].read_bytes()
