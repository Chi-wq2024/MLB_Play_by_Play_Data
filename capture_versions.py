"""Record actual local versions; optional server queries are read-only."""
import argparse
from datetime import datetime, timezone
from importlib.metadata import version, PackageNotFoundError
import json
import platform
import sys

from project_config import PROJECT_ROOT


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--servers", action="store_true", help="Also query MySQL/MongoDB versions")
    args = parser.parse_args()
    report = {"recorded_at_utc": datetime.now(timezone.utc).isoformat(),
              "python": platform.python_version(), "python_executable": sys.executable,
              "platform": platform.platform(), "packages": {}}
    for name in ["pandas", "numpy", "mysql-connector-python", "pymongo", "streamlit", "ipykernel", "ipython"]:
        try:
            report["packages"][name] = version(name)
        except PackageNotFoundError:
            report["packages"][name] = "NOT INSTALLED"
    if args.servers:
        from project_config import connect_mysql, MONGO_URI
        from pymongo import MongoClient
        connection = connect_mysql(autocommit=True)
        cursor = connection.cursor()
        try:
            cursor.execute("SELECT VERSION()")
            report["mysql_server"] = cursor.fetchone()[0]
        finally:
            cursor.close()
            connection.close()
        with MongoClient(MONGO_URI, serverSelectionTimeoutMS=5000) as client:
            report["mongodb_server"] = client.server_info()["version"]
    output = PROJECT_ROOT / "environment_versions.json"
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
    print(json.dumps(report, indent=2, ensure_ascii=False))
    print("Saved:", output)


if __name__ == "__main__":
    main()
