import unittest
from datetime import datetime, timezone

import recheck_facts as r
from tests.helpers import make_fact

NOW = datetime(2026, 12, 1, tzinfo=timezone.utc)


class RecheckTests(unittest.TestCase):
    def test_never_checked_needs_check(self):
        self.assertTrue(r.needs_check(make_fact("a"), NOW))

    def test_recent_check_is_skipped(self):
        self.assertFalse(r.needs_check(make_fact("a", checkedAt="2026-11-20"), NOW))

    def test_old_check_needs_recheck(self):
        self.assertTrue(r.needs_check(make_fact("a", checkedAt="2026-01-01"), NOW))

    def test_pick_orders_never_checked_first_and_respects_limit(self):
        facts = [make_fact("old", checkedAt="2026-01-01"), make_fact("never"), make_fact("recent", checkedAt="2026-11-30")]
        picked = r.pick_facts(facts, 5, NOW)
        self.assertEqual([f["id"] for f in picked], ["never", "old"])
        self.assertEqual(len(r.pick_facts(facts, 1, NOW)), 1)

    def test_failed_check_drops_stale_quote(self):
        fact = make_fact("a", sourceQuote="old quote", sourceVerified=True)
        r.apply_result(fact, False, "not supported", "2026-12-01")
        self.assertFalse(fact["sourceVerified"])
        self.assertNotIn("sourceQuote", fact)
        self.assertEqual(fact["checkedAt"], "2026-12-01")


if __name__ == "__main__":
    unittest.main()
