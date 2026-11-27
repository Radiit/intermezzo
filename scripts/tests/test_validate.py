import unittest

import validate_facts as v
from tests.helpers import make_data, make_fact


class ValidateTests(unittest.TestCase):
    def errors(self, **extra):
        return v.validate(make_data([make_fact("a", **extra)]))

    def test_plain_fact_is_valid(self):
        self.assertEqual(self.errors(), [])

    def test_empty_delivered_at_is_valid(self):
        self.assertEqual(self.errors(deliveredAt=[]), [])

    def test_quote_over_300_chars_is_rejected(self):
        self.assertTrue(any("sourceQuote" in e for e in self.errors(sourceQuote="x" * 301)))

    def test_quote_at_300_chars_is_valid(self):
        self.assertEqual(self.errors(sourceQuote="x" * 300), [])

    def test_bad_checked_at_is_rejected(self):
        self.assertTrue(any("checkedAt" in e for e in self.errors(checkedAt="28/11/2026")))

    def test_good_checked_at_is_valid(self):
        self.assertEqual(self.errors(checkedAt="2026-11-28"), [])

    def test_duplicate_ids_are_rejected(self):
        data = make_data([make_fact("a"), make_fact("a")])
        self.assertTrue(any("duplicate id" in e for e in v.validate(data)))


if __name__ == "__main__":
    unittest.main()
