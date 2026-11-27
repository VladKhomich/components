#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
"""Self-test for check_structure.py: run `python3 -B test_check_structure.py`."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import check_structure  # noqa: E402

FIXTURES = os.path.join(HERE, "fixtures")

EXPECTED_BAD = {
    ("S1", "src/api/_index.yaml", 10),
    ("S1", "src/api/list.lua", 3),
    ("S1", "src/api/list.lua", 4),
    ("S1", "src/domain/_index.yaml", 9),
    ("S2", "src/command/_index.yaml", 10),
    ("S2", "src/command/_index.yaml", 11),
    ("S2", "src/domain/_index.yaml", 12),
    ("S2", "src/read/_index.yaml", 10),
    ("S3", "src/helpers.lua", 1),
    ("S4", "src/command/_index.yaml", 3),
    ("S4", "src/command/extra.yaml", 5),
    ("S4", "src/orphan/lost.lua", 1),
    ("S5", "src/_index.yaml", 19),
    ("S5", "src/_index.yaml", 23),
    ("S5", "src/_index.yaml", 27),
    ("S5", "src/domain/_index.yaml", 13),
    ("S5", "src/domain/_index.yaml", 14),
    ("S5", "src/domain/_index.yaml", 18),
    ("S5", "src/orphan/lost.lua", 1),
    ("S5", "src/persist/broken.yaml", 5),
    ("S6", "src/api/_index.yaml", 12),
    ("S6", "src/api/list.lua", 4),
    ("S7", "src/api/_index.yaml", 15),
    ("S7", "src/migrations/_index.yaml", 12),
    ("S8", "src/domain/_index.yaml", 9),
    ("S9", "src/sink/_index.yaml", 11),
    ("S10", "src/migrations/_index.yaml", 12),
    ("S11", "src/api/_index.yaml", 13),
    ("S12", "src/persist/_index.yaml", 9),
    ("S12", "src/persist/_index.yaml", 12),
    ("S12", "src/persist/_index.yaml", 19),
    ("S13", "src/api/list.lua", 5),
    ("S14", "src/security/_index.yaml", 14),
    ("S14", "src/security/_index.yaml", 21),
    ("S14", "src/security/_index.yaml", 29),
    ("S14", "src/security/_index.yaml", 34),
    ("S15", "src/_index.yaml", 12),
    ("S16", "src/persist/repo.lua", 3),
}

EXPECTED_BAD_PLUGIN = {
    ("S6", "src/_index.yaml", 18),
    ("S6", "src/_index.yaml", 24),
}


def fixture(name):
    return os.path.join(FIXTURES, name)


class StructureCheckTest(unittest.TestCase):
    def test_pim_event_port_allows_only_the_documented_catalog_binding_field(self):
        repo = Path(HERE).parent
        with TemporaryDirectory(dir=repo, prefix=".pim-port-") as directory:
            plugin = Path(directory) / "third-plugin"
            shutil.copytree(repo / "pim/test/plugins/third-plugin", plugin)
            peers = [repo / "pim"]
            clean = check_structure.run(plugin, peer_dirs=peers)
            self.assertEqual([str(f) for f in clean.findings], [])

            events = plugin / "src/events/_index.yaml"
            source = events.read_text()
            events.write_text(source.replace("binding: example.third.binding:attachment",
                                             "binding: kickside.pim.binding:catalog")
                              .replace("type: kickside.automation.port", "type: other.port"))
            bad = check_structure.run(plugin, peer_dirs=peers)
            self.assertEqual([f.rule for f in bad.findings], ["S6"])

            events.write_text(source.replace("binding: example.third.binding:attachment", "binding: kickside.pim.binding:catalog")
                              .replace("event: example.third.events:sample.recorded", "event: example.third.events:absent"))
            bad = check_structure.run(plugin, peer_dirs=peers)
            self.assertEqual([f.rule for f in bad.findings], ["S6"])

    def test_pim_structure_target_enforces_findings(self):
        repo = Path(HERE).parent
        with TemporaryDirectory(dir=repo, prefix=".pim-structure-") as directory:
            root = Path(directory)
            for relative in (
                "pim/Makefile", "pim/wippy.yaml", "pim/scripts/check-module.mjs",
                "pim/scripts/module-rules.mjs", "scripts/check_structure.py",
            ):
                destination = root / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(repo / relative, destination)
            for module in ("pim", "pim-admin"):
                shutil.copytree(repo / module / "src", root / module / "src")

            command = ("make", "-C", str(root / "pim"), "structure")
            clean = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(clean.returncode, 0, clean.stdout + clean.stderr)
            self.assertIn("0 findings", clean.stdout)

            orphan = root / "pim/src/structure_fixture.lua"
            orphan.write_text("return {}\n", encoding="utf-8")
            planted = subprocess.run(command, capture_output=True, text=True)
            output = planted.stdout + planted.stderr
            self.assertIn("S3 src/structure_fixture.lua:1", output)
            self.assertNotEqual(planted.returncode, 0, output)

    def test_conforming_module_is_clean(self):
        m = check_structure.run(fixture("good"), greenfield=["good"], peer_dirs=[fixture("good-plugin")])
        self.assertEqual([str(f) for f in m.findings], [])

    def test_violating_module_hits_every_rule_at_exact_locations(self):
        m = check_structure.run(fixture("bad"), greenfield=["bad"], peer_dirs=[fixture("bad-plugin")])
        got = {(f.rule, f.file, f.line) for f in m.findings}
        self.assertEqual(got, EXPECTED_BAD)
        self.assertEqual({f.rule for f in m.findings}, set(check_structure.RULES) - {"S17"})

    def test_platform_privacy_reports_private_function_references(self):
        repo = Path(HERE).parent
        with TemporaryDirectory(dir=repo, prefix=".s17-") as directory:
            root = Path(directory)
            platform = root / "platform"
            namespace = platform / "src"
            namespace.mkdir(parents=True)
            (namespace / "_index.yaml").write_text(
                'version: "1.0"\nnamespace: kplat.test\nentries:\n'
                '  - name: callback\n    kind: function.lua\n    meta: {private: true}\n',
                encoding="utf-8",
            )
            module = root / "good"
            shutil.copytree(fixture("good"), module)
            source = module / "src/api/list.lua"
            with source.open("a", encoding="utf-8") as handle:
                handle.write('\nlocal callback = "kplat.test:callback"\n')
            checked = check_structure.run(module, platform=[platform])
            findings = [f for f in checked.findings if f.rule == "S17"]
            self.assertEqual(len(findings), 1)
            self.assertIn("meta.private: true", str(findings[0]))

    def test_s10_applies_only_to_greenfield_modules(self):
        m = check_structure.run(fixture("bad"))
        self.assertNotIn("S10", {f.rule for f in m.findings})

    def test_s13_needs_the_dependent_as_peer(self):
        m = check_structure.run(fixture("bad"))
        self.assertNotIn("S13", {f.rule for f in m.findings})

    def test_plugin_reaches_host_through_contracts_client_types_and_public_groups(self):
        m = check_structure.run(fixture("good-plugin"), peer_dirs=[fixture("good")])
        self.assertEqual([str(f) for f in m.findings], [])

    def test_plugin_private_group_and_requirement_target_on_host_are_refused(self):
        m = check_structure.run(fixture("bad-plugin"), peer_dirs=[fixture("bad")])
        self.assertEqual({(f.rule, f.file, f.line) for f in m.findings}, EXPECTED_BAD_PLUGIN)

    def test_module_without_command_layer_keeps_writer_in_persist(self):
        m = check_structure.run(fixture("small"))
        self.assertEqual([str(f) for f in m.findings], [])

    def test_http_prefixes_from_own_policy_requirement_defaults_are_allowed(self):
        m = check_structure.run(fixture("good-http-prefix"))
        self.assertEqual([str(f) for f in m.findings], [])

    def test_http_prefixes_are_refused_without_the_own_http_requirement(self):
        m = check_structure.run(fixture("bad-http-prefix"), peer_dirs=[fixture("good-http-prefix")])
        self.assertEqual({(f.rule, f.file, f.line) for f in m.findings}, {
            ("S14", "src/_index.yaml", 10),
            ("S14", "src/_index.yaml", 16),
            ("S14", "src/_index.yaml", 22),
            ("S14", "src/_index.yaml", 28),
            ("S14", "src/security/_index.yaml", 8),
        })

    def test_layer_overrides_place_module_specific_folders(self):
        m = check_structure.Module(fixture("good"))
        self.assertEqual(m.level("persist"), "persist")
        self.assertIsNone(m.level("render"))
        m.levels.update(check_structure.LAYER_OVERRIDES["kickside.mail"])
        self.assertEqual(m.level("delivery"), "jobs")
        self.assertEqual(m.level("render"), "persist")

    def test_pim_plugin_adapters_cannot_import_reads(self):
        m = check_structure.run(fixture("pim"))
        self.assertEqual(m.level("plugins"), "persist")
        self.assertEqual([(f.rule, f.file, f.line) for f in m.findings], [
            ("S2", "src/plugins/_index.yaml", 10),
        ])

    def test_peer_module_allows_root_client_and_contracts_only(self):
        peer = check_structure.Module(fixture("good"))
        fake = check_structure.Module(fixture("bad"))
        self.assertIsNone(check_structure.foreign_private(fake, "acme.good:client", [peer]))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good:db_config", [peer]))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good.read:reader", [peer]))
        self.assertIsNone(check_structure.foreign_private(fake, "acme.good.security:plugins", [peer], "groups"))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good.security:plugins", [peer]))

    def test_lua_lexer_ignores_comments_and_keeps_string_lines(self):
        strings, code = check_structure.lua_lex('-- SELECT x FROM t\nlocal a = [[\nSELECT 1 FROM t]]\nlocal b = "x"\n')
        self.assertEqual(strings, [(2, "\nSELECT 1 FROM t"), (4, "x")])
        self.assertNotIn("SELECT", code)
        self.assertEqual(code.count("\n"), 4)

    def test_yaml_merge_keys_are_not_duplicates(self):
        parser = check_structure.StrictYaml()
        doc = parser.load("base: &b { a: 1, c: 3 }\nm:\n  <<: *b\n  a: 2\n")
        self.assertEqual(parser.problems, [])
        self.assertEqual(dict(doc["m"]), {"a": 2, "c": 3})


if __name__ == "__main__":
    unittest.main()
