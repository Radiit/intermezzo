import importlib
import os
import unittest
from unittest import mock

import generate_facts as g


def reload_with(env):
    with mock.patch.dict(os.environ, env, clear=True):
        return importlib.reload(g)


class ProviderTests(unittest.TestCase):
    def tearDown(self):
        reload_with({})  # leave the module in its default state for other tests

    def test_default_provider_is_gemini_with_no_key(self):
        m = reload_with({})
        self.assertEqual(m.PROVIDER, "gemini")
        self.assertIn("generativelanguage.googleapis.com", m.BASE_URL)
        self.assertEqual(m.API_KEY, "")

    def test_a_github_token_is_never_sent_to_another_provider(self):
        m = reload_with({"GITHUB_TOKEN": "ghs_secret"})
        self.assertEqual(m.PROVIDER, "gemini")
        self.assertEqual(m.API_KEY, "")

    def test_github_provider_uses_the_actions_token(self):
        m = reload_with({"FACTS_PROVIDER": "github", "GITHUB_TOKEN": "ghs_secret"})
        self.assertEqual(m.API_KEY, "ghs_secret")
        self.assertIn("models.github.ai", m.BASE_URL)

    def test_groq_with_a_model_override(self):
        m = reload_with({"FACTS_PROVIDER": "groq", "FACTS_API_KEY": "k", "FACTS_MODEL": "custom-model"})
        self.assertEqual(m.MODEL, "custom-model")
        self.assertEqual(m.API_KEY, "k")
        self.assertIn("api.groq.com", m.BASE_URL)

    def test_empty_variables_fall_back_to_defaults(self):
        # Unset repo variables reach the job as empty strings.
        m = reload_with({"FACTS_PROVIDER": "", "FACTS_MODEL": "", "FACTS_BASE_URL": ""})
        self.assertEqual(m.PROVIDER, "gemini")
        self.assertTrue(m.MODEL)

    def test_cloudflare_needs_its_worker_url(self):
        with mock.patch.dict(os.environ, {"FACTS_PROVIDER": "cloudflare", "FACTS_API_KEY": "k"}, clear=True):
            with self.assertRaises(SystemExit):
                importlib.reload(g)

    def test_cloudflare_with_a_worker_url(self):
        m = reload_with({"FACTS_PROVIDER": "cloudflare", "FACTS_API_KEY": "k",
                         "FACTS_BASE_URL": "https://w.example.workers.dev/v1"})
        self.assertEqual(m.BASE_URL, "https://w.example.workers.dev/v1")
        self.assertTrue(m.MODEL.startswith("@cf/"))
        self.assertEqual(m.API_KEY, "k")

    def test_unknown_provider_is_rejected(self):
        with mock.patch.dict(os.environ, {"FACTS_PROVIDER": "nope"}, clear=True):
            with self.assertRaises(SystemExit):
                importlib.reload(g)


if __name__ == "__main__":
    unittest.main()
