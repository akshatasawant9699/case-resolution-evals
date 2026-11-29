"""Turn spec/seeds/data/*.json plus every spec/tasks/*.yaml fixture into Bulk API upsert CSVs.

Output goes to agentforce/scripts/data/csv/ (git-ignored). Each CSV is keyed by an external id
and points at its parent by external id too, so loading is an idempotent upsert:
  Contact (Store_Customer_Id__c) -> Store_Order__c -> Store_Order_Item__c
  -> Store_Return__c / Store_Refund__c -> Case (Store_Case_Id__c)

Run from the repo root:  uv run --project open-stack python agentforce/scripts/data/build_csv.py
"""

import csv
import glob
import json
import sys
from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parents[3]
SEEDS = REPO / "spec" / "seeds" / "data"
TASKS = REPO / "spec" / "tasks"
OUT = Path(__file__).resolve().parent / "csv"

# v0 case status -> Salesforce Case.Status (must match StoreAgentUtil.CASE_STATUS_TO_SALESFORCE)
CASE_STATUS = {"open": "New", "pending": "On Hold", "escalated": "Escalated", "resolved": "Closed"}


def load_rows():
    tables = {name: json.loads((SEEDS / f"{name}.json").read_text())
              for name in ["customers", "orders", "order_items", "returns", "refunds", "cases"]}
    for path in sorted(glob.glob(str(TASKS / "*.yaml"))):
        task = yaml.safe_load(Path(path).read_text())
        for table, rows in (task.get("fixtures") or {}).items():
            existing = {r["id"]: r for r in tables[table]}
            for row in rows:
                if row["id"] in existing and existing[row["id"]] != row:
                    sys.exit(f"{path}: fixture {row['id']} conflicts with another definition")
                if row["id"] not in existing:
                    tables[table].append(row)
                    existing[row["id"]] = row
    return tables


def money(value):
    return "" if value is None else f"{float(value):.2f}"


def text(value):
    return "" if value is None else str(value)


def write(name, header, rows):
    OUT.mkdir(exist_ok=True)
    with open(OUT / f"{name}.csv", "w", newline="") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)
    print(f"{name}.csv: {len(rows)} rows")


def main():
    t = load_rows()

    def split_name(full):
        first, _, last = full.partition(" ")
        return (first, last) if last else ("", first)

    write("Contact", ["Store_Customer_Id__c", "FirstName", "LastName", "Email", "Store_Tier__c"],
          [[c["id"], *split_name(c["name"]), c["email"], c["tier"]] for c in t["customers"]])
    write("Store_Order__c",
          ["External_Id__c", "Name", "Customer__r.Store_Customer_Id__c", "Channel__c", "Payment_Method__c",
           "Status__c", "Placed_Date__c", "Delivered_Date__c", "Shipping_Fee__c", "Total__c"],
          [[o["id"], o["id"], o["customer_id"], o["channel"], o["payment_method"], o["status"],
            text(o["placed_at"]), text(o.get("delivered_at")), money(o["shipping_fee"]), money(o["total"])]
           for o in t["orders"]])
    write("Store_Order_Item__c",
          ["External_Id__c", "Name", "Store_Order__r.External_Id__c", "SKU__c", "Product_Name__c",
           "Unit_Price__c", "Quantity__c"],
          [[i["id"], i["id"], i["order_id"], i["sku"], i["name"], money(i["unit_price"]), i["quantity"]]
           for i in t["order_items"]])
    write("Store_Return__c",
          ["External_Id__c", "Name", "Store_Order__r.External_Id__c", "Store_Order_Item__r.External_Id__c",
           "Channel__c", "Status__c", "Received_Date__c"],
          [[r["id"], r["id"], r["order_id"], text(r.get("item_id")), r["channel"], r["status"],
            text(r.get("received_at"))] for r in t["returns"]])
    write("Store_Refund__c",
          ["External_Id__c", "Name", "Store_Order__r.External_Id__c", "Store_Order_Item__r.External_Id__c",
           "Amount__c", "Reason__c", "Refund_Method__c", "Return_Channel__c", "Status__c", "Refund_Date__c",
           "Issued_By__c"],
          [[r["id"], r["id"], r["order_id"], text(r.get("item_id")), money(r["amount"]), r["reason"],
            r["refund_method"], text(r.get("return_channel")), r["status"], text(r["created_at"]),
            r["created_by"]] for r in t["refunds"]])
    write("Case",
          ["Store_Case_Id__c", "Subject", "Status", "Origin", "Contact.Store_Customer_Id__c",
           "Store_Order__r.External_Id__c"],
          [[c["id"], c["subject"], CASE_STATUS[c["status"]], "Web", c["customer_id"], text(c.get("order_id"))]
           for c in t["cases"]])


if __name__ == "__main__":
    main()
