import json
import os
import tempfile
import unittest
from unittest import mock

import generate_facts as g
from tests.helpers import iso, make_data, make_fact, status_error, write_facts_file


class MainTests(unittest.TestCase):
    def setUp(self):
        self.facts_path = write_facts_file(make_data([make_fact("old", delivered=[iso(-30)])]))
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        self.output_path = out.name
        patches = [
            mock.patch.object(g, "FACTS_FILE", self.facts_path),
            mock.patch.object(g, "GITHUB_TOKEN", "test-token"),
            mock.patch.object(g.time, "sleep", lambda *_: None),
            mock.patch.dict(os.environ, {"GITHUB_OUTPUT": self.output_path}),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def outputs(self):
        with open(self.output_path) as fh:
            return fh.read()

    def test_fatal_status_stops_after_one_call(self):
        calls = {"n": 0}

        def boom(*_a, **_k):
            calls["n"] += 1
            raise status_error(402, "Insufficient Balance")

        with mock.patch.object(g, "generate_candidate", boom):
            with self.assertRaises(SystemExit) as ctx:
                g.main([])
        self.assertEqual(ctx.exception.code, 1)
        self.assertEqual(calls["n"], 1)
        self.assertIn("new_count=0", self.outputs())

    def test_zero_accepted_facts_is_a_failure(self):
        with mock.patch.object(g, "generate_candidate", lambda *_a, **_k: None):
            with self.assertRaises(SystemExit) as ctx:
                g.main([])
        self.assertEqual(ctx.exception.code, 1)

    def test_full_buffer_is_a_quiet_success(self):
        future = [make_fact(f"f{i}", delivered=[iso(i + 1)]) for i in range(g.MAX_BUFFER_DAYS)]
        write = write_facts_file(make_data(future))
        with mock.patch.object(g, "FACTS_FILE", write):
            g.main([])  # must not raise
        self.assertIn("new_count=0", self.outputs())

    def test_backfill_adds_undated_facts_with_evidence(self):
        counter = {"n": 0}

        def candidate(_client, category_id, _name, _topics):
            counter["n"] += 1
            return make_fact(f"new-{counter['n']}", category=category_id,
                             fact=f"Completely different sentence {counter['n']} " + "xyz" * counter["n"] * 7)

        verified = (True, "an exact line from the page that backs the claim up")
        with mock.patch.object(g, "generate_candidate", candidate), \
             mock.patch.object(g, "fact_check", lambda *_a, **_k: verified):
            g.main(["--backfill", "3"])
        with open(self.facts_path) as fh:
            data = json.load(fh)
        added = [f for f in data["delivered"] if f["id"].startswith("new-")]
        self.assertEqual(len(added), 3)
        for fact in added:
            self.assertEqual(fact["deliveredAt"], [])
            self.assertTrue(fact["sourceVerified"])
            self.assertEqual(fact["sourceQuote"], verified[1])
            self.assertRegex(fact["checkedAt"], r"^\d{4}-\d{2}-\d{2}$")
        self.assertEqual(data["version"], 2)

    def test_backfill_argument_is_range_checked(self):
        with self.assertRaises(SystemExit):
            g.main(["--backfill", "0"])


if __name__ == "__main__":
    unittest.main()
