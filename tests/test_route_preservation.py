#!/usr/bin/env python3
"""Run actual singbox.sh generator with temporary files and sing-box check.

Requires Python 3.8+, openssl and the official sing-box binary. No sudo,
downloads, live listeners or firewall changes. Use only with trusted source.
"""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest


def default_out(**match):
    return dict(match, action="route", outbound="direct")


def run_check(cmd, cwd, env):
    return subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True, timeout=30)


class RouteTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        source = args.script.read_text(encoding="utf-8")
        cls.block = re.search(r"python3\s+-\s*<<\s*'PYEOF'[^\n]*\n(.*?)\nPYEOF\b", source, re.S).group(1)
        cls.has_preflight = 'SB_ROUTE_PREFLIGHT' in cls.block

    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="sb-routes-")
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        self.env = dict(PATH=os.environ["PATH"], HOME=str(self.root), TMPDIR=str(self.root),
                        XDG_CACHE_HOME=str(self.root), LANG="C.UTF-8", PYTHONUTF8="1")
        self.cfg = self.root / "config.json"
        self.meta = self.root / ".meta.json"
        self.code = self.block.replace("/etc/sing-box", str(self.root)).replace("/usr/local/bin/sing-box", binary)
        # Check that extracted code will only touch the sandbox.
        if any(x in self.code for x in ('"/etc/', "'/etc/", "'/root/", '"/root/')):
            self.fail("Unexpected system path in generator")
        self.target = "in-ss-8388"
        self.manual = {"type": "socks", "tag": "out-res-test", "version": "5",
                       "server": "192.0.2.20", "server_port": 1080}

    def save_valid(self, config):
        self.cfg.write_text(json.dumps(config), encoding="utf-8")
        r = run_check([binary, "check", "-c", str(self.cfg)], self.root, self.env)
        self.assertEqual(r.returncode, 0, "Invalid test fixture: " + r.stderr[-500:])

    def generate(self, kind="ss", relay=False, conflict=False, host="192.0.2.55"):
        mode, submode, port = {"ss": ("1", "2", "8388"), "ws": ("2", "1", "2053"),
                               "reality": ("1", "1", "443")}[kind]
        env = dict(self.env, MODE=mode, SUBMODE=submode, LISTEN_PORT=port, REALITY_SNI="www.example.org",
                   CF_DOMAIN="www.example.org", SERVER_IP="192.0.2.10", HY2_SNI="www.example.org",
                   HY2_BRUTAL="n", HY2_OBFS="n", ENABLE_RELAY="y" if relay else "n",
                   RES_PROTO="ss", RES_IP=host, RES_PORT="10443", RES_USER="",
                   RES_SS_PASS=base64.b64encode(bytes(range(32))).decode())
        def files():
            return {f.name: f.read_bytes() for f in self.root.iterdir() if f.is_file()}
        before = files()
        cmd = [sys.executable, "-c", self.code]
        if self.has_preflight and kind == "ss":
            pre = run_check(cmd, self.root, dict(env, SB_ROUTE_PREFLIGHT="1"))
            self.assertEqual(files(), before, "Preflight changed files")
            self.assertEqual(pre.returncode != 0, conflict, pre.stderr[-400:])
        result = run_check(cmd, self.root, dict(env, SB_ROUTE_PREFLIGHT="0"))
        if conflict:
            self.assertNotEqual(result.returncode, 0, "Conflicting route silently overwritten")
            self.assertIn("未", result.stderr)
            self.assertEqual(files(), before, "Rejected input must not modify the old configuration")
            return
        self.assertEqual(result.returncode, 0, result.stderr[-500:])
        return json.loads(self.cfg.read_text(encoding="utf-8"))

    def check_order(self, fallback, specials=None):
        if specials is None:
            specials = [default_out(domain_suffix=["example.org"])]
        if not isinstance(fallback, list):
            fallback = [fallback]
        cert = run_check(["openssl", "req", "-new", "-x509", "-newkey", "ec", "-pkeyopt",
                          "ec_paramgen_curve:prime256v1", "-nodes", "-days", "1", "-subj",
                          "/CN=www.example.org", "-keyout", "cf.key", "-out", "cf.crt"],
                         self.root, self.env)
        self.assertEqual(cert.returncode, 0)
        initial = self.generate("reality", True)
        tag = initial["inbounds"][0]["tag"]
        rules = initial["route"]["rules"]
        idx = next(i for i, r in enumerate(rules) if r.get("inbound") == [tag])
        initial["outbounds"].append(self.manual)
        # v2 narrow, broad ordering must remain stable for the original port.
        narrow = {"inbound": [tag], "domain_suffix": ["example.com"],
                  "action": "route", "outbound": self.manual["tag"]}
        broad = rules[idx]
        rules.insert(idx, narrow)
        rules.extend(specials + fallback)
        self.save_valid(initial)
        after = self.generate("ws", True)["route"]["rules"]
        added = {"inbound": ["in-cf-2053"], "action": "route", "outbound": "out-res-in-cf-2053"}
        expected = [narrow, broad] + specials + [added] + fallback
        self.assertEqual([r for r in after if r in expected], expected)

    def test_explicit_action(self):
        self.check_order(default_out(network=["tcp", "udp"]))

    def test_implicit_action(self):
        self.check_order({"network": ["udp", "tcp"], "outbound": "direct"})

    def test_keep_specific_rules(self):
        special = [default_out(protocol=["dns"]), default_out(source_ip_cidr=["192.0.2.0/24"]),
                   default_out(source_port=[500]), default_out(ip_version=4),
                   default_out(type="logical", mode="and", rules=[
                       {"network": ["tcp", "udp"]}, {"domain_suffix": ["example.org"]}])]
        self.check_order(default_out(network=["tcp", "udp"]), special)

    def test_dual_stack(self):
        self.check_order(default_out(ip_cidr=["0.0.0.0/0", "::/0"]))

    def test_logical_catch_all(self):
        self.check_order(default_out(type="logical", mode="or", rules=[{"network": "tcp"}, {"network": "udp"}]))

    def test_separate_networks(self):
        self.check_order([default_out(network="tcp"), default_out(network="udp")])

    def test_skip_specific_network(self):
        self.check_order(default_out(network=["tcp", "udp"]), [default_out(network="tcp")])

    def install_manual(self, implicit=False, scalar=False, conditional=False, tag=None):
        cfg = self.generate()
        if tag:
            self.manual["tag"] = tag
        cfg["outbounds"].append(self.manual)
        rule = {"inbound": self.target if scalar else [self.target], "outbound": self.manual["tag"]}
        if not implicit:
            rule["action"] = "route"
        if conditional:
            rule["domain_suffix"] = ["example.org"]
        cfg["route"]["rules"].insert(5, rule)
        self.save_valid(cfg)
        return rule

    def assert_kept(self, config, rule):
        self.assertEqual(config["route"]["rules"].count(rule), 1)
        self.assertEqual(config["outbounds"].count(self.manual), 1)

    def test_same_label_ss(self):
        rule = self.install_manual()
        for _ in range(2):
            self.assert_kept(self.generate(), rule)

    def test_implicit_ss_action(self):
        rule = self.install_manual(implicit=True)
        self.assert_kept(self.generate(), rule)

    def test_scalar_inbound(self):
        rule = self.install_manual(scalar=True)
        self.assert_kept(self.generate(), rule)

    def test_ss_conditional_and_new_relay(self):
        rule = self.install_manual(conditional=True)
        changed = self.generate(relay=True)
        self.assert_kept(changed, rule)
        entries = [r for r in changed["route"]["rules"] if r.get("inbound") == [self.target]]
        self.assertEqual([r["outbound"] for r in entries], ["out-res-test", "out-res-" + self.target])

    def test_ss_conflict(self):
        rule = self.install_manual()
        self.generate(relay=True, conflict=True)
        self.assert_kept(self.generate(), rule)

    def test_ss_reserved_tag_unowned(self):
        rule = self.install_manual(tag="out-res-" + self.target)
        self.assert_kept(self.generate(), rule)
        self.generate(relay=True, conflict=True)

    def test_ss_edited_outbound(self):
        cfg = self.generate(relay=True)
        self.manual = next(o for o in cfg["outbounds"] if o["tag"] == "out-res-" + self.target)
        self.manual["server"] = "192.0.2.78"
        rule = next(r for r in cfg["route"]["rules"] if r.get("inbound") == [self.target])
        self.save_valid(cfg)
        self.generate(relay=True, conflict=True)
        self.assert_kept(self.generate(), rule)

    def test_ss_managed_update(self):
        for host in ("192.0.2.55", "192.0.2.55", "192.0.2.56"):
            cfg = self.generate(relay=True, host=host)
            self.assertEqual([o["server"] for o in cfg["outbounds"] if o["tag"] == "out-res-" + self.target], [host])
            self.assertEqual(len([r for r in cfg["route"]["rules"] if r.get("inbound") == [self.target]]), 1)

    def test_ss_legacy_same_target(self):
        initial = self.generate(relay=True)
        self.meta.unlink(missing_ok=True)
        self.assertEqual(self.generate(relay=True)["route"]["rules"], initial["route"]["rules"])
        self.generate(relay=True, conflict=True, host="192.0.2.99")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--script", type=Path, default=Path(__file__).resolve().parents[1] / "singbox.sh")
    parser.add_argument("--binary", default="sing-box")
    args = parser.parse_args()
    exe = shutil.which(args.binary)
    if not exe:
        parser.error("Pass --binary /path/to/sing-box")
    binary = str(Path(exe).resolve())
    if "'" in binary or "\n" in binary:
        parser.error("Use a simple executable path")
    unittest.main(argv=[sys.argv[0]], verbosity=2)
