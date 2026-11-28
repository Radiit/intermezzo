import json
import unittest

import generate_facts as g


class ParseJsonTests(unittest.TestCase):
    def test_plain_json(self):
        self.assertEqual(g.parse_json('{"a": 1}'), {"a": 1})

    def test_code_fence_with_language(self):
        self.assertEqual(g.parse_json('```json\n{"a": 1}\n```'), {"a": 1})

    def test_code_fence_without_language(self):
        self.assertEqual(g.parse_json('```\n{"a": 1}\n```'), {"a": 1})

    def test_prose_around_the_object(self):
        self.assertEqual(g.parse_json('Sure! Here it is:\n{"a": {"b": 2}}\nHope that helps.'), {"a": {"b": 2}})

    def test_no_object_raises(self):
        with self.assertRaises(json.JSONDecodeError):
            g.parse_json("I cannot do that.")

    def test_empty_raises(self):
        with self.assertRaises(json.JSONDecodeError):
            g.parse_json("")


if __name__ == "__main__":
    unittest.main()
