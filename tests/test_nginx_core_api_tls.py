"""The Grafana role check's Core API lookups must verify uis.fabric-testbed.net's certificate.

They forward the user's session cookie, and the role decision rests on the reply, so an
unverified upstream could collect cookies or grant access.
"""
from __future__ import annotations

import pathlib
import re

import pytest

NGINX = pathlib.Path(__file__).resolve().parent.parent / "nginx"
CONF = NGINX / "cilogon_auth.conf"

pytestmark = pytest.mark.skipif(not CONF.is_file(), reason="nginx/cilogon_auth.conf not present")


def _core_api_locations() -> list[str]:
    conf = re.sub(r"#[^\n]*", "", CONF.read_text())
    bodies = [b.split("}", 1)[0] for b in conf.split("location")[1:]]
    return [b for b in bodies if "proxy_pass https://uis.fabric-testbed.net" in b]


def test_both_core_api_lookups_verify_the_certificate():
    bodies = _core_api_locations()

    assert len(bodies) == 2
    for body in bodies:
        assert "proxy_ssl_verify on;" in body
        assert "proxy_ssl_trusted_certificate /etc/ssl/certs/ca-certificates.crt;" in body


def test_verification_is_never_turned_off():
    for path in NGINX.glob("*.conf"):
        assert not re.search(r"proxy_ssl_verify\s+off", re.sub(r"#[^\n]*", "", path.read_text())), path.name


def test_default_conf_includes_the_grafana_snippets_and_has_no_inline_copy():
    conf = (NGINX / "default.conf").read_text()

    assert "include /etc/nginx/snippets/cilogon_auth.conf;" in conf
    assert "include /etc/nginx/snippets/grafana_locations.conf;" in conf
    assert "access_by_lua_block" not in conf and "location /grafana/" not in conf
