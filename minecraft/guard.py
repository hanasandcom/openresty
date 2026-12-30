"""Repair missing Minecraft DNS records and verify the shared OpenResty listener."""
import logging
import sys
from logging.handlers import SysLogHandler

import setup_dns
from check_routes import ROUTES, query

EXPECTED = {"np": "Name Pending", "name-pending": "Name Pending",
            "67": "A Minecraft Server", "cobbleverse": "Cobbleverse"}


def check():
    errors = []
    try:
        setup_dns.main(["--repair-missing"])
    except Exception as exc:
        errors.append(f"DNS: {exc}")
    for host, protocol in ROUTES.items():
        try:
            label = host.split(".")[0]
            result = query("127.0.0.1", 443, host, protocol, forge=label == "67")
            if result["version"]["protocol"] != protocol or result["description"] != EXPECTED[label]:
                errors.append(f"{host}: unexpected server description or protocol")
        except Exception as exc:
            errors.append(f"{host}: {exc}")
    if errors:
        raise RuntimeError("; ".join(errors))


if __name__ == "__main__":
    log = logging.getLogger()
    log.setLevel(logging.INFO)
    log.addHandler(logging.StreamHandler())
    if sys.platform.startswith("linux"):
        handler = SysLogHandler(address="/dev/log")
        handler.ident = "minecraft-guard: "
        log.addHandler(handler)
    try:
        check()
    except Exception as exc:
        logging.error("%s", exc)
        sys.exit(1)
    logging.info("Verified Minecraft DNS and four Java routes on TCP 443")
