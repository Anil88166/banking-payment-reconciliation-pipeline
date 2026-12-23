"""Compare an exported reconciliation report with the fixed practice cases."""
import argparse
import csv
from pathlib import Path
from decimal import Decimal, InvalidOperation

# Keys are payment IDs. Values are (ledger INR, statement INR, classification).
COMMON = {
    "P101": (500, 500, "MATCHED"),
    "P102": (500, 500, "MATCHED"),
    "P199": (None, 600, "PARTNER_ONLY"),
}
SNAPSHOTS = {
    1: {**COMMON, "P103": (900, 850, "AMOUNT_MISMATCH"), "P104": (700, None, "LEDGER_ONLY")},
    2: {**COMMON, "P103": (900, 900, "MATCHED"), "P104": (700, 700, "MATCHED"),
        "P105": (450, 450, "MATCHED"), "P107": (300, None, "LEDGER_ONLY")},
}
FIELDS = {"payment_id", "ledger_inr", "partner_inr", "result"}


def amount(value):
    value = value.strip()
    if value.upper() in ("", "NULL", "\\N"):
        return None
    number = Decimal(value)
    if not number.is_finite() or number != number.to_integral_value():
        raise ValueError("Use whole INR or null.")
    return int(number)


def check(batch, path):
    files = sorted(path.glob("*.csv")) if path.is_dir() else [path]
    if not files:
        raise ValueError("Supply a CSV file or folder of Spark CSV parts.")
    got = {}
    for file in files:
        with file.open("r", encoding="utf-8-sig", newline="") as stream:
            reader = csv.DictReader(stream)
            if set(reader.fieldnames or []) != FIELDS or len(reader.fieldnames)!=4:
                raise ValueError("Use exactly these headers: payment_id,ledger_inr,partner_inr,result")
            for row in reader:
                if None in row or None in row.values():
                    raise ValueError("Wrong column count in row "+str(reader.line_num))
                key = row["payment_id"].strip()
                if key in got:
                    raise ValueError("More than one row for "+key)
                got[key] = (amount(row["ledger_inr"]), amount(row["partner_inr"]), row["result"].strip())
    wanted = SNAPSHOTS[batch]
    bad = [k for k in sorted(set(got)|set(wanted)) if got.get(k) != wanted.get(k)]
    if bad:
        raise ValueError("Recheck presence, amounts and result for "+", ".join(bad))
    print(f"PASS | Snapshot {batch} | {len(got)} unique payments | IDs, amounts and classifications agree")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("batch", type=int, choices=(1, 2))
    parser.add_argument("path", type=Path)
    args = parser.parse_args()
    try:
        check(args.batch, args.path)
    except (ValueError, InvalidOperation, OSError, csv.Error) as exc:
        raise SystemExit(f"CHECK FAILED | {exc}")
