import unittest

import generate_facts as g


class QuoteTests(unittest.TestCase):
    PAGE = "Engineers found an actual moth trapped in a relay and taped it into the logbook. More text."

    def test_exact_quote_is_found(self):
        self.assertTrue(g.quote_in_page("actual moth trapped in a relay and taped it", self.PAGE))

    def test_case_and_whitespace_differences_are_ignored(self):
        self.assertTrue(g.quote_in_page("ACTUAL  moth\ntrapped in a relay", self.PAGE))

    def test_invented_quote_is_rejected(self):
        self.assertFalse(g.quote_in_page("a moth the size of a dinner plate", self.PAGE))

    def test_trim_quote_keeps_short_quotes(self):
        self.assertEqual(g.trim_quote('  "a short quote"  '), "a short quote")

    def test_trim_quote_cuts_long_quotes_at_a_word(self):
        long_quote = ("word " * 100).strip()
        trimmed = g.trim_quote(long_quote)
        self.assertLessEqual(len(trimmed), g.MAX_QUOTE_CHARS)
        self.assertTrue(trimmed.endswith("…"))
        self.assertNotIn("wor…", trimmed)


if __name__ == "__main__":
    unittest.main()
