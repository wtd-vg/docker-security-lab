#!/usr/bin/env python3
"""
6A — parse Trivy / Grype / Docker Scout / Syft output into a comparison table.

    python3 -I parse_results.py [results_dir]

Key correctness points (per review):
  * a MISSING or FAILED scan is reported as "N/A", never as 0 vulnerabilities
    (compare.sh writes a <scanner>-<image>.rc exit-code file for each scan);
  * Scout SARIF severity is taken from `security-severity` so CRITICAL is kept
    distinct from HIGH where the data allows;
  * Syft gives an SBOM package count so the comparison is not vuln-only.

Standard library only. Run with -I since it reads scanner JSON (untrusted).
"""
import csv
import json
import os
import sys
from collections import defaultdict

SEV = ["CRITICAL", "HIGH", "MEDIUM", "LOW", "UNKNOWN"]


def _load(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except Exception:
        return None


def _ran(rdir, scanner, img):
    """True only if the scan actually ran successfully (rc file == 0)."""
    rc = os.path.join(rdir, f"{scanner}-{img}.rc")
    try:
        with open(rc, encoding="utf-8") as fh:
            return fh.read().strip() == "0"
    except Exception:
        return False


def trivy_cves(doc):
    out = defaultdict(set)
    for res in (doc or {}).get("Results", []) or []:
        for v in res.get("Vulnerabilities", []) or []:
            out[(v.get("Severity") or "UNKNOWN").upper()].add(v.get("VulnerabilityID"))
    return out


def grype_cves(doc):
    out = defaultdict(set)
    for m in (doc or {}).get("matches", []) or []:
        sev = (m.get("vulnerability", {}).get("severity") or "UNKNOWN").upper()
        out[sev].add(m.get("vulnerability", {}).get("id"))
    return out


def _sarif_sev(result, rules):
    # Prefer numeric security-severity (0-10) from the rule; fall back to level.
    rid = result.get("ruleId")
    rule = rules.get(rid, {})
    ss = (rule.get("properties", {}) or {}).get("security-severity")
    try:
        v = float(ss)
        if v >= 9.0: return "CRITICAL"
        if v >= 7.0: return "HIGH"
        if v >= 4.0: return "MEDIUM"
        return "LOW"
    except (TypeError, ValueError):
        return {"error": "HIGH", "warning": "MEDIUM", "note": "LOW"}.get(result.get("level", ""), "UNKNOWN")


def scout_cves(doc):
    out = defaultdict(set)
    for run in (doc or {}).get("runs", []) or []:
        rules = {r.get("id"): r for r in run.get("tool", {}).get("driver", {}).get("rules", []) or []}
        for r in run.get("results", []) or []:
            key = r.get("ruleId") or r.get("message", {}).get("text", "")
            out[_sarif_sev(r, rules)].add(key)
    return out


def syft_pkg_count(doc):
    return len((doc or {}).get("artifacts", []) or [])


def counts(cve_map):
    return {s: len(cve_map.get(s, set())) for s in SEV}


def chl(c):
    return "N/A" if c is None else f"{c['CRITICAL']}/{c['HIGH']}/{c['MEDIUM']}/{c['LOW']}"


def main():
    rdir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "results")
    if not os.path.isdir(rdir):
        print(f"no results dir: {rdir} (run compare.sh first)"); return 1

    images = set()
    for f in os.listdir(rdir):
        for pre in ("trivy-", "grype-", "scout-", "syft-"):
            if f.startswith(pre) and not f.endswith(".rc"):
                images.add(f[len(pre):].rsplit(".", 1)[0])
    images = sorted(images)

    rows = []
    for img in images:
        tv = counts(trivy_cves(_load(os.path.join(rdir, f"trivy-{img}.json")))) if _ran(rdir, "trivy", img) else None
        gr = counts(grype_cves(_load(os.path.join(rdir, f"grype-{img}.json")))) if _ran(rdir, "grype", img) else None
        sc = counts(scout_cves(_load(os.path.join(rdir, f"scout-{img}.sarif")))) if _ran(rdir, "scout", img) else None
        pk = syft_pkg_count(_load(os.path.join(rdir, f"syft-{img}.json"))) if _ran(rdir, "syft", img) else None

        # Trivy vs Grype agreement on CRITICAL+HIGH CVE IDs (only if both ran).
        agree = "N/A"
        if _ran(rdir, "trivy", img) and _ran(rdir, "grype", img):
            tset = set(); gset = set()
            tdoc = trivy_cves(_load(os.path.join(rdir, f"trivy-{img}.json")))
            gdoc = grype_cves(_load(os.path.join(rdir, f"grype-{img}.json")))
            tset = tdoc.get("CRITICAL", set()) | tdoc.get("HIGH", set())
            gset = gdoc.get("CRITICAL", set()) | gdoc.get("HIGH", set())
            union = tset | gset
            agree = f"{100*len(tset & gset)//len(union)}%" if union else "n/a (0)"
        rows.append((img, tv, gr, sc, pk, agree))

    md = ["# Scanner comparison (6A)\n",
          "Counts are C/H/M/L vulnerabilities. `N/A` = scan did not run/failed (NOT zero). "
          "Agreement = Trivy∩Grype ÷ Trivy∪Grype on CRITICAL+HIGH CVE IDs. See manifest.txt for versions/digests.\n",
          "| Image | Trivy C/H/M/L | Grype C/H/M/L | Scout C/H/M/L | SBOM pkgs | Trivy∩Grype (C+H) |",
          "|---|---|---|---|---:|---:|"]
    for img, tv, gr, sc, pk, agree in rows:
        md.append(f"| `{img}` | {chl(tv)} | {chl(gr)} | {chl(sc)} | {'N/A' if pk is None else pk} | {agree} |")
    md_text = "\n".join(md) + "\n"
    print(md_text)
    with open(os.path.join(rdir, "comparison.md"), "w", encoding="utf-8") as fh:
        fh.write(md_text)

    with open(os.path.join(rdir, "comparison.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["image", "scanner", "ran", *SEV])
        for img in images:
            for name in ("trivy", "grype", "scout"):
                ran = _ran(rdir, name, img)
                ext = "sarif" if name == "scout" else "json"
                fn = {"trivy": trivy_cves, "grype": grype_cves, "scout": scout_cves}[name]
                c = counts(fn(_load(os.path.join(rdir, f"{name}-{img}.{ext}")))) if ran else {s: "" for s in SEV}
                w.writerow([img, name, ran, *[c[s] for s in SEV]])
    print(f"wrote comparison.md and comparison.csv to {rdir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
