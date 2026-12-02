#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
"""Self-test for check_structure.py: run `python3 -B test_check_structure.py`."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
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

EXPECTED_BAD_PLATFORM = {
    ("src/jobs/_index.yaml", 12, "meta.private: true"),
    ("src/jobs/_index.yaml", 13, "private 'persist' namespace"),
    ("src/jobs/_index.yaml", 14, "meta.service_only: true"),
    ("src/jobs/_index.yaml", 16, "private 'persist' namespace"),
    ("src/jobs/worker.lua", 3, "meta.private: true"),
    ("src/jobs/worker.lua", 4, "binding namespace"),
    ("src/jobs/worker.lua", 5, "handler of kplat.jobs:other_binding method run"),
    ("src/jobs/worker.lua", 6, "private 'persist' namespace (no such entry declared)"),
    ("src/security/_index.yaml", 9, "used as a policy resource"),
    ("src/security/_index.yaml", 16, "neither a contract's default binding nor a component kind"),
}

EXPECTED_BAD_PLUGIN = {
    ("S6", "src/_index.yaml", 18),
    ("S6", "src/_index.yaml", 24),
}


def fixture(name):
    return os.path.join(FIXTURES, name)


PLATFORM = [fixture("platform")]


class StructureCheckTest(unittest.TestCase):
    def test_work_plugins_are_below_reads_and_above_domain(self):
        module = check_structure.run(fixture("good-work"))
        self.assertEqual([str(f) for f in module.findings], [])
        self.assertEqual(module.level("plugins"), "persist")

    def test_work_harness_yamls_load_strictly(self):
        repo = Path(HERE).parent
        files = sorted(repo.glob("work*/test/src/**/*.yaml"))
        self.assertTrue(files)
        for path in files:
            with self.subTest(path=path.relative_to(repo)):
                loader = check_structure.StrictYaml()
                loader.load(path.read_text(encoding="utf-8"))
                self.assertEqual(loader.problems, [])

    def test_work_structure_target_fails_on_findings(self):
        repo = Path(HERE).parent
        with tempfile.TemporaryDirectory(prefix="work-structure-", dir=HERE) as directory:
            root = Path(directory)
            shutil.copytree(fixture("good-work"), root / "work")
            shutil.copyfile(repo / "work/Makefile", root / "work/Makefile")
            (root / "work/src/violation.lua").write_text("return {}\n", encoding="utf-8")
            (root / "scripts").mkdir()
            shutil.copyfile(repo / "scripts/check_structure.py", root / "scripts/check_structure.py")
            result = subprocess.run(
                ["make", "-C", "work", "structure", "STRUCTURE_PEERS=work", "STRUCTURE_PLATFORM_ARGS="],
                cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False,
            )
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("S3 src/violation.lua:1", result.stdout)
        self.assertRegex(result.stdout, r"work \(kickside\.work\): [1-9][0-9]* findings")

    def test_mail_structure_target_passes_on_mail(self):
        repo = Path(HERE).parent
        result = subprocess.run(
            ["make", "-C", "mail", "structure"], cwd=repo,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False,
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("mail (kickside.mail): 0 findings", result.stdout)

    def test_mail_admin_tab_can_name_its_dependency_http_endpoint(self):
        repo = Path(HERE).parent
        module = check_structure.run(repo / "mail-admin", peer_dirs=[repo / "mail"])
        self.assertEqual([str(f) for f in module.findings], [])

    def test_mail_structure_target_rejects_a_violation(self):
        repo = Path(HERE).parent
        with tempfile.TemporaryDirectory(prefix="mail-structure-", dir=HERE) as directory:
            root = Path(directory)
            shutil.copytree(fixture("good"), root / "mail")
            (root / "mail/src/violation.lua").write_text("return {}\n", encoding="utf-8")
            for path in ("mail/Makefile", "mail/scripts/check-module.mjs",
                         "scripts/check_structure.py", "scripts/module-rules.mjs"):
                target = root / path
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(repo / path, target)

            result = subprocess.run(
                ["make", "-C", "mail", "structure"], cwd=root,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False,
            )
        self.assertIn("S3 src/violation.lua:1", result.stdout)
        self.assertNotEqual(result.returncode, 0, result.stdout)

    def test_pim_event_port_allows_only_the_documented_catalog_binding_field(self):
        repo = Path(HERE).parent
        with tempfile.TemporaryDirectory(dir=repo, prefix=".pim-port-") as directory:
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
        with tempfile.TemporaryDirectory(dir=repo, prefix=".pim-structure-") as directory:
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

    def test_pim_plugin_adapters_cannot_import_reads(self):
        m = check_structure.run(fixture("pim"))
        self.assertEqual(m.level("plugins"), "persist")
        self.assertEqual([(f.rule, f.file, f.line) for f in m.findings], [
            ("S2", "src/plugins/_index.yaml", 10),
        ])

    def test_conforming_module_is_clean(self):
        m = check_structure.run(fixture("good"), greenfield=["good"], peer_dirs=[fixture("good-plugin")])
        self.assertEqual([str(f) for f in m.findings], [])

    def test_migration_objects_use_the_root_namespace_prefix(self):
        with tempfile.TemporaryDirectory(prefix="migration-prefix-", dir=HERE) as directory:
            root = Path(directory)
            migrations = root / "src/migrations"
            migrations.mkdir(parents=True)
            (root / "src/_index.yaml").write_text(
                "namespace: kickside.work.time\n"
                "entries:\n"
                "  - name: target_db\n"
                "    kind: ns.requirement\n"
                "    targets:\n"
                "      - entry: kickside.work.time.migrations:schema\n"
                "        path: .meta.target_db\n"
            )
            (migrations / "_index.yaml").write_text(
                "namespace: kickside.work.time.migrations\n"
                "entries:\n"
                "  - name: schema\n"
                "    kind: function.lua\n"
                "    source: file://schema.lua\n"
                "    meta: {type: migration}\n"
            )
            schema = migrations / "schema.lua"
            valid = (
                "local schema = [[\n"
                'CREATE TABLE IF NOT EXISTS public."kickside_work_time_item" (id TEXT);\n'
                "CREATE INDEX kickside_work_time_item_id ON kickside_work_time_item(id);\n"
                "]]\n"
            )
            schema.write_text(valid)
            self.assertEqual([str(f) for f in check_structure.run(root).findings], [])

            schema.write_text(valid + (
                "local invalid = [[\n"
                "create table work_time_item (id TEXT);\n"
                'CREATE UNIQUE INDEX IF NOT EXISTS "work_time_item_id" ON work_time_item(id);\n'
                "]]\n"
            ))
            self.assertEqual([str(f) for f in check_structure.run(root).findings], [
                "S18 src/migrations/schema.lua:6 table work_time_item must start with kickside_work_time_",
                "S18 src/migrations/schema.lua:7 index work_time_item_id must start with kickside_work_time_",
            ])

    def test_generated_table_bases_use_the_root_namespace_prefix(self):
        with tempfile.TemporaryDirectory(prefix="generated-prefix-", dir=HERE) as directory:
            root = Path(directory)
            persist = root / "src/persist"
            persist.mkdir(parents=True)
            (root / "src/_index.yaml").write_text("namespace: kickside.work.time\nentries: []\n")
            (persist / "_index.yaml").write_text(
                "namespace: kickside.work.time.persist\nentries:\n"
                "  - name: generated\n    kind: library.lua\n    source: file://generated.lua\n"
            )
            (persist / "generated.lua").write_text(
                'local names = {}\n'
                'local base = "wrong_" .. token\n'
                'local valid = names.from_base("kickside_work_time_" .. token)\n'
                '-- local base = "comment_" .. token\n'
                'local message = "wrong_" .. token\n'
                'return names.from_base(\'work_time_\' .. token .. suffix)\n'
            )
            self.assertEqual([str(f) for f in check_structure.run(root).findings], [
                "S18 src/persist/generated.lua:2 generated table base wrong_ must start with kickside_work_time_",
                "S18 src/persist/generated.lua:6 generated table base work_time_ must start with kickside_work_time_",
            ])

    def test_violating_module_hits_every_rule_at_exact_locations(self):
        m = check_structure.run(fixture("bad"), greenfield=["bad"], peer_dirs=[fixture("bad-plugin")])
        got = {(f.rule, f.file, f.line) for f in m.findings}
        self.assertEqual(got, EXPECTED_BAD)
        self.assertEqual({f.rule for f in m.findings}, set(check_structure.RULES) - {"S17", "S18"})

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
        m = check_structure.run(fixture("mail"))
        self.assertEqual(m.level("persist"), "persist")
        self.assertEqual(m.level("delivery"), "jobs")
        self.assertEqual(m.level("render"), "persist")
        self.assertEqual(m.level("settings"), "jobs")
        self.assertEqual([str(f) for f in m.findings if f.rule == "S2"], [])
        self.assertEqual(check_structure.Module(fixture("good")).level("settings"), "persist")

    def test_mail_overlay_wildcards_allow_template_get_only_on_draft_sets(self):
        m = check_structure.run(fixture("mail"))
        got = [(f.file, f.line) for f in m.findings if f.rule == "S14"]
        self.assertEqual(got, [("src/security/_index.yaml", line) for line in (26, 26, 32, 39, 51)])

    def test_identity_wildcards_need_a_private_service_policy_with_own_producers(self):
        m = check_structure.Module(fixture("identity"))
        check_structure.check_s14(m)
        got = sorted(f.message.split()[1] for f in m.findings if f.rule == "S14")
        self.assertEqual(got, [
            "acme.identity.security:extra_action", "acme.identity.security:foreign_producer",
            "acme.identity.security:grouped", "acme.identity.security:no_producers",
            "acme.identity.security:not_service_only", "acme.identity.security:scope_create",
        ])

    def test_a_folder_outside_the_module_layout_is_reported(self):
        repo = Path(HERE).parent
        with tempfile.TemporaryDirectory(dir=repo, prefix=".layout-") as directory:
            module = Path(directory) / "good"
            shutil.copytree(fixture("good"), module)
            extra = module / "src/time"
            extra.mkdir()
            (extra / "_index.yaml").write_text('version: "1.0"\nnamespace: acme.good.time\nentries: []\n')
            got = [str(f) for f in check_structure.run(module).findings if f.rule == "S4"]
            self.assertEqual(got, ["S4 src/time/_index.yaml:1 folder src/time/ is not part of the module layout"])

    def test_a_public_policy_without_a_title_is_reported(self):
        repo = Path(HERE).parent
        with tempfile.TemporaryDirectory(dir=repo, prefix=".public-policy-") as directory:
            module = Path(directory) / "good"
            shutil.copytree(fixture("good"), module)
            index = module / "src/security/_index.yaml"
            index.write_text(index.read_text() + """
  - name: listener
    kind: security.policy
    groups: []
    policy:
      resources: [acme.good:topic]
      actions: [events.subscribe]
      effect: allow
""")
            got = [f.message for f in check_structure.run(module).findings if f.rule == "S14"]
            self.assertEqual(got, ["policy acme.good.security:listener is public and has no title; mark it private or describe it"])

    def test_mail_owns_its_overlay_namespaces_without_index_files(self):
        m = check_structure.run(fixture("mail"), peer_dirs=[fixture("good")])
        got = [f.message.split()[1].removesuffix(":") for f in m.findings if f.rule == "S6"]
        self.assertCountEqual(got, ["kickside.mail.other:*", "kickside.mail.mailgun.draft:*"])
        peer = check_structure.Module(fixture("good"))
        reason = check_structure.foreign_private(peer, "kickside.mail.projection:marker", [m])
        self.assertEqual(reason, "private namespace kickside.mail.projection of mail")

    def test_mail_overlay_wildcards_do_not_apply_to_other_modules(self):
        m = check_structure.Module(fixture("mail"))
        m.root_ns = "kickside.mail.admin"
        check_structure.check_s14(m)
        got = [f.line for f in m.findings if f.rule == "S14"]
        self.assertIn(8, got)
        self.assertIn(14, got)
        self.assertIn(20, got)

    def test_peer_module_allows_root_client_and_contracts_only(self):
        peer = check_structure.Module(fixture("good"))
        fake = check_structure.Module(fixture("bad"))
        self.assertIsNone(check_structure.foreign_private(fake, "acme.good:client", [peer]))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good:db_config", [peer]))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good.read:reader", [peer]))
        self.assertIsNone(check_structure.foreign_private(fake, "acme.good.security:plugins", [peer], "groups"))
        self.assertIsNotNone(check_structure.foreign_private(fake, "acme.good.security:plugins", [peer]))

    def test_platform_index_records_entry_facts(self):
        p = check_structure.Platform(PLATFORM)
        self.assertEqual({m.root_ns for m in p.modules}, {"kplat.jobs", "kickside.settings"})
        runtime = p.entries["kplat.jobs.security:module_runtime"]
        self.assertTrue(runtime.private)
        self.assertEqual(runtime.where, "core/kjobs/src/security/_index.yaml:15")
        self.assertEqual(p.entries["kplat.jobs.security:module_access"].role, "module_access policy")
        self.assertTrue(p.entries["kplat.jobs.security:worker_only"].service_only)
        self.assertEqual(p.entries["kplat.jobs.persist:repo"].segment, "persist")
        self.assertTrue(p.entries["kplat.jobs:api_binding"].default_binding)
        self.assertFalse(p.entries["kplat.jobs:other_binding"].default_binding)
        self.assertEqual(p.entries["kplat.jobs.binding:run_func"].role, "binding function")
        self.assertEqual(p.entries["kplat.jobs:list_handler"].handler_of, "kplat.jobs:other_binding method run")
        self.assertEqual(p.entries["kplat.jobs.api:status"].handler_of, "endpoint kplat.jobs.api:status.endpoint")
        self.assertEqual(p.entries["kplat.jobs.api:status.endpoint"].role, "endpoint")
        self.assertIs(p.owner("kplat.jobs.persist"), p.owner("kplat.jobs"))
        self.assertIs(p.resolve("kplat.jobs:jobs.enqueue"), p.entries["kplat.jobs:jobs"])

    def test_public_platform_references_pass(self):
        m = check_structure.run(fixture("good-platform"), platform=PLATFORM)
        self.assertEqual([str(f) for f in m.findings], [])

    def test_private_platform_references_are_refused_with_the_platform_file(self):
        m = check_structure.run(fixture("bad-platform"), platform=PLATFORM)
        self.assertEqual({f.rule for f in m.findings}, {"S17"})
        got = {(f.file, f.line) for f in m.findings}
        self.assertEqual(got, {(rel, line) for rel, line, _ in EXPECTED_BAD_PLATFORM})
        for rel, line, why in EXPECTED_BAD_PLATFORM:
            message = next(f.message for f in m.findings if (f.file, f.line) == (rel, line))
            self.assertIn(why, message)
            self.assertRegex(message, r"\((?:core|platform)/[\w/]+_index\.yaml:\d+\)$|no such entry declared\)$")

    def test_endpoint_outside_policy_resources_and_allowlisted_endpoint_pass(self):
        p = check_structure.Platform(PLATFORM)
        self.assertIsNone(check_structure.platform_private(p, "kplat.jobs.api:status.endpoint", False))
        self.assertIsNotNone(check_structure.platform_private(p, "kplat.jobs.api:status.endpoint", True))
        self.assertIsNone(check_structure.platform_private(p, "kickside.settings.api:list_settings.endpoint", True))

    def test_platform_namespaces_move_from_s6_heuristic_to_s17(self):
        without = check_structure.run(fixture("bad-platform"))
        self.assertNotIn("S17", {f.rule for f in without.findings})
        self.assertIn("S6", {f.rule for f in without.findings})
        with_platform = check_structure.run(fixture("bad-platform"), platform=PLATFORM)
        self.assertNotIn("S6", {f.rule for f in with_platform.findings})

    def test_lua_lexer_ignores_comments_and_keeps_string_lines(self):
        source = '-- SELECT x FROM t\nlocal a = [[\nSELECT 1 FROM t]]\nlocal b = "x"\n'
        strings, code, spans = check_structure.lua_lex(source)
        self.assertEqual(strings, [(2, "\nSELECT 1 FROM t"), (4, "x")])
        self.assertEqual([source[start:end] for start, end in spans], ["[[\nSELECT 1 FROM t]]", '"x"'])
        self.assertNotIn("SELECT", code)
        self.assertEqual(code.count("\n"), 4)

    def test_yaml_merge_keys_are_not_duplicates(self):
        parser = check_structure.StrictYaml()
        doc = parser.load("base: &b { a: 1, c: 3 }\nm:\n  <<: *b\n  a: 2\n")
        self.assertEqual(parser.problems, [])
        self.assertEqual(dict(doc["m"]), {"a": 2, "c": 3})


if __name__ == "__main__":
    unittest.main()
